import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/kiosk_device_settings.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

import '../../../support/kiosk_harness.dart';

class _FailingStore extends MemoryKioskSettingsStore {
  bool failWrite = false;
  @override
  Future<void> write(String value) async {
    if (failWrite) throw StateError('Storage unavailable');
    await super.write(value);
  }
}

void main() {
  test(
    'staff hub permits direct navigation; locked customers cannot change device preferences',
    () async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      final saved = store.value;
      for (final screen in [
        UniversalScreen.staffSettings,
        UniversalScreen.staffPrinter,
        UniversalScreen.staffConnection,
        UniversalScreen.staffDevice,
      ]) {
        vm.openAdminStep(screen);
        expect(vm.screen, UniversalScreen.welcome);
      }
      expect(
        vm.updatePrinterSettings(const KioskPrinterSettings(paperWidth: 58)),
        isFalse,
      );
      expect(
        vm.updateConnectionSettings(
          const KioskConnectionSettings(deviceName: 'Unauthorized'),
        ),
        isFalse,
      );
      expect(await vm.saveStaffSettings(), isFalse);
      expect(vm.addAppointmentTime('16:45'), isFalse);
      expect(store.value, saved);
      await openTestConfiguration(vm);
      expect(vm.screen, UniversalScreen.staffSettings);
      expect(vm.hasUnsavedSettings, isFalse);
      for (final screen in [
        UniversalScreen.staffDevice,
        UniversalScreen.staffPrinter,
        UniversalScreen.adminDisplay,
        UniversalScreen.adminBusinessInfo,
        UniversalScreen.staffConnection,
      ]) {
        vm.openAdminStep(screen);
        expect(vm.screen, screen);
      }
      vm.goBack();
      expect(vm.screen, UniversalScreen.staffSettings);
    },
  );

  test(
    'printer, connection and appointment edits persist without ending the staff session',
    () async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.services);
      await openTestConfiguration(vm);
      const printer = KioskPrinterSettings(
        transport: PrinterTransport.network,
        host: '192.168.1.40',
        paperWidth: 58,
        copies: 2,
      );
      const connection = KioskConnectionSettings(
        deviceName: 'Lobby kiosk',
        outletCode: 'KL-01',
        backendUrl: 'https://example.com/kiosk',
      );
      expect(vm.updatePrinterSettings(printer), isTrue);
      expect(vm.updateConnectionSettings(connection), isTrue);
      expect(vm.addAppointmentTime('16:45'), isTrue);
      expect(vm.addAppointmentTime('16:45'), isFalse);
      expect(vm.addAppointmentTime('25:10'), isFalse);
      vm.removeAppointmentTime('10:00');
      expect(vm.hasUnsavedSettings, isTrue);
      expect(await vm.saveStaffSettings(), isTrue);
      expect(vm.hasStaffSession, isTrue);
      expect(vm.screen, UniversalScreen.staffSettings);
      expect(vm.hasUnsavedSettings, isFalse);
      final restarted = testViewModel(settingsStore: store);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.printerSettings.toJson(), printer.toJson());
      expect(restarted.connectionSettings.toJson(), connection.toJson());
      expect(restarted.appointmentTimes, contains('16:45'));
      expect(restarted.appointmentTimes, isNot(contains('10:00')));
      expect(restarted.hasStaffSession, isFalse);
    },
  );

  test(
    'discard restores all device preferences and appointment slots',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      final oldTimes = vm.appointmentTimes;
      await openTestConfiguration(vm);
      vm.updatePrinterSettings(const KioskPrinterSettings(paperWidth: 58));
      vm.updateConnectionSettings(
        const KioskConnectionSettings(deviceName: 'Unsaved'),
      );
      vm.addAppointmentTime('16:45');
      vm.setConfiguredMode(BusinessMode.retail);
      vm.exitAdminSetup();
      expect(vm.printerSettings.paperWidth, 80);
      expect(vm.connectionSettings.deviceName, 'MYSZTECH Kiosk');
      expect(vm.appointmentTimes, oldTimes);
      expect(vm.configuredMode, BusinessMode.food);
      expect(vm.hasStaffSession, isFalse);
    },
  );

  test(
    'failed write preserves saved configuration and allows staff retry',
    () async {
      final store = _FailingStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      final saved = store.value;
      await openTestConfiguration(vm);
      vm.updatePrinterSettings(const KioskPrinterSettings(paperWidth: 58));
      store.failWrite = true;
      expect(await vm.saveStaffSettings(), isFalse);
      expect(store.value, saved);
      expect(vm.hasUnsavedSettings, isTrue);
      expect(vm.hasStaffSession, isTrue);
      store.failWrite = false;
      expect(await vm.saveStaffSettings(), isTrue);
      expect(vm.hasUnsavedSettings, isFalse);
    },
  );

  test(
    'existing configuration without new preferences loads defaults without a write',
    () async {
      final store = MemoryKioskSettingsStore();
      final first = testViewModel(settingsStore: store);
      addTearDown(first.dispose);
      await configureTestMode(first, BusinessMode.retail);
      final data = jsonDecode(store.value!) as Map<String, dynamic>;
      data.remove('printerSettings');
      data.remove('connectionSettings');
      store.value = jsonEncode(data);
      final original = store.value;
      final restarted = testViewModel(settingsStore: store);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.recoveryRequired, isFalse);
      expect(restarted.printerSettings.paperWidth, 80);
      await openTestConfiguration(restarted);
      expect(restarted.hasUnsavedSettings, isFalse);
      expect(store.value, original);
    },
  );

  test(
    'corrupt device preferences stay in recovery without resetting staff access',
    () async {
      final store = MemoryKioskSettingsStore();
      final first = testViewModel(settingsStore: store);
      addTearDown(first.dispose);
      await configureTestMode(first, BusinessMode.food);
      final data = jsonDecode(store.value!) as Map<String, dynamic>;
      (data['printerSettings'] as Map)['paperWidth'] = 42;
      store.value = jsonEncode(data);
      final saved = store.value;
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await vm.initialize();
      expect(vm.recoveryRequired, isTrue);
      expect(vm.canOrder, isFalse);
      vm.openAdminStep(UniversalScreen.staffPrinter);
      expect(vm.screen, UniversalScreen.recovery);
      expect(store.value, saved);
    },
  );
}
