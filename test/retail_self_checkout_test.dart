import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/retail_barcode.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';

import 'support/kiosk_harness.dart';

Future<void> _scan(
  WidgetTester tester,
  String code, {
  LogicalKeyboardKey? suffix,
}) async {
  for (final rune in code.runes) {
    await tester.sendKeyEvent(
      LogicalKeyboardKey.keyA,
      character: String.fromCharCode(rune),
    );
  }
  await tester.sendKeyEvent(suffix ?? LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      180,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('retailBasketScroll')),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 60,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_KIOSK')) return;
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage(kioskLogoAsset),
      tester.element(find.byType(Scaffold).first),
    );
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final root = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('retailScanReviewRoot')),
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
    'direct scans add base SKU, merge repeats, and preserve settings',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings, servicesEnabled: false);
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      final saved = settings.value;
      for (var i = 0; i < 3; i++) {
        final result = vm.scanRetailItem('MYSZ-TOTE-001');
        expect(result.addedToCart, isTrue);
        expect(vm.screen, UniversalScreen.retailCatalog);
      }
      expect(vm.cart.length, 1);
      expect(vm.cart.single.quantity, 3);
      expect(vm.cart.single.addOns, isEmpty);
      expect(vm.totalMinor, 8700);
      vm.scanRetailItem('MYSZ-POUCH-001');
      expect(vm.cart.length, 2);
      expect(vm.itemCount, 4);
      expect(vm.totalMinor, 10600);
      expect(vm.scanRetailItem('UNKNOWN').status, BarcodeLookupStatus.notFound);
      expect(vm.scanRetailItem('X' * 65).status, BarcodeLookupStatus.invalid);
      expect(vm.itemCount, 4);
      expect(settings.value, saved);
      vm.openSummary();
      expect(
        vm.scanRetailItem('MYSZ-TOTE-001').status,
        BarcodeLookupStatus.unavailable,
      );
      vm.startPayment();
      expect(
        vm.scanRetailItem('MYSZ-TOTE-001').status,
        BarcodeLookupStatus.unavailable,
      );
      vm.completePayment();
      expect(vm.receiptSnapshot!.itemCount, 4);
    },
  );

  test(
    'ambiguous product-level size never auto-adds; same chosen SKU merges',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      var result = vm.scanRetailItem('MYSZ-TEE-001');
      expect(result.addedToCart, isFalse);
      expect(vm.screen, UniversalScreen.productDetail);
      expect(vm.cart, isEmpty);
      final tee = vm.selectedProduct!;
      vm.addSelectedProduct(variant: tee.variants.last);
      result = vm.scanRetailItem('MYSZ-TEE-001');
      expect(result.addedToCart, isFalse);
      vm.addSelectedProduct(variant: tee.variants.last);
      expect(vm.cart.single.quantity, 2);
      expect(vm.cart.single.variant!.name, 'Olive / XL');
      vm.scanRetailItem('MYSZ-TEE-001');
      vm.addSelectedProduct(variant: tee.variants.first);
      expect(vm.cart.length, 2);
    },
  );

  for (final sample in [
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.3),
    (const Size(768, 1366), 1.0),
    (const Size(1280, 800), 1.0),
    (const Size(800, 480), 1.0),
  ]) {
    testWidgets(
      'continuous checkout has no catalog and accepts consecutive scans $sample',
      (tester) async {
        tester.view.physicalSize = sample.$1;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = sample.$2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final vm = testViewModel(servicesEnabled: false);
        addTearDown(vm.dispose);
        await startTestMode(vm, BusinessMode.retail);
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('retailScanReviewRoot'),
            child: KioskApp(viewModel: vm, showStartup: false),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Scan your items'), findsOneWidget);
        expect(find.text('Shop products'), findsNothing);
        expect(find.text('Categories'), findsNothing);
        expect(find.text('Classic T-Shirt'), findsNothing);
        expect(find.byKey(const Key('scanRetailBarcodeButton')), findsNothing);
        expect(find.byType(TextField), findsNothing);
        expect(find.byKey(const Key('kioskAtmosphereHeader')), findsNothing);
        final checkoutButton = find.byKey(
          const Key('retailReviewCheckoutButton'),
        );
        if (checkoutButton.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            checkoutButton,
            180,
            scrollable: find
                .descendant(
                  of: find.byKey(const Key('retailBasketScroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        expect(
          tester
              .widget<PrimaryActionButton>(
                find.byKey(const Key('retailReviewCheckoutButton')),
              )
              .onPressed,
          isNull,
        );
        tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const Key('retailBasketScroll')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await _capture(
          tester,
          'retail-self-checkout-empty-${sample.$1.width.toInt()}',
        );
        await _scan(tester, 'MYSZ-TOTE-001');
        await _scan(
          tester,
          'MYSZ-TOTE-001',
          suffix: LogicalKeyboardKey.numpadEnter,
        );
        await _scan(tester, 'MYSZ-POUCH-001', suffix: LogicalKeyboardKey.tab);
        expect(vm.itemCount, 3);
        expect(vm.cart.length, 2);
        expect(vm.totalMinor, 7700);
        expect(vm.screen, UniversalScreen.retailCatalog);
        await _capture(
          tester,
          'retail-self-checkout-basket-${sample.$1.width.toInt()}',
        );
        await _scan(tester, 'UNKNOWN');
        expect(vm.itemCount, 3);
        expect(find.textContaining('Item not recognised'), findsOneWidget);
        await _tap(tester, find.byKey(const Key('retailPlus-0')));
        expect(vm.itemCount, 4);
        await _scan(tester, 'MYSZ-POUCH-001');
        expect(vm.itemCount, 5);
        await _tap(tester, find.byKey(const Key('retailMinus-0')));
        expect(vm.itemCount, 4);
        await _tap(tester, find.byKey(const Key('retailRemove-1')));
        expect(vm.itemCount, 2);
        await _tap(tester, find.byKey(const Key('retailReviewCheckoutButton')));
        expect(vm.screen, UniversalScreen.orderSummary);
        await _scan(tester, 'MYSZ-TOTE-001');
        expect(vm.itemCount, 2);
        expect(vm.screen, UniversalScreen.orderSummary);
        await _tap(tester, find.text('Scan more items'));
        await _scan(tester, 'MYSZ-TOTE-001');
        expect(vm.itemCount, 3);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'manual entry pauses capture, then adds and resumes scanner focus',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
      await tester.enterText(
        find.byKey(const Key('retailBarcodeField')),
        'MYSZ-TOTE-001',
      );
      expect(vm.cart, isEmpty);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(vm.cart.single.product.id, 'tote');
      expect(find.byKey(const Key('retailBarcodeDialog')), findsNothing);
      await _scan(tester, 'MYSZ-POUCH-001');
      expect(vm.itemCount, 2);
      await _tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
      await _tap(tester, find.text('Cancel'));
      await _scan(tester, 'MYSZ-POUCH-001');
      expect(vm.itemCount, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'capture rejects overlong codes, empty suffix and repeated Enter',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _scan(tester, 'X' * 70);
      expect(vm.cart, isEmpty);
      expect(find.textContaining('1–64'), findsOneWidget);
      await _scan(tester, 'MYSZ-TOTE-001');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(vm.itemCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'required size is selected explicitly; scanner resumes after adding',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _scan(tester, 'MYSZ-TEE-001');
      expect(vm.cart, isEmpty);
      expect(vm.screen, UniversalScreen.productDetail);
      await _tap(tester, find.text('White / M'));
      await _tap(tester, find.textContaining('Add to order'));
      expect(vm.cart.single.variant!.name, 'White / M');
      expect(vm.screen, UniversalScreen.retailCatalog);
      await _scan(tester, 'MYSZ-TOTE-001');
      expect(vm.itemCount, 2);
      expect(vm.totalMinor, 6800);
      expect(tester.takeException(), isNull);
    },
  );
}
