import 'package:flutter/services.dart';

class DeviceSettingsService {
  const DeviceSettingsService();

  static const channel = MethodChannel('com.mysztech.kiosk/device_settings');

  Future<bool> open(String section) async {
    if (!['wifi', 'bluetooth', 'printing'].contains(section)) return false;
    try {
      return await channel.invokeMethod<bool>('openSettings', section) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
