import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

import 'support/kiosk_harness.dart';

void main() {
  testWidgets('AT-01 new device requires setup and cannot order', (
    tester,
  ) async {
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await vm.initialize();
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    expect(find.text('Set up this kiosk'), findsOneWidget);
    expect(find.byKey(const Key('getStartedButton')), findsNothing);
    await vm.startMode(BusinessMode.food);
    expect(vm.screen, UniversalScreen.adminWelcome);
    await tester.tap(find.byKey(const Key('setupGetStartedButton')));
    await tester.pumpAndSettle();
    expect(find.text('Business information'), findsWidgets);
  });

  for (final mode in BusinessMode.values) {
    testWidgets(
      'AT-01 ${mode.name} restart shows a single saved-mode start action',
      (tester) async {
        final settings = MemoryKioskSettingsStore();
        final configured = testViewModel(settingsStore: settings);
        addTearDown(configured.dispose);
        await configureTestMode(configured, mode);
        final vm = testViewModel(settingsStore: settings);
        addTearDown(vm.dispose);
        await vm.initialize();
        await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
        await tester.pumpAndSettle();
        expect(vm.screen, UniversalScreen.welcome);
        expect(find.byKey(const Key('getStartedButton')), findsOneWidget);
        expect(find.text(vm.startLabel), findsOneWidget);
        expect(find.text('Admin setup'), findsNothing);
        expect(find.text('Explore a business mode'), findsNothing);
        for (final other in BusinessMode.values.where(
          (other) => other != mode,
        )) {
          expect(find.text(other.label), findsNothing);
        }
        await tester.ensureVisible(find.byKey(const Key('getStartedButton')));
        await tester.tap(find.byKey(const Key('getStartedButton')));
        await tester.pumpAndSettle();
        expect(
          vm.screen,
          mode == BusinessMode.food
              ? UniversalScreen.foodOrderType
              : vm.catalogScreen,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'AT-09 welcome-only long press, wrong PIN, cancel, unlock and staff exit',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const Key('mysztechLogo')));
      await tester.pumpAndSettle();
      expect(find.text('Staff access'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('staffPinField')), '000000');
      await tester.tap(find.byKey(const Key('unlockStaffButton')));
      await tester.pumpAndSettle();
      expect(
        find.text('Incorrect staff PIN. Please try again.'),
        findsOneWidget,
      );
      expect(vm.hasStaffSession, isFalse);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(vm.staffPromptVisible, isFalse);
      await tester.longPress(find.byKey(const Key('mysztechLogo')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('staffPinField')),
        testStaffPin,
      );
      await tester.tap(find.byKey(const Key('unlockStaffButton')));
      await tester.pumpAndSettle();
      expect(vm.hasStaffSession, isTrue);
      expect(vm.isAdmin, isTrue);
      await tester.tap(find.byKey(const Key('returnToKioskButton')));
      await tester.pumpAndSettle();
      expect(vm.screen, UniversalScreen.welcome);
      expect(vm.hasStaffSession, isFalse);
      vm.goBack();
      await tester.pumpAndSettle();
      expect(vm.screen, UniversalScreen.welcome);
      await openTestCatalog(vm);
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const Key('mysztechLogo')));
      await tester.pumpAndSettle();
      expect(vm.staffPromptVisible, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AT-10 corrupt setup displays recovery without ordering or fresh PIN creation',
    (tester) async {
      final settings = MemoryKioskSettingsStore()..value = '{bad data';
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await vm.initialize();
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      expect(find.text('Staff recovery required'), findsOneWidget);
      expect(find.byKey(const Key('getStartedButton')), findsNothing);
      expect(find.byKey(const Key('createStaffPinField')), findsNothing);
      expect(settings.value, '{bad data');
    },
  );

  testWidgets(
    'AT-01 PIN mismatch blocks activation and matching PIN opens customer Welcome',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await vm.initialize();
      vm.openAdminStep(UniversalScreen.adminReview);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('createStaffPinField')));
      await tester.enterText(
        find.byKey(const Key('createStaffPinField')),
        testStaffPin,
      );
      await tester.enterText(
        find.byKey(const Key('confirmStaffPinField')),
        '000000',
      );
      await tester.ensureVisible(find.byKey(const Key('activateKioskButton')));
      await tester.tap(find.byKey(const Key('activateKioskButton')));
      await tester.pumpAndSettle();
      expect(vm.isActivated, isFalse);
      expect(
        find.text('Create and confirm the same six-digit staff PIN.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(const Key('confirmStaffPinField')));
      await tester.enterText(
        find.byKey(const Key('confirmStaffPinField')),
        testStaffPin,
      );
      await tester.ensureVisible(find.byKey(const Key('activateKioskButton')));
      await tester.tap(find.byKey(const Key('activateKioskButton')));
      await tester.pumpAndSettle();
      expect(vm.screen, UniversalScreen.welcome);
      expect(vm.hasStaffSession, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keeps payment confirmation reachable on a short viewport', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await startTestMode(vm, BusinessMode.food);
    await vm.chooseOrderType(OrderType.dineIn);
    await vm.saveTableNumber('1');
    vm.selectProduct(vm.products.first);
    vm.addSelectedProduct();
    vm.startPayment();
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('confirmPayAtCounterButton')),
    );
    expect(find.byKey(const Key('confirmPayAtCounterButton')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
