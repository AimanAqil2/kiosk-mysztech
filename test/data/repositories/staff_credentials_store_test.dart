import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/staff_credentials_store.dart';
import 'package:kiosk/domain/services/staff_access.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'Android credential reads and writes disable destructive automatic reset',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'read' ? 'stored verifier' : null;
      });
      final store = DeviceStaffCredentialsStore();
      expect(await store.read(), 'stored verifier');
      await store.write('new verifier');
      expect(calls.map((call) => call.method), ['read', 'write']);
      for (final call in calls) {
        final args = call.arguments as Map;
        expect((args['options'] as Map)['resetOnError'], 'false');
        expect(args['key'], 'mysztech.staff-verifier.v1');
      }
    },
  );

  test(
    'native security failure propagates without deletion or fallback storage',
    () async {
      final methods = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        throw PlatformException(
          code: 'Exception encountered',
          message: 'Failed to generate key pair',
        );
      });
      final store = DeviceStaffCredentialsStore();
      await expectLater(store.read(), throwsA(isA<StaffStorageUnavailable>()));
      await expectLater(
        store.write('verifier'),
        throwsA(isA<StaffStorageUnavailable>()),
      );
      expect(methods, ['read', 'write']);
    },
  );
}
