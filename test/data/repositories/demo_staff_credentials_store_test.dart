import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/demo_staff_credentials_store.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/staff_credentials_store.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/domain/services/staff_access.dart';

import '../../support/kiosk_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mysztech/demo_staff_storage');
  const secureChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  String? saved;
  final calls = <String>[];

  setUp(() {
    saved = null;
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(secureChannel, (_) async {
      fail('The explicit demo adapter must not invoke the broken keystore.');
    });
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'readVerifier':
          return saved;
        case 'writeVerifier':
          saved = (call.arguments as Map)['verifier'] as String;
          return null;
      }
      throw MissingPluginException();
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(secureChannel, null);
  });

  test(
    'Android debug demo uses compatibility storage; other platforms do not',
    () {
      expect(usesDemoStaffStorage, isTrue);
      expect(
        createDeviceStaffCredentialsStore(),
        isA<DemoStaffCredentialsStore>(),
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(usesDemoStaffStorage, isFalse);
      expect(
        createDeviceStaffCredentialsStore(),
        isA<DeviceStaffCredentialsStore>(),
      );
    },
  );

  test(
    'only salted verifier metadata crosses the channel and PIN works after restart',
    () async {
      final access = StaffAccess(
        store: DemoStaffCredentialsStore(),
        iterations: 1000,
      );
      await access.load();
      expect(access.hasPin, isFalse);
      await access.create(testStaffPin);
      expect(saved, isNot(contains(testStaffPin)));
      expect(
        (jsonDecode(saved!) as Map).keys,
        unorderedEquals([
          'version',
          'salt',
          'hash',
          'iterations',
          'failures',
          'blockedUntil',
        ]),
      );
      final restarted = StaffAccess(
        store: DemoStaffCredentialsStore(),
        iterations: 1000,
      );
      await restarted.load();
      expect(await restarted.verify('000000'), StaffPinResult.incorrect);
      expect(await restarted.verify(testStaffPin), StaffPinResult.verified);
    },
  );

  test('attempt cooldown survives adapter and process restart', () async {
    var now = DateTime.utc(2026, 11, 25);
    StaffAccess access() => StaffAccess(
      store: DemoStaffCredentialsStore(),
      iterations: 1000,
      now: () => now,
    );
    final original = access();
    await original.create(testStaffPin);
    for (var i = 0; i < 5; i++) {
      await original.verify('000000');
    }
    final restarted = access();
    await restarted.load();
    expect(await restarted.verify(testStaffPin), StaffPinResult.locked);
    now = now.add(const Duration(seconds: 31));
    expect(await restarted.verify(testStaffPin), StaffPinResult.verified);
  });

  test('raw PIN and extra credential fields cannot be written', () async {
    final store = DemoStaffCredentialsStore();
    await expectLater(store.write(testStaffPin), throwsFormatException);
    await expectLater(
      store.write(jsonEncode({'pin': testStaffPin})),
      throwsFormatException,
    );
    final access = StaffAccess(store: store, iterations: 1000);
    await access.create(testStaffPin);
    final original = saved;
    calls.clear();
    await expectLater(
      store.write(
        jsonEncode({...jsonDecode(saved!) as Map, 'pin': testStaffPin}),
      ),
      throwsFormatException,
    );
    expect(calls, isEmpty);
    expect(saved, original);
  });

  test(
    'unreadable or protected-existing storage cannot become fresh PIN setup',
    () async {
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(code: 'demo_storage_unavailable');
      });
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(
        settingsStore: settings,
        credentialsStore: DemoStaffCredentialsStore(),
        allowLegacySetupUpgrade: true,
      );
      addTearDown(vm.dispose);
      await vm.initialize();
      await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
      expect(vm.screen, UniversalScreen.recovery);
      expect(vm.canEditConfiguration, isFalse);
      expect(vm.settingsError, contains('Demo staff storage'));
      expect(saved, isNull);
      expect(settings.value, isNull);
    },
  );

  test('missing native handler fails closed without fallback', () async {
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(
      DemoStaffCredentialsStore().read(),
      throwsA(isA<DemoStaffStorageUnavailable>()),
    );
  });

  test(
    'failed attempt-state write never grants a verified staff session',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(
        settingsStore: settings,
        credentialsStore: DemoStaffCredentialsStore(),
      );
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'readVerifier') return saved;
        throw PlatformException(code: 'demo_storage_unavailable');
      });
      vm.requestStaffAccess();
      await vm.unlockStaff(testStaffPin);
      expect(vm.hasStaffSession, isFalse);
      expect(vm.screen, UniversalScreen.recovery);
    },
  );
}
