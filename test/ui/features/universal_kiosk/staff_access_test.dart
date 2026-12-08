import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/staff_credentials_store.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/domain/services/staff_access.dart';

import '../../../support/kiosk_harness.dart';

class _FailingSettings extends MemoryKioskSettingsStore {
  bool failRead = false;
  bool failWrite = false;
  @override
  Future<String?> read() async {
    if (failRead) throw StateError('Storage unavailable');
    return super.read();
  }

  @override
  Future<void> write(String value) async {
    if (failWrite) throw StateError('Storage unavailable');
    await super.write(value);
  }
}

class _FailingCredentials extends MemoryStaffCredentialsStore {
  @override
  Future<void> write(String value) async =>
      throw StateError('Protected storage unavailable');
}

void main() {
  test(
    'device home access requires its own active PIN prompt and grants no settings session',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      final saved = settings.value;
      expect(await vm.unlockMainPage(testStaffPin), isFalse);
      vm.requestStaffAccess();
      expect(await vm.unlockMainPage(testStaffPin), isFalse);
      vm.cancelStaffAccess();
      vm.requestStaffAccess(returnToMainPage: true);
      await vm.unlockStaff(testStaffPin);
      expect(vm.hasStaffSession, isFalse);
      expect(vm.mainPageAccessRequested, isTrue);
      expect(await vm.unlockMainPage('000000'), isFalse);
      expect(vm.screen, UniversalScreen.welcome);
      vm.cancelStaffAccess();
      expect(await vm.unlockMainPage(testStaffPin), isFalse);
      vm.requestStaffAccess(returnToMainPage: true);
      expect(await vm.unlockMainPage(testStaffPin), isTrue);
      expect(vm.mainPageAccessRequested, isFalse);
      expect(vm.staffPromptVisible, isFalse);
      expect(vm.hasStaffSession, isFalse);
      expect(vm.screen, UniversalScreen.welcome);
      expect(vm.canEditConfiguration, isFalse);
      expect(await vm.unlockMainPage(testStaffPin), isFalse);
      expect(settings.value, saved);
    },
  );

  test(
    'cancelling or replacing a pending home PIN check cannot navigate or unlock settings',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      vm.requestStaffAccess(returnToMainPage: true);
      final pending = vm.unlockMainPage(testStaffPin);
      vm.cancelStaffAccess();
      vm.requestStaffAccess();
      expect(await pending, isFalse);
      expect(vm.staffPromptVisible, isTrue);
      expect(vm.mainPageAccessRequested, isFalse);
      expect(vm.hasStaffSession, isFalse);
      await vm.unlockStaff(testStaffPin);
      expect(vm.hasStaffSession, isTrue);
    },
  );

  test(
    'device home and settings share the persisted PIN attempt limit',
    () async {
      var now = DateTime.utc(2026, 11, 30);
      final settings = MemoryKioskSettingsStore();
      final credentials = MemoryStaffCredentialsStore();
      StaffAccess access() =>
          StaffAccess(store: credentials, iterations: 1000, now: () => now);
      final vm = testViewModel(settingsStore: settings, staffAccess: access());
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.services);
      for (var i = 0; i < 5; i++) {
        vm.requestStaffAccess(returnToMainPage: i.isOdd);
        if (i.isOdd) {
          expect(await vm.unlockMainPage('000000'), isFalse);
        } else {
          await vm.unlockStaff('000000');
        }
      }
      final restarted = testViewModel(
        settingsStore: settings,
        staffAccess: access(),
      );
      addTearDown(restarted.dispose);
      await restarted.initialize();
      restarted.requestStaffAccess(returnToMainPage: true);
      expect(await restarted.unlockMainPage(testStaffPin), isFalse);
      expect(restarted.staffError, contains('Wait 30 seconds'));
      now = now.add(const Duration(seconds: 31));
      expect(await restarted.unlockMainPage(testStaffPin), isTrue);
      expect(restarted.hasStaffSession, isFalse);
    },
  );

  test(
    'AT-01 raw PIN is never saved; verifier is salted and separate from configuration',
    () async {
      final settings = MemoryKioskSettingsStore();
      final credentials = MemoryStaffCredentialsStore();
      final vm = testViewModel(
        settingsStore: settings,
        credentialsStore: credentials,
      );
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      expect(vm.isActivated, isTrue);
      expect(vm.screen, UniversalScreen.welcome);
      expect(settings.value, isNot(contains(testStaffPin)));
      expect(credentials.value, isNot(contains(testStaffPin)));
      expect(
        jsonDecode(settings.value!)['staffCredentialId'],
        jsonDecode(credentials.value!)['salt'],
      );
      final other = StaffAccess(
        store: MemoryStaffCredentialsStore(),
        iterations: 1000,
      );
      await other.create(testStaffPin);
      expect(other.credentialId, isNot(vm.staffAccess.credentialId));
    },
  );

  test('AT-01 weak or mismatched PIN cannot publish activation', () async {
    final settings = MemoryKioskSettingsStore();
    final vm = testViewModel(settingsStore: settings);
    addTearDown(vm.dispose);
    await vm.initialize();
    await vm.activateKiosk(pin: '123', confirmPin: '123');
    expect(vm.isActivated, isFalse);
    expect(settings.value, isNull);
    await vm.activateKiosk(pin: testStaffPin, confirmPin: '000000');
    expect(vm.isActivated, isFalse);
    expect(settings.value, isNull);
  });

  test(
    'AT-09 locked staff routes and writes cannot be reached directly',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      final saved = settings.value;
      final item = vm.catalogForMode(BusinessMode.food).first;
      await vm.beginAdminSetup();
      vm.openAdminStep(UniversalScreen.adminCatalog);
      vm.setConfiguredMode(BusinessMode.retail);
      vm.updateBusinessInformation(
        name: 'Unauthorized',
        email: 'x@example.com',
      );
      vm.updateDisplaySettings(receiptEnabled: false);
      expect(vm.addCategory('Unauthorized'), isFalse);
      expect(vm.renameCategory('Burgers', 'Unauthorized'), isFalse);
      expect(vm.removeCategory('Burgers'), isFalse);
      vm.addCatalogItem(
        name: 'Unauthorized',
        category: 'Burgers',
        priceMinor: 100,
      );
      vm.updateCatalogItem(item.copyWith(name: 'Unauthorized'));
      vm.removeCatalogItem(item);
      await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
      expect(vm.screen, UniversalScreen.welcome);
      expect(vm.hasStaffSession, isFalse);
      expect(vm.configuredMode, BusinessMode.food);
      expect(vm.catalogForMode(BusinessMode.food).first.name, item.name);
      expect(settings.value, saved);
      await vm.startMode(BusinessMode.retail);
      expect(vm.screen, UniversalScreen.welcome);
      await openTestCatalog(vm);
      vm.requestStaffAccess();
      await vm.unlockStaff(testStaffPin);
      expect(vm.hasStaffSession, isFalse);
    },
  );

  test(
    'AT-09 five incorrect PINs persist a cooldown across process restart',
    () async {
      var now = DateTime.utc(2026, 11, 25);
      final settings = MemoryKioskSettingsStore();
      final credentials = MemoryStaffCredentialsStore();
      StaffAccess access() =>
          StaffAccess(store: credentials, iterations: 1000, now: () => now);
      final vm = testViewModel(settingsStore: settings, staffAccess: access());
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      vm.requestStaffAccess();
      for (var attempt = 0; attempt < 5; attempt++) {
        await vm.unlockStaff('000000');
      }
      expect(vm.hasStaffSession, isFalse);
      expect(vm.staffError, contains('Wait 30 seconds'));
      final restarted = testViewModel(
        settingsStore: settings,
        staffAccess: access(),
      );
      addTearDown(restarted.dispose);
      await restarted.initialize();
      restarted.requestStaffAccess();
      await restarted.unlockStaff(testStaffPin);
      expect(restarted.hasStaffSession, isFalse);
      now = now.add(const Duration(seconds: 31));
      await restarted.unlockStaff(testStaffPin);
      expect(restarted.hasStaffSession, isTrue);
      expect(restarted.isAdmin, isTrue);
    },
  );

  test(
    'AT-10 discard rolls back configuration and staff exit clears access and back stack',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      final saved = settings.value;
      await openTestConfiguration(vm);
      vm.setConfiguredMode(BusinessMode.retail);
      await vm.continueAdminMode();
      vm.addCategory('Unsaved');
      vm.exitAdminSetup();
      expect(vm.configuredMode, BusinessMode.food);
      expect(
        vm.categoriesForMode(BusinessMode.retail),
        isNot(contains('Unsaved')),
      );
      expect(vm.hasStaffSession, isFalse);
      vm.goBack();
      vm.openAdminStep(UniversalScreen.adminCatalog);
      expect(vm.screen, UniversalScreen.welcome);
      expect(settings.value, saved);
    },
  );

  test(
    'AT-10 staff save publishes the mode only after a successful explicit save',
    () async {
      final settings = _FailingSettings();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      final saved = settings.value;
      await openTestConfiguration(vm);
      vm.setConfiguredMode(BusinessMode.services);
      await vm.continueAdminMode();
      settings.failWrite = true;
      await vm.activateKiosk();
      expect(settings.value, saved);
      expect(vm.hasStaffSession, isTrue);
      vm.exitAdminSetup();
      expect(vm.configuredMode, BusinessMode.food);
      settings.failWrite = false;
      await configureTestMode(vm, BusinessMode.services);
      expect(vm.configuredMode, BusinessMode.services);
      expect(vm.screen, UniversalScreen.welcome);
      expect(vm.hasStaffSession, isFalse);
      final restarted = testViewModel(settingsStore: settings);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.configuredMode, BusinessMode.services);
    },
  );

  for (final scenario in [
    'corrupt',
    'read failure',
    'missing verifier',
    'incomplete',
    'invalid mode',
    'invalid table range',
  ]) {
    test(
      'AT-10 $scenario fails closed without ordering, PIN creation or deleting data',
      () async {
        final settings = _FailingSettings();
        final vm = testViewModel(settingsStore: settings);
        addTearDown(vm.dispose);
        await configureTestMode(vm, BusinessMode.food);
        if (scenario == 'corrupt') settings.value = '{invalid';
        if (scenario == 'read failure') settings.failRead = true;
        if (scenario == 'missing verifier') {
          final data = jsonDecode(settings.value!) as Map<String, dynamic>;
          data.remove('staffCredentialId');
          settings.value = jsonEncode(data);
        }
        if (scenario == 'incomplete' ||
            scenario == 'invalid mode' ||
            scenario == 'invalid table range') {
          final data = jsonDecode(settings.value!) as Map<String, dynamic>;
          if (scenario == 'incomplete') data['activated'] = false;
          if (scenario == 'invalid mode') data['mode'] = 'unsupported';
          if (scenario == 'invalid table range') data['maxTableNumber'] = 1000;
          settings.value = jsonEncode(data);
        }
        final saved = settings.value;
        final restarted = testViewModel(settingsStore: settings);
        addTearDown(restarted.dispose);
        await restarted.initialize();
        expect(restarted.screen, UniversalScreen.recovery);
        await restarted.startMode(BusinessMode.food);
        await restarted.beginAdminSetup();
        restarted.requestStaffAccess();
        restarted.openAdminStep(UniversalScreen.adminReview);
        await restarted.activateKiosk(
          pin: testStaffPin,
          confirmPin: testStaffPin,
        );
        expect(restarted.screen, UniversalScreen.recovery);
        expect(restarted.staffPromptVisible, isFalse);
        expect(restarted.hasStaffSession, isFalse);
        expect(settings.value, saved);
      },
    );
  }

  test(
    'AT-01 protected-storage failure keeps first setup unactivated',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(
        settingsStore: settings,
        credentialsStore: _FailingCredentials(),
      );
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      expect(vm.isActivated, isFalse);
      expect(vm.isAdmin, isTrue);
      expect(settings.value, isNull);
      expect(vm.settingsError, isNotNull);
    },
  );
}
