import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/staff_credentials_store.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/domain/services/staff_access.dart';

import '../../../support/kiosk_harness.dart';

class _UnavailableCredentials extends MemoryStaffCredentialsStore {
  @override
  Future<String?> read() async => throw const StaffStorageUnavailable();
}

Future<String> legacySettings(BusinessMode mode) async {
  final settings = MemoryKioskSettingsStore();
  final original = testViewModel(settingsStore: settings);
  try {
    await configureTestMode(original, mode);
    await openTestConfiguration(original);
    original.updateBusinessInformation(
      name: 'Existing business',
      email: 'existing@example.com',
      address: 'Existing address',
    );
    original.openAdminStep(UniversalScreen.adminCatalog);
    original.addCategory('Custom category');
    original.addCatalogItem(
      name: 'Custom item',
      category: 'Custom category',
      priceMinor: 1234,
      durationMinutes: mode == BusinessMode.services ? 45 : null,
    );
    await original.activateKiosk();
    final data = jsonDecode(settings.value!) as Map<String, dynamic>;
    data.remove('configVersion');
    data.remove('staffCredentialId');
    return jsonEncode(data);
  } finally {
    original.dispose();
  }
}

void main() {
  test(
    'Android storage failure stays locked even during an operator upgrade',
    () async {
      final settings = MemoryKioskSettingsStore()
        ..value = await legacySettings(BusinessMode.food);
      final original = settings.value;
      final vm = testViewModel(
        settingsStore: settings,
        credentialsStore: _UnavailableCredentials(),
        allowLegacySetupUpgrade: true,
      );
      addTearDown(vm.dispose);
      await vm.initialize();
      expect(vm.screen, UniversalScreen.recovery);
      expect(
        vm.settingsError,
        contains('protected staff storage is unavailable'),
      );
      expect(vm.canEditConfiguration, isFalse);
      expect(vm.isUpgradingLegacySetup, isFalse);
      await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
      expect(settings.value, original);
    },
  );
  test(
    'normal launch identifies legacy data without changing it or creating a PIN',
    () async {
      final settings = MemoryKioskSettingsStore()
        ..value = await legacySettings(BusinessMode.food);
      final original = settings.value;
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await vm.initialize();
      expect(vm.screen, UniversalScreen.recovery);
      expect(vm.settingsError, contains('older demo'));
      expect(vm.canEditConfiguration, isFalse);
      expect(vm.canOrder, isFalse);
      expect(vm.staffAccess.hasPin, isFalse);
      await vm.initialize();
      expect(settings.value, original);
    },
  );

  for (final mode in BusinessMode.values) {
    test(
      'explicit ${mode.name} upgrade preserves all catalogues and survives a normal restart',
      () async {
        final settings = MemoryKioskSettingsStore()
          ..value = await legacySettings(mode);
        final original = settings.value;
        final credentials = MemoryStaffCredentialsStore();
        final vm = testViewModel(
          settingsStore: settings,
          credentialsStore: credentials,
          allowLegacySetupUpgrade: true,
        );
        addTearDown(vm.dispose);
        await vm.initialize();
        expect(vm.isUpgradingLegacySetup, isTrue);
        expect(vm.canOrder, isFalse);
        expect(vm.businessName, 'Existing business');
        expect(vm.configuredMode, mode);
        expect(settings.value, original);
        await vm.activateKiosk(pin: '12', confirmPin: '12');
        expect(settings.value, original);
        await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
        expect(vm.screen, UniversalScreen.welcome);
        expect(vm.isUpgradingLegacySetup, isFalse);
        final saved = jsonDecode(settings.value!) as Map<String, dynamic>;
        final previous = jsonDecode(original!) as Map<String, dynamic>;
        for (final key in previous.keys.where(
          (key) => key != 'appointmentTimes',
        )) {
          expect(saved[key], previous[key], reason: key);
        }
        expect(saved['configVersion'], 2);
        expect(saved['staffCredentialId'], isNotNull);
        final restarted = testViewModel(
          settingsStore: settings,
          credentialsStore: credentials,
        );
        addTearDown(restarted.dispose);
        await restarted.initialize();
        expect(restarted.screen, UniversalScreen.welcome);
        expect(restarted.configuredMode, mode);
        restarted.requestStaffAccess();
        await restarted.unlockStaff(testStaffPin);
        expect(restarted.hasStaffSession, isTrue);
      },
    );
  }

  for (final scenario in [
    'corrupt',
    'invalid legacy',
    'current missing PIN',
    'unknown schema',
    'existing verifier',
  ]) {
    test('upgrade authorization cannot bypass $scenario', () async {
      final data =
          jsonDecode(await legacySettings(BusinessMode.food))
              as Map<String, dynamic>;
      if (scenario == 'invalid legacy') data['email'] = 'invalid';
      if (scenario == 'current missing PIN') data['configVersion'] = 2;
      if (scenario == 'unknown schema') data['configVersion'] = 99;
      final settings = MemoryKioskSettingsStore()
        ..value = scenario == 'corrupt' ? '{broken' : jsonEncode(data);
      final credentials = MemoryStaffCredentialsStore();
      final vm = testViewModel(
        settingsStore: settings,
        credentialsStore: credentials,
        allowLegacySetupUpgrade: true,
      );
      addTearDown(vm.dispose);
      if (scenario == 'existing verifier') {
        await vm.staffAccess.create(testStaffPin);
      }
      final original = settings.value;
      final verifier = credentials.value;
      await vm.initialize();
      await vm.beginAdminSetup();
      await vm.activateKiosk(pin: '654321', confirmPin: '654321');
      expect(vm.screen, UniversalScreen.recovery);
      expect(vm.isUpgradingLegacySetup, isFalse);
      expect(vm.canOrder, isFalse);
      expect(settings.value, original);
      expect(credentials.value, verifier);
    });
  }

  testWidgets(
    'operator upgrade explains preservation and opens saved review with PIN fields',
    (tester) async {
      final settings = MemoryKioskSettingsStore()
        ..value = await legacySettings(BusinessMode.food);
      final original = settings.value;
      final vm = testViewModel(
        settingsStore: settings,
        allowLegacySetupUpgrade: true,
      );
      addTearDown(vm.dispose);
      await vm.initialize();
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      expect(find.text('Upgrade existing kiosk'), findsOneWidget);
      expect(find.textContaining('catalogue have been kept'), findsOneWidget);
      await tester.tap(find.byKey(const Key('setupGetStartedButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('createStaffPinField')), findsOneWidget);
      expect(find.byKey(const Key('confirmStaffPinField')), findsOneWidget);
      expect(find.textContaining('Existing business'), findsWidgets);
      expect(settings.value, original);
      expect(tester.takeException(), isNull);
    },
  );
}
