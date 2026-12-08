import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/checkout_receipt.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/money.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/ui/features/universal_kiosk/kiosk_receipt.dart';
import 'support/kiosk_harness.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_KIOSK')) return;
  await tester.runAsync(() async {
    await precacheImage(
      const AssetImage(kioskLogoAsset),
      tester.element(find.byKey(const Key('receiptLogo'))),
    );
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final root = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('receiptReviewRoot')),
    );
    final image = await root.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.dart_tool/kiosk-review');
    await dir.create(recursive: true);
    await File(
      '${dir.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
    final mono = File('C:/Windows/Fonts/consola.ttf');
    if (await mono.exists()) {
      await (FontLoader('monospace')..addFont(
            Future.value(ByteData.sublistView(await mono.readAsBytes())),
          ))
          .load();
    }
    final icons = File(
      '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await icons.exists()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(await icons.readAsBytes())),
          ))
          .load();
    }
  });

  for (final sample in [
    (size: const Size(768, 1366), scale: 1.0, paper: 80),
    (size: const Size(390, 844), scale: 1.5, paper: 58),
    (size: const Size(320, 568), scale: 2.0, paper: 58),
    (size: const Size(1280, 800), scale: 1.0, paper: 80),
  ]) {
    testWidgets(
      'receipt logo, charges, scrolling and pinned controls fit $sample',
      (tester) async {
        tester.view.physicalSize = sample.size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.binding.setSurfaceSize(sample.size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final receipt = sampleReceipt(
          charges: const KioskCheckoutCharges(
            taxBasisPoints: 500,
            serviceBasisPoints: 300,
          ),
        );
        await tester.pumpWidget(
          RepaintBoundary(
            key: const Key('receiptReviewRoot'),
            child: MaterialApp(
              theme: UniversalTheme.theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(sample.scale)),
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => KioskReceiptDialog(
                        receipt: receipt,
                        paperWidth: sample.paper,
                      ),
                    ),
                    child: const Text('Open receipt'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tapVisible(tester, find.text('Open receipt'));
        expect(find.byKey(const Key('receiptLogo')), findsOneWidget);
        expect(find.text('Demo tax (5%)'), findsOneWidget);
        expect(find.text('Service charge (3%)'), findsOneWidget);
        expect(find.text('RM 17.18'), findsOneWidget);
        expect(find.textContaining('NOT A TAX INVOICE'), findsOneWidget);
        expect(find.text('PAYMENT PENDING — NOT PAID'), findsOneWidget);
        final close = find.byKey(const Key('closeReceiptButton'));
        final dockPosition = tester.getRect(close);
        if (sample.scale == 1) {
          await capture(tester, 'receipt-${sample.size.width.toInt()}');
        }
        await tester.drag(
          find.byKey(const Key('receiptScroll')),
          const Offset(0, -1000),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(close), dockPosition);
        expect(tester.takeException(), isNull);
        if (sample.scale == 1) {
          await capture(tester, 'receipt-bottom-${sample.size.width.toInt()}');
        }
        await tapVisible(tester, close);
        expect(find.byKey(const Key('receiptPaper')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('staff validates and autosaves percentage settings', (
    tester,
  ) async {
    final store = MemoryKioskSettingsStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.retail);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await tapVisible(
      tester,
      find.byKey(const Key('staffSection-adminDisplay')),
    );
    await tester.enterText(find.byKey(const Key('demoTaxRateField')), '-1');
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter 0–100, with up to 2 decimal places.'),
      findsOneWidget,
    );
    expect(vm.screen, UniversalScreen.adminDisplay);
    await tester.enterText(find.byKey(const Key('demoTaxRateField')), '6.25');
    await tester.enterText(find.byKey(const Key('demoServiceRateField')), '3');
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pumpAndSettle();
    expect(vm.checkoutCharges.taxBasisPoints, 625);
    expect(vm.hasUnsavedSettings, isFalse);
    final restored = testViewModel(settingsStore: store);
    addTearDown(restored.dispose);
    await restored.initialize();
    expect(restored.checkoutCharges.serviceBasisPoints, 300);
    expect(restored.checkoutCharges.taxBasisPoints, 625);
  });

  for (final mode in BusinessMode.values) {
    testWidgets(
      '${mode.name} shows identical total in review, payment, completion and receipt',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(768, 1366));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final vm = testViewModel();
        addTearDown(vm.dispose);
        await configureTestMode(vm, mode);
        await openTestConfiguration(vm);
        vm.updateDisplaySettings(
          receiptEnabled: true,
          checkoutCharges: const KioskCheckoutCharges(
            taxBasisPoints: 500,
            serviceBasisPoints: 300,
          ),
        );
        await vm.saveStaffSettings();
        await vm.startNewOrder();
        await openTestCatalog(vm);
        vm.selectProduct(vm.products.first);
        if (mode == BusinessMode.services) {
          vm.chooseBookingTime('10:00');
          vm.confirmBooking();
          vm.openSummary();
        } else {
          vm.addSelectedProduct();
          vm.openSummary();
        }
        await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
        await tester.pumpAndSettle();
        final total = formatMoney(vm.totalMinor);
        expect(find.text(total), findsWidgets);
        expect(find.text('Demo tax (5%)'), findsOneWidget);
        vm.startPayment();
        await tester.pumpAndSettle();
        expect(find.text(total), findsWidgets);
        expect(find.text('Service charge (3%)'), findsOneWidget);
        vm.completePayment();
        await tester.pumpAndSettle();
        expect(find.text(total), findsWidgets);
        await tapVisible(tester, find.text('View receipt'));
        expect(find.byKey(const Key('receiptLogo')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('receiptPaper')),
            matching: find.text(total),
          ),
          findsOneWidget,
        );
        expect(vm.receiptSnapshot!.reference, vm.reference);
        expect(find.textContaining('PAYMENT PENDING'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tapVisible(tester, find.text('Close receipt'));
      },
    );
  }
}
