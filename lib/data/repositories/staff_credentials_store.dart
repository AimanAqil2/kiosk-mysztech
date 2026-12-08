import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import '../../domain/services/staff_access.dart';

class DeviceStaffCredentialsStore implements StaffCredentialsStore {
  static const _key = 'mysztech.staff-verifier.v1';
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    // Never let the plugin erase credentials after a device/keystore error.
    aOptions: AndroidOptions(resetOnError: false),
  );

  @override
  Future<String?> read() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      throw const StaffStorageUnavailable();
    }
  }

  @override
  Future<void> write(String value) async {
    try {
      await _storage.write(key: _key, value: value);
    } on PlatformException {
      throw const StaffStorageUnavailable();
    }
  }
}

class MemoryStaffCredentialsStore implements StaffCredentialsStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;
}
