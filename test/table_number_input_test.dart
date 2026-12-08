import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';

import 'support/kiosk_harness.dart';

void main() {
  testWidgets('table step matches the centered order type flow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1280));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await vm.startMode(BusinessMode.food);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('orderTypeCard-dineIn')));
    await tester.pumpAndSettle();
    final panel = find.byKey(const Key('tableNumberPanel'));
    final region = find.byKey(const Key('kioskFlowRegion'));
    expect(panel, findsOneWidget);
    expect(find.byKey(const Key('tableNumberIllustration')), findsOneWidget);
    expect(
      tester.getRect(panel).center.dy,
      closeTo(tester.getRect(region).center.dy, 1),
    );
    expect(find.text('Enter your table number'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(vm.screen, UniversalScreen.foodOrderType);
    expect(tester.takeException(), isNull);
  });

  for (final maximum in [1, 9, 10, 99, 100, 280, 999]) {
    testWidgets('table input follows configured maximum $maximum', (
      tester,
    ) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await vm.initialize();
      await vm.beginAdminSetup();
      vm.updateDisplaySettings(receiptEnabled: true, maxTableNumber: maximum);
      await configureTestMode(vm, BusinessMode.food);
      await vm.startMode(BusinessMode.food);
      await vm.chooseOrderType(OrderType.dineIn);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();

      final field = find.byKey(const Key('tableNumberField'));
      final next = find.byKey(const Key('tableContinueButton'));
      String text() => tester.widget<TextField>(field).controller!.text;
      bool canContinue() =>
          tester.widget<PrimaryActionButton>(next).onPressed != null;
      expect(canContinue(), isFalse);
      expect(find.text('Enter 1 to $maximum'), findsOneWidget);
      expect(vm.maxTableNumberDigits, '$maximum'.length);
      expect(find.byType(ChoiceChip), findsNWidgets(maximum < 5 ? maximum : 5));

      await tester.enterText(field, '$maximum');
      await tester.pump();
      expect(canContinue(), isTrue);
      for (var i = 0; i < 5; i++) {
        await tester.enterText(field, '${text()}9');
        await tester.pump();
        expect(text(), '$maximum');
      }
      await tester.enterText(field, '');
      await tester.enterText(field, '12345678901234567890');
      await tester.pump();
      expect(text(), '12345678901234567890'.substring(0, '$maximum'.length));
      await tester.enterText(field, '');
      await tester.enterText(field, 'a1b2c3d4e5');
      await tester.pump();
      expect(text(), '12345'.substring(0, '$maximum'.length));
      await tester.enterText(field, '0');
      await tester.pump();
      expect(canContinue(), isFalse);
      expect(find.text('Enter a number from 1 to $maximum.'), findsOneWidget);
      if ('${maximum + 1}'.length == '$maximum'.length) {
        await tester.enterText(field, '${maximum + 1}');
        await tester.pump();
        expect(canContinue(), isFalse);
      }
      await tester.enterText(field, '');
      await tester.pump();
      expect(canContinue(), isFalse);
      expect(find.text('Enter a number from 1 to $maximum.'), findsNothing);
      await tester.enterText(field, '$maximum');
      await tester.pump();
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(vm.screen, UniversalScreen.foodCatalog);
      expect(vm.tableNumber, '$maximum');
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'table validation rejects overlong numbers even if they parse in range',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await vm.initialize();
      await vm.beginAdminSetup();
      vm.updateDisplaySettings(receiptEnabled: true, maxTableNumber: 280);
      await configureTestMode(vm, BusinessMode.food);
      await vm.startMode(BusinessMode.food);
      await vm.chooseOrderType(OrderType.dineIn);
      for (final value in [
        '',
        '0',
        '281',
        '999',
        '2800',
        '0001',
        '1' * 1000,
        '-1',
        '2.8',
        'a28',
      ]) {
        expect(vm.isValidTableNumber(value), isFalse, reason: value);
        expect(await vm.saveTableNumber(value), isFalse);
        expect(vm.tableNumber, isEmpty);
        expect(vm.screen, UniversalScreen.foodTable);
      }
      expect(await vm.saveTableNumber('280'), isTrue);
      expect(vm.tableNumber, '280');
    },
  );
}
