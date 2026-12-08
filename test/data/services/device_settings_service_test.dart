import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/services/device_settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(
    () =>
        messenger.setMockMethodCallHandler(DeviceSettingsService.channel, null),
  );

  test('system settings opens only the supported Android sections', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(DeviceSettingsService.channel, (
      call,
    ) async {
      calls.add(call);
      return true;
    });
    for (final section in ['wifi', 'bluetooth', 'printing']) {
      expect(await const DeviceSettingsService().open(section), isTrue);
    }
    expect(calls.map((call) => call.method), everyElement('openSettings'));
    expect(calls.map((call) => call.arguments), [
      'wifi',
      'bluetooth',
      'printing',
    ]);
    expect(
      await const DeviceSettingsService().open('arbitrary-intent'),
      isFalse,
    );
    expect(calls, hasLength(3));
  });

  test(
    'unsupported platforms and native failures return unavailable',
    () async {
      expect(await const DeviceSettingsService().open('wifi'), isFalse);
      messenger.setMockMethodCallHandler(
        DeviceSettingsService.channel,
        (_) async => throw PlatformException(code: 'unavailable'),
      );
      expect(await const DeviceSettingsService().open('printing'), isFalse);
    },
  );
}
