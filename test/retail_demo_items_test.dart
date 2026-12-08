import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/retail_barcode.dart';
import 'package:kiosk/domain/models/retail_demo_items.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

import 'support/kiosk_harness.dart';

Future<void> tap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      180,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('retailBasketScroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> scan(WidgetTester tester, String code) async {
  for (final rune in code.runes) {
    await tester.sendKeyEvent(
      LogicalKeyboardKey.keyA,
      character: String.fromCharCode(rune),
    );
  }
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_KIOSK')) return;
  await tester.runAsync(() async {
    final root = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('practiceRoot')),
    );
    final screenshot = await root.toImage(pixelRatio: 1);
    final bytes = await screenshot.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.dart_tool/kiosk-review');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    screenshot.dispose();
  });
}

void main() {
  setUpAll(() async {
    // Widget tests otherwise substitute Ahem for system monospace, making the
    // receipt unreadable in local review screenshots. This is test-only.
    await (FontLoader(
      'monospace',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
    final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
    final icons = File(
      '${artifacts.path}/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await icons.exists()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(await icons.readAsBytes())),
          ))
          .load();
    }
  });

  test(
    'practice works with old barcode-less catalogs without saving samples',
    () async {
      final settings = MemoryKioskSettingsStore();
      final seed = testViewModel(settingsStore: settings);
      addTearDown(seed.dispose);
      await configureTestMode(seed, BusinessMode.retail);
      final json = jsonDecode(settings.value!) as Map<String, dynamic>;
      for (final item in json['catalogs']['retail'] as List<dynamic>) {
        (item as Map).remove('barcode');
      }
      settings.value = jsonEncode(json);
      final saved = settings.value;
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await vm.initialize();
      await vm.startMode(BusinessMode.retail);
      final catalog = vm.catalogForMode(BusinessMode.retail);
      expect(
        vm.scanRetailItem('10001001').status,
        BarcodeLookupStatus.notFound,
      );
      expect(vm.startRetailDemo(), isTrue);
      expect(vm.products, retailDemoItems);
      expect(vm.startRetailDemo(), isTrue);
      vm.scanRetailItem('10001001');
      vm.scanRetailItem('10002001');
      vm.scanRetailItem('10001001');
      expect(vm.cart.length, 2);
      expect(vm.cart.first.quantity, 2);
      expect(vm.totalMinor, 25700);
      vm.openSummary();
      expect(vm.startRetailDemo(), isFalse);
      vm.startPayment();
      vm.completePayment();
      expect(vm.receiptSnapshot!.amounts.totalMinor, 25700);
      expect(vm.receiptSnapshot!.orderContext, contains('PRACTICE CHECKOUT'));
      expect(vm.receiptSnapshot!.itemCount, 3);
      final receipt = vm.receiptSnapshot!;
      expect(settings.value, saved);
      expect(vm.catalogForMode(BusinessMode.retail), catalog);
      await vm.startNewOrder();
      expect(vm.retailDemoActive, isFalse);
      expect(vm.cart, isEmpty);
      await vm.startMode(BusinessMode.retail);
      expect(vm.products.every((item) => item.barcode == null), isTrue);
      expect(
        vm.scanRetailItem('10001001').status,
        BarcodeLookupStatus.notFound,
      );
      expect(receipt.itemCount, 3);
      expect(settings.value, saved);
    },
  );

  test(
    'practice cannot mix with store products or bypass mode/PIN guards',
    () async {
      final vm = testViewModel(servicesEnabled: false);
      addTearDown(vm.dispose);
      expect(vm.startRetailDemo(), isFalse);
      await startTestMode(vm, BusinessMode.food);
      expect(vm.startRetailDemo(), isFalse);
      await startTestMode(vm, BusinessMode.retail);
      await vm.startNewOrder();
      vm.requestStaffAccess();
      expect(vm.startRetailDemo(), isFalse);
      await vm.startMode(BusinessMode.retail);
      expect(vm.screen, UniversalScreen.welcome);
      vm.cancelStaffAccess();
      await vm.startMode(BusinessMode.retail);
      vm.scanRetailItem('MYSZ-POUCH-001');
      expect(vm.startRetailDemo(), isFalse);
      expect(vm.cart.single.product.id, 'pouch');
      vm.removeLine(vm.cart.single);
      expect(vm.startRetailDemo(), isTrue);
      expect(
        vm.scanRetailItem('MYSZ-POUCH-001').status,
        BarcodeLookupStatus.notFound,
      );
      vm.scanRetailItem('10001001');
      vm.changeQuantity(vm.cart.single, 3);
      expect(vm.totalMinor, 23700);
      vm.removeLine(vm.cart.single);
      expect(vm.cart, isEmpty);
      vm.openSummary();
      expect(vm.screen, UniversalScreen.retailCatalog);
    },
  );

  testWidgets(
    'practice codes work through manual entry and keyboard scanning',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      expect(vm.startRetailDemo(), isTrue);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      expect(vm.cart, isEmpty);
      await scan(tester, '10001001');
      await tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
      await tester.enterText(
        find.byKey(const Key('retailBarcodeField')),
        '10002001',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(vm.totalMinor, 17800);
      for (final rune in '10001001'.runes) {
        await tester.sendKeyEvent(
          LogicalKeyboardKey.keyA,
          character: String.fromCharCode(rune),
        );
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(vm.itemCount, 3);
      expect(vm.cart.first.quantity, 2);
      expect(vm.totalMinor, 25700);
      expect(tester.takeException(), isNull);
    },
  );

  for (final profile in [
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.0),
    (const Size(768, 1366), 1.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets(
      'two samples reach completion and receipt without a scanner $profile',
      (tester) async {
        tester.view.physicalSize = profile.$1;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = profile.$2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final settings = MemoryKioskSettingsStore();
        final vm = testViewModel(
          settingsStore: settings,
          servicesEnabled: false,
        );
        addTearDown(vm.dispose);
        await startTestMode(vm, BusinessMode.retail);
        final saved = settings.value;
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('practiceRoot'),
            child: KioskApp(viewModel: vm, showStartup: false),
          ),
        );
        await tester.pumpAndSettle();
        final demo = find.byKey(const Key('tryRetailDemoItemsButton'));
        await tap(tester, demo);
        for (final item in retailDemoItems) {
          expect(
            find.byKey(ValueKey('addRetailSample-${item.id}')),
            findsOneWidget,
          );
          expect(find.text('SKU ${item.barcode}'), findsOneWidget);
        }
        await capture(
          tester,
          'retail-demo-options-${profile.$1.width.toInt()}',
        );
        await tap(
          tester,
          find.byKey(const Key('doneRetailSamplePickerButton')),
        );
        expect(vm.retailDemoActive, isFalse);
        expect(vm.cart, isEmpty);
        await tap(tester, demo);
        await tap(
          tester,
          find.byKey(const Key('addRetailSample-practice-hoodie')),
        );
        expect(vm.itemCount, 1);
        expect(find.text('Added to basket · Qty 1'), findsOneWidget);
        await tap(
          tester,
          find.byKey(const Key('addRetailSample-practice-hoodie')),
        );
        expect(vm.cart.first.quantity, 2);
        expect(find.text('Added to basket · Qty 2'), findsOneWidget);
        await tap(
          tester,
          find.byKey(const Key('addRetailSample-practice-jeans')),
        );
        expect(vm.cart.length, 2);
        expect(vm.totalMinor, 25700);
        await tap(
          tester,
          find.byKey(const Key('doneRetailSamplePickerButton')),
        );
        await tap(tester, find.byKey(const Key('retailPaperBagCheckbox')));
        expect(vm.retailPaperBagSelected, isTrue);
        expect(vm.totalMinor, 25750);
        await capture(tester, 'retail-demo-basket-${profile.$1.width.toInt()}');
        await tap(tester, find.byKey(const Key('retailReviewCheckoutButton')));
        expect(vm.screen, UniversalScreen.orderSummary);
        await tap(tester, find.text('Proceed to payment'));
        expect(vm.screen, UniversalScreen.payment);
        expect(find.text('Pay at Counter'), findsOneWidget);
        await tap(tester, find.byKey(const Key('confirmPayAtCounterButton')));
        expect(vm.screen, UniversalScreen.success);
        expect(vm.receiptSnapshot!.itemCount, 4);
        expect(vm.receiptSnapshot!.amounts.totalMinor, 25750);
        await tap(tester, find.text('View receipt'));
        expect(find.byKey(const Key('receiptLogo')), findsOneWidget);
        expect(find.textContaining('PRACTICE CHECKOUT'), findsWidgets);
        expect(find.textContaining('PAYMENT PENDING'), findsWidgets);
        await capture(
          tester,
          'retail-demo-receipt-${profile.$1.width.toInt()}',
        );
        await tap(tester, find.text('Close receipt'));
        await tap(
          tester,
          find.byKey(const Key('startNewUniversalOrderButton')),
        );
        expect(vm.screen, UniversalScreen.welcome);
        expect(vm.cart, isEmpty);
        expect(vm.retailDemoActive, isFalse);
        expect(settings.value, saved);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
