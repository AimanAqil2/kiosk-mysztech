import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/domain/models/checkout_receipt.dart';
import 'package:kiosk/domain/models/retail_demo_items.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/domain/services/retail_sample_label_export.dart';
import 'package:zxing_lib/common.dart';
import 'package:zxing_lib/oned.dart';

import 'support/kiosk_harness.dart';

void main() {
  for (final (item, filename) in [
    (retailDemoItems[0], 'demo-labels/hoodie.svg'),
    (retailDemoItems[1], 'demo-labels/jeans.svg'),
  ]) {
    test(
      'exported ${item.name} barcode independently decodes to its exact SKU',
      () {
        final svg = RetailSampleLabelExport.svg(item);
        expect(File(filename).readAsStringSync(), svg);
        expect(svg, contains('translate(70 20)'));
        expect(svg, contains('fill="white"'));
        expect(RegExp('<svg').allMatches(svg).length, 1);
        final bars = RegExp(
          r'M ([\d.]+) ([\d.]+) h ([\d.]+)',
        ).allMatches(svg).toList();
        expect(bars.length, greaterThan(10));
        // Decode a row rasterized from the ACTUAL exported SVG path using an
        // independent ZXing decoder, not the package that generated the label.
        for (final scale in [1.0, 2.0, 3.0]) {
          final row = BitArray((540 * scale).round());
          for (final bar in bars) {
            final left = (70 + double.parse(bar[1]!)) * scale;
            final right = left + double.parse(bar[3]!) * scale;
            for (var pixel = left.floor(); pixel < right.ceil(); pixel++) {
              if (pixel + .5 >= left && pixel + .5 < right) row.set(pixel);
            }
          }
          final decoded = Code128Reader().decodeRow(0, row, null);
          expect(decoded.text, item.barcode);
        }
      },
    );
  }

  test('printable sheet and photos stay consistent with sample catalog', () {
    expect(
      File('demo-labels/index.html').readAsStringSync(),
      RetailSampleLabelExport.html,
    );
    for (final item in retailDemoItems) {
      expect(RetailSampleLabelExport.html, contains(item.name));
      expect(RetailSampleLabelExport.html, contains(item.barcode!));
      expect(File(item.imageAsset!).existsSync(), isTrue);
      expect(item.variants, isEmpty); // Each barcode identifies one exact SKU.
    }
    expect(RetailSampleLabelExport.html, contains('100% scale'));
  });

  test(
    'optional paper bag is charged once, frozen in receipt, and guarded',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await openTestConfiguration(vm);
      vm.updateDisplaySettings(
        receiptEnabled: true,
        checkoutCharges: const KioskCheckoutCharges(
          taxBasisPoints: 600,
          serviceBasisPoints: 300,
        ),
      );
      await vm.saveStaffSettings();
      await vm.startNewOrder();
      await vm.startMode(BusinessMode.retail);
      vm.setRetailPaperBag(true);
      expect(vm.cart, isEmpty);
      vm.startRetailDemo();
      vm.scanRetailItem('10001001');
      vm.scanRetailItem('10002001');
      vm.setRetailPaperBag(true);
      vm.setRetailPaperBag(true);
      expect(vm.cart.length, 3);
      expect(vm.retailMerchandise.length, 2);
      expect(vm.amounts.subtotalMinor, 17850);
      expect(vm.amounts.taxMinor, 1071);
      expect(vm.amounts.serviceMinor, 536);
      expect(vm.totalMinor, 19457);
      vm.openSummary();
      vm.setRetailPaperBag(false);
      expect(vm.amounts.subtotalMinor, 17800);
      vm.setRetailPaperBag(true);
      vm.startPayment();
      vm.setRetailPaperBag(false);
      expect(vm.retailPaperBagSelected, isTrue);
      vm.completePayment();
      final receipt = vm.receiptSnapshot!;
      expect(
        receipt.lines
            .where((line) => line.product.id == retailPaperBag.id)
            .single
            .totalMinor,
        50,
      );
      expect(receipt.amounts.totalMinor, 19457);
      vm.setRetailPaperBag(false);
      expect(vm.retailPaperBagSelected, isTrue);
      await vm.startNewOrder();
      expect(vm.retailPaperBagSelected, isFalse);
      expect(receipt.amounts.totalMinor, 19457);
    },
  );

  test(
    'removing final merchandise removes its bag; Food cannot add packaging',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      vm.scanRetailItem('MYSZ-POUCH-001');
      vm.setRetailPaperBag(true);
      expect(vm.retailPaperBagSelected, isTrue);
      vm.changeQuantity(vm.retailMerchandise.single, 0);
      expect(vm.cart, isEmpty);
      vm.scanRetailItem('MYSZ-POUCH-001');
      vm.setRetailPaperBag(true);
      vm.removeLine(vm.retailMerchandise.single);
      expect(vm.cart, isEmpty);
      vm.openSummary();
      expect(vm.screen, UniversalScreen.retailCatalog);
      await startTestMode(vm, BusinessMode.food);
      vm.setRetailPaperBag(true);
      expect(vm.cart, isEmpty);
    },
  );
}
