enum PrinterTransport { none, usb, bluetooth, network }

class KioskPrinterSettings {
  const KioskPrinterSettings({
    this.transport = PrinterTransport.none,
    this.deviceLabel = '',
    this.host = '',
    this.port = 9100,
    this.paperWidth = 80,
    this.copies = 1,
  });

  final PrinterTransport transport;
  final String deviceLabel;
  final String host;
  final int port;
  final int paperWidth;
  final int copies;

  bool get isValid =>
      deviceLabel.length <= 80 &&
      host.length <= 253 &&
      [58, 80].contains(paperWidth) &&
      copies >= 1 &&
      copies <= 3 &&
      port >= 1 &&
      port <= 65535 &&
      (transport != PrinterTransport.network ||
          RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9.\-]*$').hasMatch(host));

  factory KioskPrinterSettings.fromJson(Map<String, dynamic> json) {
    final settings = KioskPrinterSettings(
      transport: PrinterTransport.values.byName(json['transport'] as String),
      deviceLabel: json['deviceLabel'] as String,
      host: json['host'] as String,
      port: json['port'] as int,
      paperWidth: json['paperWidth'] as int,
      copies: json['copies'] as int,
    );
    if (!settings.isValid) {
      throw const FormatException('Invalid printer settings');
    }
    return settings;
  }

  Map<String, dynamic> toJson() => {
    'transport': transport.name,
    'deviceLabel': deviceLabel,
    'host': host,
    'port': port,
    'paperWidth': paperWidth,
    'copies': copies,
  };
}

class KioskConnectionSettings {
  const KioskConnectionSettings({
    this.deviceName = 'MYSZTECH Kiosk',
    this.outletCode = '',
    this.backendUrl = '',
  });

  final String deviceName;
  final String outletCode;
  final String backendUrl;

  bool get isValid {
    if (deviceName.trim().isEmpty ||
        deviceName.length > 80 ||
        outletCode.length > 80) {
      return false;
    }
    if (backendUrl.isEmpty) return true;
    if (backendUrl.length > 2048) return false;
    final uri = Uri.tryParse(backendUrl);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }

  factory KioskConnectionSettings.fromJson(Map<String, dynamic> json) {
    final settings = KioskConnectionSettings(
      deviceName: json['deviceName'] as String,
      outletCode: json['outletCode'] as String,
      backendUrl: json['backendUrl'] as String,
    );
    if (!settings.isValid) {
      throw const FormatException('Invalid connection settings');
    }
    return settings;
  }

  Map<String, dynamic> toJson() => {
    'deviceName': deviceName,
    'outletCode': outletCode,
    'backendUrl': backendUrl,
  };
}
