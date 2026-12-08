import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/domain/models/checkout_receipt.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/features/universal_kiosk/universal_kiosk_view_model.dart';

import 'support/kiosk_harness.dart';

Future<UniversalKioskViewModel> _retailAtPayment() async {
  final vm = testViewModel(servicesEnabled: false);
  await startTestMode(vm, BusinessMode.retail);
  expect(vm.scanRetailItem('MYSZ-TOTE-001').addedToCart, isTrue);
  vm.openSummary();
  vm.startPayment();
  return vm;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final size in [const Size(390, 844), const Size(1280, 800)]) {
    testWidgets('Retail card payment completes as an approved demo at $size', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final vm = await _retailAtPayment();
      addTearDown(vm.dispose);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();

      expect(find.text('Debit / Credit Card'), findsOneWidget);
      expect(find.text('QR Payment'), findsOneWidget);
      expect(find.text('Pay at Counter'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('paymentMethod-card')));
      expect(find.byKey(const Key('cardPaymentPanel')), findsOneWidget);
      expect(find.textContaining('no real funds are deducted'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('confirmCardPaymentButton')));

      expect(vm.screen, UniversalScreen.success);
      expect(vm.receiptSnapshot!.paymentMethod, DemoPaymentMethod.card);
      expect(find.text('Payment approved · Demo transaction.'), findsOneWidget);
      expect(find.text('Amount paid (demo)'), findsOneWidget);
      await _tap(tester, find.text('View receipt'));
      expect(find.byKey(const Key('receiptPaper')), findsOneWidget);
      expect(find.text('Receipt preview'), findsNothing);
      expect(find.text('Sample receipt'), findsNothing);
      expect(find.byKey(const Key('receiptPrintButton')), findsNothing);
      expect(find.text('PAYMENT APPROVED — DEMO'), findsOneWidget);
      expect(find.text('DEBIT / CREDIT CARD'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('closeReceiptButton')));
      expect(find.byKey(const Key('receiptPaper')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Retail QR shows a code and records QR payment', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = await _retailAtPayment();
    addTearDown(vm.dispose);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(const Key('paymentMethod-qr')));
    expect(find.byKey(const Key('qrPaymentPanel')), findsOneWidget);
    expect(find.byKey(const Key('demoPaymentQr')), findsOneWidget);
    expect(
      find.text('Demo QR only · No real payment request is created.'),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const Key('confirmQrPaymentButton')));
    expect(vm.receiptSnapshot!.paymentMethod, DemoPaymentMethod.qr);
    expect(find.text('Payment approved · Demo transaction.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final method in DemoPaymentMethod.values) {
    testWidgets('Food supports ${method.label} through to the receipt', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.food);
      await vm.chooseOrderType(OrderType.takeaway);
      vm.selectProduct(vm.products.first);
      vm.addSelectedProduct();
      vm.openSummary();
      vm.startPayment();
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      expect(find.text('Pay at Counter'), findsOneWidget);
      expect(find.text('Debit / Credit Card'), findsOneWidget);
      expect(find.text('QR Payment'), findsOneWidget);
      await _tap(tester, find.byKey(ValueKey('paymentMethod-${method.name}')));
      if (method == DemoPaymentMethod.card) {
        expect(find.byKey(const Key('cardPaymentPanel')), findsOneWidget);
      } else if (method == DemoPaymentMethod.qr) {
        expect(find.byKey(const Key('demoPaymentQr')), findsOneWidget);
      }
      final confirmKey = switch (method) {
        DemoPaymentMethod.card => 'confirmCardPaymentButton',
        DemoPaymentMethod.qr => 'confirmQrPaymentButton',
        DemoPaymentMethod.payAtCounter => 'confirmPayAtCounterButton',
      };
      await _tap(tester, find.byKey(Key(confirmKey)));
      expect(vm.screen, UniversalScreen.success);
      expect(vm.receiptSnapshot!.paymentMethod, method);
      expect(vm.receiptSnapshot!.mode, BusinessMode.food);
      await _tap(tester, find.text('View receipt'));
      expect(find.text(method.label.toUpperCase()), findsOneWidget);
      expect(
        find.textContaining(
          method.isElectronicallyPaid ? 'PAYMENT APPROVED' : 'PAYMENT PENDING',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
