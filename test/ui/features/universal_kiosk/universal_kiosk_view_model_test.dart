import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/features/universal_kiosk/universal_kiosk_view_model.dart';

import '../../../support/kiosk_harness.dart';

void main() {
  group('UniversalKioskViewModel', () {
    late UniversalKioskViewModel viewModel;

    setUp(() async {
      viewModel = testViewModel(
        repository: const LocalUniversalCatalogRepository(),
      );
      await viewModel.initialize();
      addTearDown(viewModel.dispose);
    });

    test(
      'opens the retail catalog and adds a selected item to the order',
      () async {
        await startTestMode(viewModel, BusinessMode.retail);

        expect(viewModel.screen, UniversalScreen.retailCatalog);
        expect(viewModel.products, isNotEmpty);

        viewModel.selectProduct(viewModel.products.first);
        expect(viewModel.screen, UniversalScreen.productDetail);

        viewModel.addSelectedProduct(quantity: 2, optionLabel: 'Standard');

        expect(viewModel.screen, UniversalScreen.retailCatalog);
        expect(viewModel.itemCount, 2);
        expect(viewModel.totalMinor, viewModel.products.first.priceMinor * 2);
      },
    );

    test('adds a service without a date or time', () async {
      await startTestMode(viewModel, BusinessMode.services);
      viewModel.selectProduct(viewModel.products.first);
      viewModel.confirmBooking();
      expect(viewModel.screen, UniversalScreen.serviceCatalog);
      expect(viewModel.cart.single.isBooking, isFalse);
      expect(viewModel.cart.single.appointmentTime, isNull);
    });

    test(
      'validates a numeric table number against the configured range',
      () async {
        await startTestMode(viewModel, BusinessMode.food);
        await viewModel.chooseOrderType(OrderType.dineIn);

        expect(await viewModel.saveTableNumber('T01'), isFalse);
        expect(viewModel.screen, UniversalScreen.foodTable);
        expect(await viewModel.saveTableNumber('21'), isFalse);
        expect(await viewModel.saveTableNumber('20'), isTrue);
        expect(viewModel.tableNumber, '20');
        expect(viewModel.screen, UniversalScreen.foodCatalog);
      },
    );

    test(
      'keeps variant and add-on charges in an independently editable line',
      () async {
        await startTestMode(viewModel, BusinessMode.food);
        await viewModel.chooseOrderType(OrderType.takeaway);
        final burger = viewModel.products.first;
        viewModel.selectProduct(burger);
        viewModel.addSelectedProduct(
          variant: burger.variants.last,
          addOns: [burger.addOns.first],
          remark: 'No onions',
        );

        final line = viewModel.cart.single;
        expect(line.totalMinor, 2190);
        expect(line.details, contains('No onions'));
        expect(viewModel.variantTotalMinor, 400);
        expect(viewModel.addOnTotalMinor, 200);
      },
    );

    test(
      'requires a hair-length option when the service has length pricing',
      () async {
        await startTestMode(viewModel, BusinessMode.services);
        viewModel.selectProduct(
          viewModel.products.firstWhere((item) => item.hasHairLengthPricing),
        );
        viewModel.confirmBooking();

        expect(viewModel.cart, isEmpty);
        expect(viewModel.screen, UniversalScreen.serviceBooking);
      },
    );

    test(
      'AT-03 edit cancellation preserves the line and save returns to review',
      () async {
        await startTestMode(viewModel, BusinessMode.food);
        await viewModel.chooseOrderType(OrderType.takeaway);
        final burger = viewModel.products.first;
        viewModel.selectProduct(burger);
        viewModel.addSelectedProduct(
          addOns: [burger.addOns.first],
          remark: 'No onions',
        );
        expect(viewModel.totalMinor, 1790);
        viewModel.openSummary();
        final original = viewModel.cart.single;
        viewModel.editLine(original);
        viewModel.goBack();
        expect(viewModel.screen, UniversalScreen.orderSummary);
        expect(viewModel.cart.single, same(original));
        expect(viewModel.cart.single.remark, 'No onions');
        viewModel.editLine(original);
        viewModel.addSelectedProduct(
          quantity: 2,
          addOns: [burger.addOns.first],
          remark: 'Less sauce',
        );
        expect(viewModel.screen, UniversalScreen.orderSummary);
        expect(viewModel.cart, hasLength(1));
        expect(viewModel.totalMinor, 3580);
        viewModel.startPayment();
        viewModel.completePayment();
        final reference = viewModel.reference;
        viewModel.completePayment();
        expect(viewModel.reference, reference);
        viewModel.changeQuantity(viewModel.cart.single, 5);
        expect(viewModel.totalMinor, 3580);
        viewModel.goBack();
        expect(viewModel.screen, UniversalScreen.welcome);
        expect(viewModel.cart, isEmpty);
        expect(viewModel.reference, isNull);
      },
    );

    test('keeps Admin Setup settings after activation', () async {
      viewModel.updateBusinessInformation(
        name: 'MYSZTECH Studio',
        email: 'studio@example.com',
        phone: '0123456789',
        address: 'Kuala Lumpur',
      );
      viewModel.setConfiguredMode(BusinessMode.retail);
      await viewModel.continueAdminMode();
      viewModel.continueAdminCatalog();
      viewModel.updateDisplaySettings(
        receiptEnabled: false,
        welcomeHeading: 'Welcome to the studio',
        receiptHeader: 'MYSZTECH Studio',
        receiptFooter: 'See you again.',
      );

      await viewModel.activateKiosk(
        pin: testStaffPin,
        confirmPin: testStaffPin,
      );

      expect(viewModel.isActivated, isTrue);
      expect(viewModel.profile.mode, BusinessMode.retail);
      expect(viewModel.profile.receiptEnabled, isFalse);
      expect(viewModel.welcomeHeading, 'Welcome to the studio');
      expect(viewModel.screen, UniversalScreen.welcome);
    });

    for (final mode in BusinessMode.values) {
      test(
        'activation opens ${mode.name} and restart opens home without losing settings',
        () async {
          final store = MemoryKioskSettingsStore();
          final vm = testViewModel(
            repository: const LocalUniversalCatalogRepository(),
            settingsStore: store,
          );
          addTearDown(vm.dispose);
          await vm.beginAdminSetup();
          vm.setConfiguredMode(mode);
          await vm.continueAdminMode();
          vm.addCategory('New category');
          vm.addCatalogItem(
            name: 'Custom item',
            category: 'New category',
            priceMinor: 1200,
            durationMinutes: 30,
          );
          vm.updateDisplaySettings(receiptEnabled: false);
          await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);

          final expectedScreen = switch (mode) {
            BusinessMode.food => UniversalScreen.foodCatalog,
            BusinessMode.retail => UniversalScreen.retailCatalog,
            BusinessMode.services => UniversalScreen.serviceCatalog,
          };
          expect(vm.screen, UniversalScreen.welcome);
          expect(vm.activeMode, mode);
          expect(store.value, isNotNull);
          final savedSettings = store.value;
          await openTestCatalog(vm);

          if (mode == BusinessMode.services) {
            vm.selectProduct(vm.products.first);
            vm.chooseBookingTime('14:30');
            vm.confirmBooking();
          } else {
            vm.selectProduct(vm.products.first);
            vm.addSelectedProduct(quantity: 2);
          }
          expect(vm.cart, isNotEmpty);
          await vm.startNewOrder();
          expect(vm.screen, UniversalScreen.welcome);
          expect(vm.activeMode, mode);
          expect(vm.cart, isEmpty);
          expect(vm.selectedProduct, isNull);

          final restarted = testViewModel(
            repository: const LocalUniversalCatalogRepository(),
            settingsStore: store,
          );
          addTearDown(restarted.dispose);
          await restarted.initialize();
          expect(restarted.screen, UniversalScreen.welcome);
          expect(restarted.activeMode, mode);
          expect(restarted.products, isEmpty);
          expect(restarted.configuredMode, mode);
          expect(restarted.isActivated, isTrue);
          expect(
            restarted
                .catalogForMode(mode)
                .any((item) => item.name == 'Custom item'),
            isTrue,
          );
          expect(restarted.categories, contains('New category'));
          expect(
            restarted.appointmentTimes,
            UniversalKioskViewModel.demoAppointmentTimes,
          );
          expect(restarted.receiptEnabled, isFalse);
          expect(store.value, savedSettings);
          await restarted.startMode(mode);
          if (mode == BusinessMode.food) {
            await restarted.chooseOrderType(OrderType.takeaway);
          }
          expect(restarted.screen, expectedScreen);
          expect(
            restarted.products.any((item) => item.name == 'Custom item'),
            isTrue,
          );
          expect(store.value, savedSettings);
        },
      );
    }

    test(
      'new services preserve other categories and replace only their own category',
      () async {
        await startTestMode(viewModel, BusinessMode.services);
        expect(
          viewModel.appointmentTimes,
          UniversalKioskViewModel.demoAppointmentTimes,
        );
        viewModel.selectProduct(viewModel.products.first);
        viewModel.confirmBooking();
        expect(viewModel.cart.single.appointmentTime, isNull);
        viewModel.selectProduct(viewModel.products.last);
        expect(viewModel.cart.length, 1);
        viewModel.confirmBooking();
        expect(viewModel.cart.length, 2);
        expect(viewModel.cart.last.product, viewModel.products.last);
      },
    );

    test(
      'exiting setup discards edits and keeps the previously saved catalog',
      () async {
        await viewModel.beginAdminSetup();
        await viewModel.continueAdminMode();
        await viewModel.activateKiosk(
          pin: testStaffPin,
          confirmPin: testStaffPin,
        );
        final originalName = viewModel
            .catalogForMode(BusinessMode.food)
            .first
            .name;
        await openTestConfiguration(viewModel);
        await viewModel.continueAdminMode();
        final item = viewModel.catalogForMode(BusinessMode.food).first;
        viewModel.updateCatalogItem(item.copyWith(name: 'Unsaved rename'));
        viewModel.renameCategory('Burgers', 'Unsaved category');
        viewModel.exitAdminSetup();
        expect(viewModel.screen, UniversalScreen.welcome);
        expect(
          viewModel.catalogForMode(BusinessMode.food).first.name,
          originalName,
        );
        expect(viewModel.categories, contains('Burgers'));
        expect(
          viewModel.appointmentTimes,
          UniversalKioskViewModel.demoAppointmentTimes,
        );
      },
    );

    test(
      'category rename moves its items and populated category cannot be removed',
      () async {
        await viewModel.beginAdminSetup();
        await viewModel.continueAdminMode();
        expect(viewModel.removeCategory('Burgers'), isFalse);
        expect(
          viewModel.renameCategory('Burgers', 'Signature burgers'),
          isTrue,
        );
        expect(
          viewModel.catalogForMode(BusinessMode.food).first.category,
          'Signature burgers',
        );
        expect(viewModel.addCategory('Empty category'), isTrue);
        expect(viewModel.removeCategory('Empty category'), isTrue);
      },
    );
  });
}
