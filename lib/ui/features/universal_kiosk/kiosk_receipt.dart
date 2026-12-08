import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../../../domain/models/checkout_receipt.dart';
import '../../../domain/models/universal_kiosk_models.dart';
import '../../core/money.dart';
import '../../core/universal_brand.dart';

class KioskReceiptDialog extends StatelessWidget {
  const KioskReceiptDialog({
    super.key,
    required this.receipt,
    this.paperWidth = 80,
  });
  final DemoReceiptSnapshot receipt;
  final int paperWidth;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 460,
        maxHeight: MediaQuery.sizeOf(context).height * .9,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            fit: FlexFit.loose,
            child: SingleChildScrollView(
              key: const Key('receiptScroll'),
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: paperWidth == 58 ? 300 : 420,
                  ),
                  child: KioskReceiptPaper(receipt: receipt),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: PrimaryActionButton(
              key: const Key('closeReceiptButton'),
              label: 'Close receipt',
              onPressed: () => Navigator.pop(context),
              expanded: true,
            ),
          ),
        ],
      ),
    ),
  );
}

class KioskReceiptPaper extends StatelessWidget {
  const KioskReceiptPaper({super.key, required this.receipt});
  final DemoReceiptSnapshot receipt;

  @override
  Widget build(BuildContext context) {
    final r = receipt;
    final a = r.amounts;
    return DecoratedBox(
      key: const Key('receiptPaper'),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE1DDD6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            height: 1.45,
            color: Color(0xFF222222),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Image.asset(
                  kioskLogoAsset,
                  key: const Key('receiptLogo'),
                  width: 64,
                  height: 64,
                  semanticLabel: 'MYSZTECH Kiosk',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                r.businessName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (r.header.isNotEmpty)
                Text(r.header, textAlign: TextAlign.center),
              if (r.address.isNotEmpty)
                Text(r.address, textAlign: TextAlign.center),
              if (r.phone.isNotEmpty)
                Text('Tel: ${r.phone}', textAlign: TextAlign.center),
              Text(r.email, textAlign: TextAlign.center),
              const ReceiptRule(),
              Text(
                r.mode == BusinessMode.services
                    ? 'SERVICE ORDER'
                    : 'ORDER SLIP',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              Text(
                r.reference,
                key: const Key('receiptReference'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                r.malaysiaDateTime,
                key: const Key('receiptDateTime'),
                textAlign: TextAlign.center,
              ),
              const Text(
                'Malaysia time · UTC+08:00',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11),
              ),
              if (r.orderContext.isNotEmpty)
                Text(r.orderContext, textAlign: TextAlign.center),
              Text('Device: ${r.deviceName}'),
              if (r.outletCode.isNotEmpty) Text('Outlet: ${r.outletCode}'),
              const ReceiptRule(),
              const ReceiptMoneyRow(
                label: 'QTY / ITEM',
                value: 'AMOUNT',
                bold: true,
              ),
              const SizedBox(height: 8),
              for (final line in r.lines) ...[
                ReceiptMoneyRow(
                  label: '${line.quantity} × ${line.product.name}',
                  value: formatMoney(line.totalMinor),
                  bold: true,
                ),
                Text(
                  '${line.quantity} × ${formatMoney(line.product.priceMinor)} base',
                ),
                if (line.isService) Text('Category: ${line.product.category}'),
                if (line.product.mode == BusinessMode.retail &&
                    line.product.barcode?.isNotEmpty == true)
                  Text('SKU: ${line.product.barcode}'),
                if (line.product.mode == BusinessMode.retail &&
                    line.product.variants.isEmpty &&
                    line.product.description.isNotEmpty)
                  Text(line.product.description),
                if (line.variant != null)
                  Text(
                    'Option: ${line.variant!.name} (+${formatMoney(line.variant!.surchargeMinor)} each)',
                  ),
                for (final extra in line.addOns)
                  Text(
                    '+ ${extra.name} (${formatMoney(extra.surchargeMinor)} each)',
                  ),
                if (line.isBooking)
                  Text(
                    'Appointment: ${line.appointmentDate} ${line.appointmentTime} MYT · ${line.product.durationMinutes} min',
                  ),
                if (line.remark.trim().isNotEmpty) Text('Note: ${line.remark}'),
                const SizedBox(height: 12),
              ],
              const ReceiptRule(),
              ReceiptMoneyRow(
                label: 'Base subtotal',
                value: formatMoney(a.baseMinor),
              ),
              if (a.variantsMinor > 0)
                ReceiptMoneyRow(
                  label: 'Variant charges',
                  value: formatMoney(a.variantsMinor),
                ),
              if (a.addOnsMinor > 0)
                ReceiptMoneyRow(
                  label: 'Add-ons',
                  value: formatMoney(a.addOnsMinor),
                ),
              ReceiptMoneyRow(
                label: 'Item subtotal',
                value: formatMoney(a.subtotalMinor),
              ),
              ReceiptMoneyRow(
                label:
                    'Demo tax (${KioskCheckoutCharges.rateLabel(a.charges.taxBasisPoints)}%)',
                value: formatMoney(a.taxMinor),
              ),
              ReceiptMoneyRow(
                label:
                    'Service charge (${KioskCheckoutCharges.rateLabel(a.charges.serviceBasisPoints)}%)',
                value: formatMoney(a.serviceMinor),
              ),
              const ReceiptRule(),
              ReceiptMoneyRow(
                label: 'TOTAL DUE',
                value: formatMoney(a.totalMinor),
                bold: true,
                large: true,
              ),
              Text(
                '${r.itemCount} item${r.itemCount == 1 ? '' : 's'} · Currency: MYR',
                textAlign: TextAlign.center,
              ),
              const ReceiptRule(),
              Text(
                r.paymentMethod.label.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                r.paymentMethod.isElectronicallyPaid
                    ? 'PAYMENT APPROVED — DEMO'
                    : 'PAYMENT PENDING — NOT PAID',
                key: const Key('receiptPaymentStatus'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                r.paymentMethod.isElectronicallyPaid
                    ? 'Simulated transaction only. No funds were transferred.'
                    : 'Present this reference to the cashier.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(r.footer, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              const Text(
                'LOCAL DEMO · NOT A TAX INVOICE\nCharges are illustrative, not an official tax calculation.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReceiptMoneyRow extends StatelessWidget {
  const ReceiptMoneyRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
    this.large = false,
  });
  final String label;
  final String value;
  final bool bold;
  final bool large;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Text(
            label,
            style: TextStyle(
              fontSize: large ? 16 : null,
              fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: large ? 16 : null,
              fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
            ),
          ),
        ),
      ],
    ),
  );
}

