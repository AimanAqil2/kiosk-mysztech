import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';

import 'support/kiosk_harness.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_KIOSK')) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold).first);
    for (final asset in [
      kioskLogoAsset,
      'assets/images/welcome-retail-reference.png',
      'assets/images/catalog-05.webp',
    ]) {
      await precacheImage(AssetImage(asset), context);
    }
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final root = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('barcodeReviewRoot')),
    );
    final image = await root.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.dart_tool/kiosk-review');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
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

  for (final sample in [
    (const Size(320, 568), 2.0),
    (const Size(390, 844), 1.3),
    (const Size(768, 1366), 1.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('manual fallback supports retry and keyboard Enter $sample', (
      tester,
    ) async {
      tester.view.physicalSize = sample.$1;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = sample.$2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final vm = testViewModel(servicesEnabled: false);
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('barcodeReviewRoot'),
          child: KioskApp(viewModel: vm, showStartup: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'retail catalog');
      await _tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
      expect(tester.takeException(), isNull, reason: 'scanner opening');
      final field = find.byKey(const Key('retailBarcodeField'));
      expect(tester.widget<TextField>(field).keyboardType, TextInputType.text);
      await _capture(tester, 'retail-scanner-${sample.$1.width.toInt()}');
      await tester.enterText(field, 'NO-MATCH');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('retailBarcodeError')), findsOneWidget);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(vm.cart, isEmpty);
      expect(tester.takeException(), isNull, reason: 'unknown code');
      expect(find.byKey(const Key('retailBarcodeManualToggle')), findsNothing);
      if (sample.$1.width == 390) {
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
      }
      await tester.enterText(field, 'MYSZ-TEE-001');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('retailBarcodeDialog')), findsNothing);
      expect(vm.screen, UniversalScreen.productDetail);
      expect(vm.selectedProduct!.id, 'tee');
      await _capture(
        tester,
        'retail-scanned-detail-${sample.$1.width.toInt()}',
      );
      expect(vm.cart, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('scanner suffix Search finds item; cancel does not add it', (
    tester,
  ) async {
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await startTestMode(vm, BusinessMode.retail);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
    await tester.enterText(
      find.byKey(const Key('retailBarcodeField')),
      'MYSZ-CAP-001',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(vm.selectedProduct!.id, 'cap');
    expect(vm.cart, isEmpty);
    vm.continueBrowsing();
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
    await _tap(tester, find.text('Cancel'));
    expect(vm.screen, UniversalScreen.retailCatalog);
    expect(vm.cart, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'overlong input is rejected, not matched to its valid prefix; numpad Enter works',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await openTestConfiguration(vm);
      vm.updateCatalogItem(
        vm
            .catalogForMode(BusinessMode.retail)
            .first
            .copyWith(barcode: 'A' * 64),
      );
      await vm.activateKiosk();
      await vm.startMode(BusinessMode.retail);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const Key('enterRetailBarcodeButton')));
      final field = find.byKey(const Key('retailBarcodeField'));
      await tester.enterText(field, 'A' * 70);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text.length, 65);
      expect(find.byKey(const Key('retailBarcodeError')), findsOneWidget);
      expect(vm.selectedProduct, isNull);
      await tester.enterText(field, 'A' * 64);
      await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
      await tester.pumpAndSettle();
      expect(vm.selectedProduct!.id, 'tee');
      expect(vm.cart, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'staff editor rejects duplicate, saves barcode and allows clearing',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await openTestConfiguration(vm);
      vm.openAdminStep(UniversalScreen.adminCatalog);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Edit Classic T-Shirt'));
      final field = find.byKey(const Key('catalogItemBarcodeField'));
      expect(find.text('MYSZ-TEE-001'), findsOneWidget);
      await tester.enterText(field, 'MYSZ-HOODIE-001');
      await _tap(tester, find.text('Save'));
      expect(
        find.text('This barcode is already assigned to another item.'),
        findsOneWidget,
      );
      await tester.enterText(field, '0012345678905');
      await _tap(tester, find.text('Save'));
      expect(field, findsNothing);
      expect(
        vm.catalogForMode(BusinessMode.retail).first.barcode,
        '0012345678905',
      );
      expect(await vm.saveStaffSettings(), isTrue);
      await tester.pumpAndSettle();
      vm.openAdminStep(UniversalScreen.adminCatalog);
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Edit Classic T-Shirt'));
      await tester.enterText(field, '');
      await _tap(tester, find.text('Save'));
      expect(vm.catalogForMode(BusinessMode.retail).first.barcode, '');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Food catalog does not show barcode scanning', (tester) async {
    final vm = testViewModel(servicesEnabled: false);
    addTearDown(vm.dispose);
    await startTestMode(vm, BusinessMode.food);
    await vm.chooseOrderType(OrderType.takeaway);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scanRetailBarcodeButton')), findsNothing);
  });
}
