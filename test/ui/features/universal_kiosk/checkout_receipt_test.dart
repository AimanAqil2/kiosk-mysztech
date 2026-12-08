import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/checkout_receipt.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import '../../../support/kiosk_harness.dart';

void main() {
  test(
    'saved rates round-trip, old configurations default to zero without writes',
    () async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await openTestConfiguration(vm);
      vm.updateDisplaySettings(
        receiptEnabled: true,
        checkoutCharges: const KioskCheckoutCharges(
          taxBasisPoints: 625,
          serviceBasisPoints: 300,
        ),
      );
      expect(await vm.saveStaffSettings(), isTrue);
      final restored = testViewModel(settingsStore: store);
      addTearDown(restored.dispose);
      await restored.initialize();
      expect(restored.checkoutCharges.taxBasisPoints, 625);
      final old = jsonDecode(store.value!) as Map<String, dynamic>;
      old.remove('checkoutCharges');
      store.value = jsonEncode(old);
      final saved = store.value;
      final legacy = testViewModel(settingsStore: store);
      addTearDown(legacy.dispose);
      await legacy.initialize();
      expect(legacy.checkoutCharges.taxBasisPoints, 0);
      expect(legacy.canOrder, isTrue);
      expect(store.value, saved);
    },
  );

  test(
    'locked edits are blocked, drafts discard, corrupt saved rates fail closed',
    () async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      vm.updateDisplaySettings(
        receiptEnabled: true,
        checkoutCharges: const KioskCheckoutCharges(taxBasisPoints: 500),
      );
      expect(vm.checkoutCharges.taxBasisPoints, 0);
      await openTestConfiguration(vm);
      vm.updateDisplaySettings(
        receiptEnabled: true,
        checkoutCharges: const KioskCheckoutCharges(taxBasisPoints: 500),
      );
      expect(vm.hasUnsavedSettings, isTrue);
      await vm.startNewOrder();
      expect(vm.checkoutCharges.taxBasisPoints, 0);
      final data = jsonDecode(store.value!) as Map<String, dynamic>;
      data['checkoutCharges'] = {'taxBasisPoints': -1, 'serviceBasisPoints': 0};
      store.value = jsonEncode(data);
      final broken = testViewModel(settingsStore: store);
      addTearDown(broken.dispose);
      await broken.initialize();
      expect(broken.canOrder, isFalse);
      expect(broken.screen, UniversalScreen.recovery);
    },
  );

  test(
    'cart totals recalculate, confirmation freezes receipt, reset clears it',
    () async {
      var now = DateTime.utc(2026, 11, 30, 2, 30);
      final vm = testViewModel(clock: () => now);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await openTestConfiguration(vm);
      vm.updateDisplaySettings(
        receiptEnabled: true,
        checkoutCharges: const KioskCheckoutCharges(
          taxBasisPoints: 500,
          serviceBasisPoints: 300,
        ),
      );
      expect(await vm.saveStaffSettings(), isTrue);
      await vm.startNewOrder();
      await openTestCatalog(vm);
      vm.selectProduct(vm.products.first);
      vm.addSelectedProduct(quantity: 2);
      final subtotal = vm.cart.single.totalMinor;
      expect(
        vm.totalMinor,
        subtotal +
            (subtotal * 500 + 5000) ~/ 10000 +
            (subtotal * 300 + 5000) ~/ 10000,
      );
      vm.openSummary();
      vm.startPayment();
      vm.completePayment();
      final receipt = vm.receiptSnapshot!;
      expect(receipt.amounts.totalMinor, vm.totalMinor);
      expect(receipt.malaysiaDateTime, '30/11/2026 10:30:00');
      now = now.add(const Duration(hours: 2));
      vm.completePayment();
      expect(identical(vm.receiptSnapshot, receipt), isTrue);
      expect(vm.reference, receipt.reference);
      await vm.startNewOrder();
      expect(vm.receiptSnapshot, isNull);
      expect(vm.totalMinor, 0);
    },
  );
}
