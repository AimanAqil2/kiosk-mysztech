import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

abstract interface class StaffCredentialsStore {
  Future<String?> read();
  Future<void> write(String value);
}

class StaffStorageUnavailable implements Exception {
  const StaffStorageUnavailable();
}

class DemoStaffStorageUnavailable implements Exception {
  const DemoStaffStorageUnavailable();
}

enum StaffPinResult { verified, incorrect, locked }

// This demo boundary is separate from live operator/device authorization.
class StaffAccess {
  StaffAccess({
    required this.store,
    this.iterations = 210000,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final StaffCredentialsStore store;
  final int iterations;
  final DateTime Function() now;
  Map<String, dynamic>? _verifier;
  bool _busy = false;

  bool get hasPin => _verifier != null;
  String? get credentialId => _verifier?['salt'] as String?;
  DateTime? get blockedUntil {
    final value = _verifier?['blockedUntil'] as int?;
    return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
  }

  Future<void> load() async {
    final saved = await store.read();
    if (saved == null) {
      _verifier = null;
      return;
    }
    _verifier = parseVerifier(saved);
  }

  static Map<String, dynamic> parseVerifier(String saved) {
    final decoded = jsonDecode(saved);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid staff credential data');
    }
    final data = decoded;
    const fields = {
      'version',
      'salt',
      'hash',
      'iterations',
      'failures',
      'blockedUntil',
    };
    if (data.length != fields.length || !data.keys.every(fields.contains)) {
      throw const FormatException('Invalid staff credential fields');
    }
    if (data['iterations'] is! int ||
        data['failures'] is! int ||
        data['salt'] is! String ||
        data['hash'] is! String) {
      throw const FormatException('Invalid staff credential types');
    }
    final rounds = data['iterations'] as int;
    if (data['version'] != 1 ||
        rounds < 1000 ||
        rounds > 1000000 ||
        base64Decode(data['salt'] as String).length != 32 ||
        base64Decode(data['hash'] as String).length != 32 ||
        (data['failures'] as int) < 0 ||
        (data['failures'] as int) > 5 ||
        (data['blockedUntil'] != null && data['blockedUntil'] is! int)) {
      throw const FormatException('Invalid staff credential data');
    }
    return data;
  }

  static bool validPin(String pin) => RegExp(r'^\d{6}$').hasMatch(pin);

  Future<List<int>> _derive(String pin, List<int> salt, int rounds) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: rounds,
      bits: 256,
    ).deriveKeyFromPassword(password: pin, nonce: salt);
    return key.extractBytes();
  }

  Future<void> create(String pin) async {
    if (!validPin(pin) || _busy) {
      throw ArgumentError('A six-digit staff PIN is required');
    }
    _busy = true;
    try {
      final random = Random.secure();
      final salt = List<int>.generate(32, (_) => random.nextInt(256));
      final data = <String, dynamic>{
        'version': 1,
        'salt': base64Encode(salt),
        'hash': base64Encode(await _derive(pin, salt, iterations)),
        'iterations': iterations,
        'failures': 0,
        'blockedUntil': null,
      };
      await store.write(jsonEncode(data));
      _verifier = data;
    } finally {
      _busy = false;
    }
  }

  Future<StaffPinResult> verify(String pin) async {
    if (_busy) return StaffPinResult.locked;
    final saved = _verifier;
    if (saved == null) throw StateError('Staff access is not configured');
    if (blockedUntil?.isAfter(now()) == true) return StaffPinResult.locked;
    _busy = true;
    try {
      final actual = await _derive(
        pin,
        base64Decode(saved['salt'] as String),
        saved['iterations'] as int,
      );
      final expected = base64Decode(saved['hash'] as String);
      var difference = actual.length ^ expected.length;
      for (var i = 0; i < expected.length; i++) {
        difference |= actual[i] ^ expected[i];
      }
      final correct = difference == 0;
      final failures = blockedUntil != null ? 0 : saved['failures'] as int;
      final next = <String, dynamic>{
        ...saved,
        'failures': correct ? 0 : failures + 1,
        'blockedUntil': !correct && failures + 1 >= 5
            ? now().add(const Duration(seconds: 30)).millisecondsSinceEpoch
            : null,
      };
      // Keep the failure state in memory even if persistence fails; caller fails closed.
      _verifier = next;
      await store.write(jsonEncode(next));
      return correct
          ? StaffPinResult.verified
          : next['blockedUntil'] != null
          ? StaffPinResult.locked
          : StaffPinResult.incorrect;
    } finally {
      _busy = false;
    }
  }
}