class ReceiptRule extends StatelessWidget {
  const ReceiptRule({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _ReceiptRulePainter()),
    ),
  );
}

class _ReceiptRulePainter extends CustomPainter {
  const _ReceiptRulePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF777777)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + 4).clamp(0, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ReceiptRulePainter oldDelegate) => false;
}

DemoReceiptSnapshot sampleReceipt({
  String businessName = 'MYSZTECH Demo Store',
  String header = '',
  String footer = 'Thank you for visiting.',
  KioskCheckoutCharges charges = const KioskCheckoutCharges(),
}) => DemoReceiptSnapshot(
  reference: 'DEMO-SAMPLE',
  createdAt: DateTime.utc(2026, 11, 30, 2, 30),
  mode: BusinessMode.retail,
  businessName: businessName,
  email: 'kiosk@example.com',
  phone: '',
  address: 'Kuala Lumpur',
  header: header,
  footer: footer,
  deviceName: 'MYSZTECH Kiosk',
  outletCode: '',
  lines: const [
    CartLine(
      product: UniversalProduct(
        id: 'sample',
        name: 'Sample item',
        description: '',
        category: 'Demo',
        priceMinor: 1590,
        mode: BusinessMode.retail,
      ),
      quantity: 1,
    ),
  ],
  charges: charges,
  orderContext: 'Retail',
  isSample: true,
);

@Preview(name: 'Thermal receipt', group: 'Receipt', size: Size(436, 1200))
@Preview(
  name: 'Large text receipt',
  group: 'Receipt',
  size: Size(320, 1400),
  textScaleFactor: 1.5,
)
Widget kioskReceiptPreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: Scaffold(
    body: SingleChildScrollView(
      child: KioskReceiptPaper(
        receipt: sampleReceipt(
          charges: const KioskCheckoutCharges(
            taxBasisPoints: 500,
            serviceBasisPoints: 300,
          ),
        ),
      ),
    ),
  ),
);
