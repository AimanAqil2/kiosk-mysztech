import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/features/universal_kiosk/food_demo_images.dart';

import 'support/kiosk_harness.dart';

class _OriginalDemoRepository extends LocalUniversalCatalogRepository {
  const _OriginalDemoRepository();

  @override
  Future<List<UniversalProduct>> getProducts(BusinessMode mode) async {
    final products = await super.getProducts(mode);
    return mode == BusinessMode.food ? products.take(10).toList() : products;
  }
}

void main() {
  test('every demo food item has a bundled image', () async {
    final products = await const LocalUniversalCatalogRepository().getProducts(
      BusinessMode.food,
    );
    for (final product in products) {
      final asset = foodDemoImage(product);
      expect(asset, isNotNull, reason: product.name);
      expect(File(asset!).existsSync(), isTrue, reason: product.name);
    }
    final renamed = products
        .firstWhere((item) => item.id == 'fries')
        .copyWith(name: 'Custom side');
    expect(foodDemoImage(renamed), isNull);
    expect(
      foodDemoImage(renamed.copyWith(imageAsset: 'staff-image.png')),
      'staff-image.png',
    );
  });
  for (final customized in [false, true]) {
    test('saved ${customized ? 'custom' : 'original'} food demo', () async {
      final settings = MemoryKioskSettingsStore();
      final previous = testViewModel(
        settingsStore: settings,
        repository: const _OriginalDemoRepository(),
      );
      addTearDown(previous.dispose);
      await openTestConfiguration(previous);
      previous.setConfiguredMode(BusinessMode.food);
      await previous.continueAdminMode();
      if (customized) expect(previous.addCategory('My specials'), isTrue);
      await previous.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
      final before = settings.value;

      final current = testViewModel(settingsStore: settings);
      addTearDown(current.dispose);
      await current.initialize();
      await openTestCatalog(current);

      expect(current.categories.contains('Pizza'), !customized);
      expect(current.categories.contains('My specials'), customized);
      expect(settings.value, before);
      if (!customized) {
        current.chooseCategory('Pizza');
        expect(current.visibleProducts.single.name, 'Cheese Pizza');
      }
    });
  }
}
