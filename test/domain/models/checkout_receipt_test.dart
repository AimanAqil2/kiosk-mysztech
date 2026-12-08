import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/domain/models/checkout_receipt.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

const product = UniversalProduct(
  id: 'item',
  name: 'Demo item',
  description: '',
  category: 'Demo',
  priceMinor: 1000,
  mode: BusinessMode.retail,
);

void main() {
  test(
    'rate input accepts decimal percentages without floating-point money',
    () {
      expect(KioskCheckoutCharges.parseRate('0'), 0);
      expect(KioskCheckoutCharges.parseRate(' 6.25 '), 625);
      expect(KioskCheckoutCharges.parseRate('5.1'), 510);
      expect(KioskCheckoutCharges.parseRate('100.00'), 10000);
      for (final invalid in ['', '-1', '100.01', '1.234', '5%', 'NaN', '1,5']) {
        expect(KioskCheckoutCharges.parseRate(invalid), isNull);
      }
      expect(KioskCheckoutCharges.rateLabel(0), '0');
      expect(KioskCheckoutCharges.rateLabel(500), '5');
      expect(KioskCheckoutCharges.rateLabel(625), '6.25');
    },
  );

  test('charges serialize strictly and reject out-of-range values', () {
    const charges = KioskCheckoutCharges(
      taxBasisPoints: 625,
      serviceBasisPoints: 300,
    );
    expect(
      KioskCheckoutCharges.fromJson(charges.toJson()).toJson(),
      charges.toJson(),
    );
    for (final value in [-1, 10001]) {
      expect(
        () => KioskCheckoutCharges.fromJson({
          'taxBasisPoints': value,
          'serviceBasisPoints': 0,
        }),
        throwsFormatException,
      );
    }
    expect(
      () => KioskCheckoutCharges.fromJson({
        'taxBasisPoints': 5.5,
        'serviceBasisPoints': 0,
      }),
      throwsA(isA<TypeError>()),
    );
  });

  test(
    'charges include per-unit variants and add-ons, without compounding',
    () {
      final amounts = CheckoutAmounts.fromLines(
        const [
          CartLine(
            product: product,
            quantity: 2,
            variant: KioskOption(name: 'Large', surchargeMinor: 100),
            addOns: [KioskOption(name: 'Wrap', surchargeMinor: 50)],
          ),
        ],
        const KioskCheckoutCharges(
          taxBasisPoints: 500,
          serviceBasisPoints: 300,
        ),
      );
      expect(amounts.baseMinor, 2000);
      expect(amounts.variantsMinor, 200);
      expect(amounts.addOnsMinor, 100);
      expect(amounts.subtotalMinor, 2300);
      expect(amounts.taxMinor, 115);
      expect(amounts.serviceMinor, 69);
      expect(amounts.totalMinor, 2484);
    },
  );

  test('each charge rounds half-up once to a sen and zero remains zero', () {
    final amount = CheckoutAmounts.fromLines(
      [CartLine(product: product.copyWith(priceMinor: 1), quantity: 1)],
      const KioskCheckoutCharges(
        taxBasisPoints: 5000,
        serviceBasisPoints: 5000,
      ),
    );
    expect(amount.taxMinor, 1);
    expect(amount.serviceMinor, 1);
    expect(amount.totalMinor, 3);
    expect(
      CheckoutAmounts.fromLines(
        [],
        const KioskCheckoutCharges(taxBasisPoints: 500),
      ).totalMinor,
      0,
    );
    expect(
      CheckoutAmounts.fromLines(const [
        CartLine(product: product, quantity: 2),
      ], const KioskCheckoutCharges()).totalMinor,
      2000,
    );
  });

  test('receipt freezes lines, extras, totals and Malaysia-time date', () {
    final extras = [const KioskOption(name: 'Wrap', surchargeMinor: 100)];
    final lines = [CartLine(product: product, quantity: 2, addOns: extras)];
    final receipt = DemoReceiptSnapshot(
      reference: 'ORD-DEMO',
      createdAt: DateTime.utc(2026, 11, 30, 23, 59, 1),
      mode: BusinessMode.retail,
      businessName: 'MYSZTECH',
      email: 'demo@example.com',
      phone: '',
      address: '',
      header: '',
      footer: 'Thank you',
      deviceName: 'Kiosk 1',
      outletCode: '',
      lines: lines,
      charges: const KioskCheckoutCharges(taxBasisPoints: 500),
    );
    extras.clear();
    lines.clear();
    expect(receipt.amounts.totalMinor, 2310);
    expect(receipt.itemCount, 2);
    expect(receipt.lines.single.addOns.single.name, 'Wrap');
    expect(receipt.malaysiaDateTime, '01/12/2026 07:59:01');
    expect(() => receipt.lines.clear(), throwsUnsupportedError);
    expect(() => receipt.lines.single.addOns.clear(), throwsUnsupportedError);
  });
}
