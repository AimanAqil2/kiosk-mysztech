import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/domain/models/kiosk_device_settings.dart';

void main() {
  test(
    'default preferences are valid and printer round trips through JSON',
    () {
      expect(const KioskPrinterSettings().isValid, isTrue);
      expect(const KioskConnectionSettings().isValid, isTrue);
      const printer = KioskPrinterSettings(
        transport: PrinterTransport.network,
        host: '192.168.1.40',
        deviceLabel: 'Counter printer',
        paperWidth: 58,
        copies: 2,
      );
      final decoded = KioskPrinterSettings.fromJson(
        jsonDecode(jsonEncode(printer.toJson())) as Map<String, dynamic>,
      );
      expect(decoded.toJson(), printer.toJson());
    },
  );

  test('connection preferences round trip without credentials', () {
    const connection = KioskConnectionSettings(
      deviceName: 'Lobby kiosk',
      outletCode: 'KL-01',
      backendUrl: 'https://example.com/kiosk',
    );
    expect(connection.isValid, isTrue);
    expect(
      KioskConnectionSettings.fromJson(
        jsonDecode(jsonEncode(connection.toJson())) as Map<String, dynamic>,
      ).toJson(),
      connection.toJson(),
    );
  });

  for (final invalid in [
    const KioskPrinterSettings(paperWidth: 42),
    const KioskPrinterSettings(copies: 0),
    const KioskPrinterSettings(copies: 4),
    const KioskPrinterSettings(port: 65536),
    const KioskPrinterSettings(transport: PrinterTransport.network),
    const KioskPrinterSettings(
      transport: PrinterTransport.network,
      host: 'http://printer',
    ),
  ]) {
    test('invalid printer preferences are rejected: ${invalid.toJson()}', () {
      expect(invalid.isValid, isFalse);
      expect(
        () => KioskPrinterSettings.fromJson(invalid.toJson()),
        throwsFormatException,
      );
    });
  }

  for (final url in [
    'http://example.com',
    'https://user:password@example.com',
    'https://example.com?token=secret',
    'https://example.com#token',
    'not-a-url',
  ]) {
    test('unsafe or invalid backend URL is rejected: $url', () {
      final settings = KioskConnectionSettings(backendUrl: url);
      expect(settings.isValid, isFalse);
      expect(
        () => KioskConnectionSettings.fromJson(settings.toJson()),
        throwsFormatException,
      );
    });
  }
}
