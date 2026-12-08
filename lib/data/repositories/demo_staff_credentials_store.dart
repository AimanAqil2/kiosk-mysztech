import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/services/staff_access.dart';
import 'staff_credentials_store.dart';

// This app is an offline design demo. Release/profile builds must not select
// the sandbox compatibility store, even when a launch define requests it.
bool get usesDemoStaffStorage =>
    kDebugMode &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android &&
    const bool.fromEnvironment('KIOSK_DEMO_COMPATIBILITY', defaultValue: true);

StaffCredentialsStore createDeviceStaffCredentialsStore() =>
    usesDemoStaffStorage
    ? DemoStaffCredentialsStore()
    : DeviceStaffCredentialsStore();

class DemoStaffCredentialsStore implements StaffCredentialsStore {
  static const _channel = MethodChannel('mysztech/demo_staff_storage');

  @override
  Future<String?> read() async {
    try {
      return await _channel.invokeMethod<String>('readVerifier');
    } on PlatformException {
      throw const DemoStaffStorageUnavailable();
    } on MissingPluginException {
      throw const DemoStaffStorageUnavailable();
    }
  }

  @override
  Future<void> write(String value) async {
    // Reject raw PINs and unexpected payloads before crossing the platform
    // boundary. Only the salted verifier and attempt metadata may be saved.
    StaffAccess.parseVerifier(value);
    try {
      await _channel.invokeMethod<void>('writeVerifier', {'verifier': value});
    } on PlatformException {
      throw const DemoStaffStorageUnavailable();
    } on MissingPluginException {
      throw const DemoStaffStorageUnavailable();
    }
  }
}
