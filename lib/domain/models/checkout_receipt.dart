import 'universal_kiosk_models.dart';

enum DemoPaymentMethod {
  payAtCounter('Pay at Counter', false),
  card('Debit / Credit Card', true),
  qr('QR Payment', true);

  const DemoPaymentMethod(this.label, this.isElectronicallyPaid);

  final String label;
  final bool isElectronicallyPaid;
}

class KioskCheckoutCharges {
  const KioskCheckoutCharges({
    this.taxBasisPoints = 0,
    this.serviceBasisPoints = 0,
  });

  final int taxBasisPoints;
  final int serviceBasisPoints;
  bool get isValid =>
      taxBasisPoints >= 0 &&
      taxBasisPoints <= 10000 &&
      serviceBasisPoints >= 0 &&
      serviceBasisPoints <= 10000;

  static int? parseRate(String value) {
    final text = value.trim();
    if (!RegExp(r'^\d{1,3}(\.\d{1,2})?$').hasMatch(text)) return null;
    final parts = text.split('.');
    final result =
        int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
    return result <= 10000 ? result : null;
  }

  static String rateLabel(int basisPoints) => (basisPoints / 100)
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '');

  factory KioskCheckoutCharges.fromJson(Map<String, dynamic> json) {
    final result = KioskCheckoutCharges(
      taxBasisPoints: json['taxBasisPoints'] as int,
      serviceBasisPoints: json['serviceBasisPoints'] as int,
    );
    if (!result.isValid) throw const FormatException('Invalid demo charges');
    return result;
  }

  Map<String, dynamic> toJson() => {
    'taxBasisPoints': taxBasisPoints,
    'serviceBasisPoints': serviceBasisPoints,
  };
}

class CheckoutAmounts {
  CheckoutAmounts.fromLines(List<CartLine> lines, this.charges)
    : baseMinor = lines.fold(
        0,
        (sum, line) => sum + line.product.priceMinor * line.quantity,
      ),
      variantsMinor = lines.fold(
        0,
        (sum, line) =>
            sum + (line.variant?.surchargeMinor ?? 0) * line.quantity,
      ),
      addOnsMinor = lines.fold(
        0,
        (sum, line) =>
            sum +
            line.addOns.fold<int>(0, (n, extra) => n + extra.surchargeMinor) *
                line.quantity,
      ) {
    if (!charges.isValid ||
        baseMinor < 0 ||
        variantsMinor < 0 ||
        addOnsMinor < 0) {
      throw ArgumentError('Invalid checkout amounts');
    }
  }

  final KioskCheckoutCharges charges;
  final int baseMinor;
  final int variantsMinor;
  final int addOnsMinor;
  int get subtotalMinor => baseMinor + variantsMinor + addOnsMinor;
  // Both demo charges independently use the complete item subtotal. Round each
  // charge once to the nearest sen, half up; do not compound tax on service.
  int get taxMinor => (subtotalMinor * charges.taxBasisPoints + 5000) ~/ 10000;
  int get serviceMinor =>
      (subtotalMinor * charges.serviceBasisPoints + 5000) ~/ 10000;
  int get totalMinor => subtotalMinor + taxMinor + serviceMinor;
}

class DemoReceiptSnapshot {
  factory DemoReceiptSnapshot({
    required String reference,
    required DateTime createdAt,
    required BusinessMode mode,
    required String businessName,
    required String email,
    required String phone,
    required String address,
    required String header,
    required String footer,
    required String deviceName,
    required String outletCode,
    required List<CartLine> lines,
    required KioskCheckoutCharges charges,
    DemoPaymentMethod paymentMethod = DemoPaymentMethod.payAtCounter,
    String orderContext = '',
    bool isSample = false,
  }) {
    final frozenLines = List<CartLine>.unmodifiable(
      lines.map(
        (line) =>
            line.copyWith(addOns: List<KioskOption>.unmodifiable(line.addOns)),
      ),
    );
    return DemoReceiptSnapshot._(
      reference,
      createdAt.toUtc(),
      mode,
      businessName,
      email,
      phone,
      address,
      header,
      footer,
      deviceName,
      outletCode,
      orderContext,
      frozenLines,
      CheckoutAmounts.fromLines(frozenLines, charges),
      paymentMethod,
      isSample,
    );
  }

  const DemoReceiptSnapshot._(
    this.reference,
    this.createdAt,
    this.mode,
    this.businessName,
    this.email,
    this.phone,
    this.address,
    this.header,
    this.footer,
    this.deviceName,
    this.outletCode,
    this.orderContext,
    this.lines,
    this.amounts,
    this.paymentMethod,
    this.isSample,
  );

  final String reference;
  final DateTime createdAt;
  final BusinessMode mode;
  final String businessName;
  final String email;
  final String phone;
  final String address;
  final String header;
  final String footer;
  final String deviceName;
  final String outletCode;
  final String orderContext;
  final List<CartLine> lines;
  final CheckoutAmounts amounts;
  final DemoPaymentMethod paymentMethod;
  final bool isSample;
  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);

  String get malaysiaDateTime {
    final local = createdAt.add(const Duration(hours: 8));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }
}
