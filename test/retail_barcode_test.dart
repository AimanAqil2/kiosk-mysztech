import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/domain/models/retail_barcode.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

import 'support/kiosk_harness.dart';

void main() {
  test(
    'barcode strings retain zeros and case; reject controls and excess length',
    () {
      expect(RetailBarcode.normalize('  001aB\r\n'), '001aB');
      for (final value in ['', 'a b', 'a\nb', 'a\tb', 'é', 'x' * 65]) {
        expect(RetailBarcode.isValid(value), isFalse, reason: value);
      }
      expect(RetailBarcode.isValid('0' * 64), isTrue);
      expect(RetailBarcode.isValid('001aB-./_'), isTrue);
    },
  );

  test(
    'new retail demo has eight unique illustrative codes; other modes do not',
    () async {
      const repository = LocalUniversalCatalogRepository();
      final products = await repository.getProducts(BusinessMode.retail);
      expect(products.length, 8);
      expect(products.map((item) => item.barcode).toSet().length, 8);
      expect(
        products.every((item) => RetailBarcode.isValid(item.barcode!)),
        isTrue,
      );
      expect(
        (await repository.getProducts(
          BusinessMode.food,
        )).every((item) => item.barcode == null),
        isTrue,
      );
    },
  );

  test(
    'scan ignores filters, opens options once and never adds automatically',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings, servicesEnabled: false);
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      final saved = settings.value;
      vm.chooseCategory('Lifestyle');
      vm.updateSearch('nothing matches');
      expect(vm.visibleProducts, isEmpty);
      expect(
        vm.openRetailBarcode(' MYSZ-TEE-001\r\n').status,
        BarcodeLookupStatus.matched,
      );
      expect(vm.selectedProduct!.id, 'tee');
      expect(vm.screen, UniversalScreen.productDetail);
      expect(vm.cart, isEmpty);
      expect(
        vm.openRetailBarcode('MYSZ-TEE-001').status,
        BarcodeLookupStatus.unavailable,
      );
      final product = vm.selectedProduct!;
      vm.addSelectedProduct(variant: product.variants.last, quantity: 2);
      expect(vm.cart.single.variant!.name, 'Olive / XL');
      expect(vm.cart.single.quantity, 2);
      expect(vm.totalMinor, 7800);
      expect(settings.value, saved);
      vm.openSummary();
      vm.startPayment();
      expect(
        vm.openRetailBarcode('MYSZ-CAP-001').status,
        BarcodeLookupStatus.unavailable,
      );
      vm.completePayment();
      expect(vm.screen, UniversalScreen.success);
    },
  );

  test(
    'invalid and unknown scans leave cart, route and settings unchanged',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.retail);
      final saved = settings.value;
      for (final code in ['', 'X' * 65, 'BAD CODE', 'A\tB']) {
        expect(vm.openRetailBarcode(code).status, BarcodeLookupStatus.invalid);
      }
      expect(
        vm.openRetailBarcode('mysz-tee-001').status,
        BarcodeLookupStatus.notFound,
      );
      expect(
        vm.openRetailBarcode('unknown').status,
        BarcodeLookupStatus.notFound,
      );
      expect(vm.cart, isEmpty);
      expect(vm.selectedProduct, isNull);
      expect(vm.screen, UniversalScreen.retailCatalog);
      expect(settings.value, saved);
    },
  );

  for (final mode in BusinessMode.values) {
    test(
      'scan is blocked on welcome and staff routes (${mode.name})',
      () async {
        final vm = testViewModel();
        addTearDown(vm.dispose);
        await configureTestMode(vm, mode);
        expect(
          vm.openRetailBarcode('MYSZ-TEE-001').status,
          BarcodeLookupStatus.unavailable,
        );
        await openTestConfiguration(vm);
        expect(
          vm.openRetailBarcode('MYSZ-TEE-001').status,
          BarcodeLookupStatus.unavailable,
        );
        expect(vm.cart, isEmpty);
      },
    );
  }

  test(
    'staff assignments save, clear and discard without losing leading zeros',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      await openTestConfiguration(vm);
      final tee = vm.catalogForMode(BusinessMode.retail).first;
      vm.updateCatalogItem(tee.copyWith(barcode: ' 0012345678905 '));
      await vm.activateKiosk();
      final saved = settings.value;
      final restarted = testViewModel(settingsStore: settings);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.recoveryRequired, isFalse);
      expect(
        restarted.catalogForMode(BusinessMode.retail).first.barcode,
        '0012345678905',
      );
      await restarted.startMode(BusinessMode.retail);
      expect(
        restarted.lookupRetailBarcode('0012345678905').status,
        BarcodeLookupStatus.matched,
      );
      expect(
        restarted.lookupRetailBarcode('12345678905').status,
        BarcodeLookupStatus.notFound,
      );
      await openTestConfiguration(restarted);
      final item = restarted.catalogForMode(BusinessMode.retail).first;
      restarted.updateCatalogItem(item.copyWith(barcode: 'UNSAVED'));
      restarted.exitAdminSetup();
      expect(settings.value, saved);
      expect(
        restarted.catalogForMode(BusinessMode.retail).first.barcode,
        '0012345678905',
      );
      await openTestConfiguration(restarted);
      restarted.updateCatalogItem(item.copyWith(barcode: ''));
      await restarted.activateKiosk();
      await restarted.startMode(BusinessMode.retail);
      expect(
        restarted.lookupRetailBarcode('0012345678905').status,
        BarcodeLookupStatus.notFound,
      );
      expect(
        jsonDecode(settings.value!)['catalogs']['retail'][0]['barcode'],
        '',
      );
    },
  );

  test(
    'duplicate assignments and customer catalog edits are rejected',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      final items = vm.catalogForMode(BusinessMode.retail);
      vm.updateCatalogItem(items[0].copyWith(barcode: 'CUSTOMER'));
      expect(
        vm.catalogForMode(BusinessMode.retail)[0].barcode,
        items[0].barcode,
      );
      await openTestConfiguration(vm);
      expect(
        vm.retailBarcodeError(items[0].barcode, excludingId: items[0].id),
        isNull,
      );
      expect(
        vm.retailBarcodeError(items[0].barcode, excludingId: items[1].id),
        isNotNull,
      );
      vm.updateCatalogItem(items[1].copyWith(barcode: items[0].barcode));
      expect(
        vm.catalogForMode(BusinessMode.retail)[1].barcode,
        items[1].barcode,
      );
      vm.addCatalogItem(
        name: 'Duplicate',
        category: 'Others',
        priceMinor: 100,
        barcode: items[0].barcode,
      );
      expect(vm.catalogForMode(BusinessMode.retail).length, items.length);
    },
  );

  for (final corrupt in [false, true]) {
    test(
      'old optional barcode fields load; corrupt duplicates fail safely ($corrupt)',
      () async {
        final settings = MemoryKioskSettingsStore();
        final seed = testViewModel(settingsStore: settings);
        addTearDown(seed.dispose);
        await configureTestMode(seed, BusinessMode.retail);
        final data = jsonDecode(settings.value!) as Map<String, dynamic>;
        final retail = data['catalogs']['retail'] as List<dynamic>;
        if (corrupt) {
          retail[1]['barcode'] = retail[0]['barcode'];
        } else {
          for (final item in retail) {
            (item as Map).remove('barcode');
          }
        }
        settings.value = jsonEncode(data);
        final saved = settings.value;
        final restarted = testViewModel(settingsStore: settings);
        addTearDown(restarted.dispose);
        await restarted.initialize();
        expect(restarted.recoveryRequired, corrupt);
        expect(settings.value, saved);
        if (!corrupt) {
          expect(
            restarted
                .catalogForMode(BusinessMode.retail)
                .every((item) => item.barcode == null),
            isTrue,
          );
        }
      },
    );
  }
}
