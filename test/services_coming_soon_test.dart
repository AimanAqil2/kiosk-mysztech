import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/ui/features/universal_kiosk/universal_kiosk_view_model.dart';

import 'support/kiosk_harness.dart';

Future<MemoryKioskSettingsStore> _savedServices() async {
  final settings = MemoryKioskSettingsStore();
  // Seed a device saved before Services was paused, using the retained-flow
  // harness. The restarted instance below always uses the release policy.
  final seed = testViewModel(settingsStore: settings);
  await configureTestMode(seed, BusinessMode.services);
  seed.dispose();
  return settings;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test('production defaults pause Services, but not food or retail', () {
    final vm = UniversalKioskViewModel(
      repository: const LocalUniversalCatalogRepository(),
    );
    addTearDown(vm.dispose);
    expect(vm.servicesEnabled, isFalse);
    expect(vm.isModeAvailable(BusinessMode.services), isFalse);
    expect(vm.isModeAvailable(BusinessMode.food), isTrue);
    expect(vm.isModeAvailable(BusinessMode.retail), isTrue);
  });

  test('setup cannot select Services while it is coming soon', () async {
    final vm = testViewModel(servicesEnabled: false);
    addTearDown(vm.dispose);
    await openTestConfiguration(vm);
    vm.setConfiguredMode(BusinessMode.services);
    expect(vm.configuredMode, BusinessMode.food);
    vm.setConfiguredMode(BusinessMode.retail);
    expect(vm.configuredMode, BusinessMode.retail);
  });

  for (final mode in [BusinessMode.food, BusinessMode.retail]) {
    test(
      'saved Services stays safe; PIN staff can switch to ${mode.name}',
      () async {
        final settings = await _savedServices();
        final saved = settings.value;
        final vm = testViewModel(
          settingsStore: settings,
          servicesEnabled: false,
        );
        addTearDown(vm.dispose);
        await vm.initialize();
        expect(vm.recoveryRequired, isFalse);
        expect(vm.configuredMode, BusinessMode.services);
        expect(vm.canOpenKiosk, isTrue);
        expect(vm.canOrder, isFalse);
      expect(vm.startLabel, 'Coming soon');
        expect(vm.hasStaffSession, isFalse);
        final service = vm.catalogForMode(BusinessMode.services).first;
        await vm.startMode(BusinessMode.services);
        vm.selectProduct(service);
        vm.addSelectedProduct();
        vm.openSummary();
        vm.startPayment();
        vm.completePayment();
        expect(vm.screen, UniversalScreen.welcome);
        expect(vm.cart, isEmpty);
        expect(vm.reference, isNull);
        expect(settings.value, saved);
        await openTestConfiguration(vm);
        expect(vm.hasStaffSession, isTrue);
        vm.setConfiguredMode(mode);
        await vm.continueAdminMode();
        await vm.activateKiosk();
        expect(vm.hasStaffSession, isFalse);
        expect(vm.canOrder, isTrue);
        expect(
          jsonDecode(settings.value!)['catalogs']['services'],
          jsonDecode(saved!)['catalogs']['services'],
        );
        await vm.startMode(mode);
        expect(
          vm.screen,
          mode == BusinessMode.food
              ? UniversalScreen.foodOrderType
              : UniversalScreen.retailCatalog,
        );
      },
    );
  }

  for (final layout in [
    (const Size(320, 568), 2.0),
    (const Size(768, 1366), 1.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets(
      'coming soon survives startup and preserves staff access $layout',
      (tester) async {
        tester.view.physicalSize = layout.$1;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = layout.$2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final settings = await _savedServices();
        final saved = settings.value;
        final vm = testViewModel(
          settingsStore: settings,
          servicesEnabled: false,
        );
        addTearDown(vm.dispose);
        await vm.initialize();
        await tester.pumpWidget(KioskApp(viewModel: vm));
        expect(find.byKey(const Key('kioskSplashScreen')), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('Services · Coming soon'), findsNWidgets(2));
        expect(find.text('Ready · Services'), findsNothing);
        expect(tester.takeException(), isNull);
        await _tap(tester, find.byKey(const Key('openKioskButton')));
        expect(find.byKey(const Key('welcomeHeading')), findsOneWidget);
        expect(find.text('Coming soon'), findsNWidgets(2));
        final start = tester.widget<PrimaryActionButton>(
          find.byKey(const Key('getStartedButton')),
        );
        expect(start.onPressed, isNull);
        expect(find.text('Choose services'), findsNothing);
        expect(vm.screen, UniversalScreen.welcome);
        expect(tester.takeException(), isNull);
        await _tap(tester, find.byKey(const Key('welcomeLogoGesture')));
        expect(find.byKey(const Key('staffPinField')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('staffPinField')),
          testStaffPin,
        );
        await _tap(tester, find.byKey(const Key('unlockStaffButton')));
        expect(find.byKey(const Key('kioskMainPage')), findsOneWidget);
        await _tap(tester, find.byKey(const Key('configureSettingsButton')));
        expect(find.byKey(const Key('staffPinField')), findsOneWidget);
        expect(vm.hasStaffSession, isFalse);
        expect(settings.value, saved);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('setup presents Services as coming soon without selecting it', (
    tester,
  ) async {
    final vm = testViewModel(servicesEnabled: false);
    addTearDown(vm.dispose);
    await openTestConfiguration(vm);
    vm.openAdminStep(UniversalScreen.adminBusinessMode);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    expect(find.text('Services · Coming soon'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('business-mode-services')));
    expect(vm.configuredMode, BusinessMode.food);
    await _tap(tester, find.byKey(const Key('business-mode-retail')));
    expect(vm.configuredMode, BusinessMode.retail);
    expect(tester.takeException(), isNull);
  });
}
