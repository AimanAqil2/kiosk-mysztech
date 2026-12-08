import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/domain/models/checkout_receipt.dart';
import 'package:kiosk/domain/models/salon_reference.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/ui/features/universal_kiosk/universal_kiosk_view_model.dart';

import 'support/kiosk_harness.dart';

UniversalProduct service(UniversalKioskViewModel vm, String id) =>
    vm.products.firstWhere((item) => item.id == id);

void addService(UniversalKioskViewModel vm, String id, {String? length}) {
  final item = service(vm, id);
  vm.selectProduct(item);
  vm.addSelectedProduct(
    variant: length == null
        ? null
        : item.variants.firstWhere((option) => option.name == length),
  );
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_KIOSK')) return;
  await tester.runAsync(() async {
    for (final asset in [
      kioskLogoAsset,
      'assets/images/welcome-services-reference.png',
      'assets/images/catalog-09.webp',
      'assets/images/catalog-10.webp',
      SalonReference.women,
      SalonReference.barber,
      SalonReference.treatments,
      SalonReference.lengths,
    ]) {
      await precacheImage(
        AssetImage(asset),
        tester.element(find.byType(Scaffold).first),
      );
    }
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('salonReviewRoot')),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.dart_tool/kiosk-review');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
    final mono = File('C:/Windows/Fonts/consola.ttf');
    if (await mono.exists()) {
      await (FontLoader('monospace')..addFont(
            Future.value(ByteData.sublistView(await mono.readAsBytes())),
          ))
          .load();
    }
    final font = File(
      '${File(Platform.resolvedExecutable).parent.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await font.exists()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(await font.readAsBytes())),
          ))
          .load();
    }
  });

  test(
    'salon combines categories, replaces only on add, fixes quantity and preserves edits',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.services);
      addService(vm, 'womens-style', length: 'Long');
      addService(vm, 'low-fade');
      addService(vm, 'womens-colour', length: 'Medium');
      expect(vm.cart.length, 3);
      expect(vm.totalMinor, 19500);
      expect(
        vm.cart.every((line) => line.quantity == 1 && !line.isBooking),
        isTrue,
      );
      expect(vm.screen, UniversalScreen.serviceCatalog);
      final old = vm.cart[1];
      vm.selectProduct(service(vm, 'skin-fade'));
      expect(vm.cart[1], same(old));
      vm.goBack();
      expect(vm.cart[1], same(old));
      addService(vm, 'skin-fade');
      expect(vm.cart.length, 3);
      expect(vm.cart[1].product.id, 'skin-fade');
      expect(vm.cart.first.variant!.name, 'Long');
      expect(vm.cart.last.variant!.name, 'Medium');
      vm.changeQuantity(vm.cart[1], 20);
      expect(vm.cart[1].quantity, 1);
      vm.openSummary();
      vm.editLine(vm.cart.first);
      vm.addSelectedProduct(
        variant: service(vm, 'womens-style').variants.first,
        remark: 'Trim only',
      );
      expect(vm.screen, UniversalScreen.orderSummary);
      expect(vm.cart.length, 3);
      expect(vm.cart.first.variant!.name, 'Short');
      expect(vm.cart.first.remark, 'Trim only');
      vm.removeLine(vm.cart[1]);
      expect(vm.cart.length, 2);
    },
  );

  test(
    'hair-length pricing requires a real option and rejects forged extras',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.services);
      final item = service(vm, 'womens-style');
      vm.selectProduct(item);
      vm.addSelectedProduct();
      expect(vm.cart, isEmpty);
      vm.addSelectedProduct(
        variant: const KioskOption(name: 'Long', surchargeMinor: 1),
      );
      expect(vm.cart, isEmpty);
      vm.addSelectedProduct(
        variant: item.variants.last,
        addOns: const [KioskOption(name: 'Fake')],
      );
      expect(vm.cart, isEmpty);
      vm.addSelectedProduct(
        quantity: 10,
        variant: item.variants.last,
        addOns: item.addOns,
      );
      expect(vm.cart.single.quantity, 1);
      expect(vm.totalMinor, 7000);
      vm.selectProduct(service(vm, 'low-fade'));
      vm.addSelectedProduct(
        variant: const KioskOption(name: 'Fake', surchargeMinor: 10000),
      );
      expect(vm.cart.length, 1);
    },
  );

  test(
    'multiple services share charges and an immutable unscheduled receipt',
    () async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.services);
      await openTestConfiguration(vm);
      vm.updateDisplaySettings(
        receiptEnabled: true,
        checkoutCharges: const KioskCheckoutCharges(
          taxBasisPoints: 500,
          serviceBasisPoints: 300,
        ),
      );
      await vm.saveStaffSettings();
      await vm.startNewOrder();
      await openTestCatalog(vm);
      addService(vm, 'womens-style', length: 'Long');
      addService(vm, 'low-fade');
      addService(vm, 'womens-colour', length: 'Medium');
      expect(vm.totalMinor, 21060);
      vm.startPayment();
      vm.completePayment();
      final receipt = vm.receiptSnapshot!;
      expect(receipt.reference, startsWith('ORD-'));
      expect(receipt.lines.length, 3);
      expect(receipt.amounts.totalMinor, 21060);
      expect(
        receipt.lines.every(
          (line) =>
              line.appointmentDate == null && line.appointmentTime == null,
        ),
        isTrue,
      );
      await vm.startNewOrder();
      expect(receipt.lines.length, 3);
      expect(vm.cart, isEmpty);
      expect(vm.receiptSnapshot, isNull);
    },
  );

  test(
    'staff hair-length edits survive save/restart and discard safely',
    () async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.services);
      await openTestConfiguration(vm);
      final item = vm
          .catalogForMode(BusinessMode.services)
          .firstWhere((item) => item.id == 'womens-style');
      vm.updateCatalogItem(
        item.copyWith(
          priceMinor: 4000,
          variants: const [
            KioskOption(name: 'Short'),
            KioskOption(name: 'Medium', surchargeMinor: 1500),
            KioskOption(name: 'Long', surchargeMinor: 3000),
          ],
        ),
      );
      await vm.saveStaffSettings();
      final saved = settings.value;
      vm.useSalonDemoCatalog();
      expect(vm.hasUnsavedSettings, isTrue);
      vm.exitAdminSetup();
      expect(settings.value, saved);
      final restarted = testViewModel(settingsStore: settings);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      await openTestCatalog(restarted);
      addService(restarted, 'womens-style', length: 'Long');
      expect(restarted.totalMinor, 7000);
      restarted.useSalonDemoCatalog();
      expect(settings.value, saved);
    },
  );

  for (final custom in [false, true]) {
    test(
      'old demo catalog upgrades only if untouched (custom=$custom), without writing settings',
      () async {
        final settings = MemoryKioskSettingsStore();
        final vm = testViewModel(settingsStore: settings);
        addTearDown(vm.dispose);
        await configureTestMode(vm, BusinessMode.services);
        final data = jsonDecode(settings.value!) as Map<String, dynamic>;
        data['categories']['services'] = [
          'Hair Services',
          'Wellness',
          'Consultations',
        ];
        data['catalogs']['services'] = [
          for (final item in LocalUniversalCatalogRepository.legacyServiceDemo)
            {
              'id': item.id,
              'name': item.name,
              'description': item.description,
              'category': item.category,
              'price': item.priceMinor,
              'duration': item.durationMinutes,
              'image': item.imageAsset,
              'variants': [
                for (final option in item.variants)
                  {'name': option.name, 'price': option.surchargeMinor},
              ],
              'addOns': [
                for (final option in item.addOns)
                  {'name': option.name, 'price': option.surchargeMinor},
              ],
            },
        ];
        if (custom) data['catalogs']['services'][0]['price'] = 5555;
        settings.value = jsonEncode(data);
        final saved = settings.value;
        final restarted = testViewModel(settingsStore: settings);
        addTearDown(restarted.dispose);
        await restarted.initialize();
        expect(restarted.recoveryRequired, isFalse);
        expect(
          restarted.categoriesForMode(BusinessMode.services),
          custom
              ? contains('Hair Services')
              : LocalUniversalCatalogRepository.salonServices
                    .map((item) => item.category)
                    .toSet()
                    .toList(),
        );
        if (custom) {
          expect(
            restarted.catalogForMode(BusinessMode.services).first.priceMinor,
            5555,
          );
        }
        expect(settings.value, saved);
      },
    );
  }

  for (final profile in [
    (size: const Size(390, 844), scale: 1.3),
    (size: const Size(768, 1366), scale: 1.0),
    (size: const Size(1280, 800), scale: 1.0),
  ]) {
    testWidgets('multi-service customer checkout fits $profile', (
      tester,
    ) async {
      tester.view.physicalSize = profile.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = profile.scale;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.services);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('salonReviewRoot'),
          child: KioskApp(viewModel: vm, showStartup: false),
        ),
      );
      await tester.pumpAndSettle();
      await capture(tester, 'salon-catalog-${profile.size.width.toInt()}');
      vm.selectProduct(service(vm, 'womens-style'));
      await tester.pumpAndSettle();
      expect(find.text('Hair length'), findsOneWidget);
      expect(find.byKey(const Key('bookingDatePicker')), findsNothing);
      expect(find.text('Choose a time (Malaysia)'), findsNothing);
      expect(
        tester
            .widget<PrimaryActionButton>(
              find.byKey(const Key('addServiceButton')),
            )
            .onPressed,
        isNull,
      );
      await tapVisible(tester, find.text('Long · RM 55.00'));
      await capture(tester, 'salon-length-${profile.size.width.toInt()}');
      await tapVisible(tester, find.byKey(const Key('addServiceButton')));
      expect(vm.cart.single.totalMinor, 5500);
      expect(vm.screen, UniversalScreen.serviceCatalog);
      addService(vm, 'low-fade');
      addService(vm, 'womens-colour', length: 'Medium');
      vm.openSummary();
      await tester.pumpAndSettle();
      expect(find.text('Service summary'), findsOneWidget);
      await capture(tester, 'salon-summary-${profile.size.width.toInt()}');
      await tapVisible(tester, find.text('Proceed to payment'));
      expect(find.text('Confirm order'), findsOneWidget);
      await tapVisible(
        tester,
        find.byKey(const Key('confirmPayAtCounterButton')),
      );
      expect(vm.receiptSnapshot!.lines.length, 3);
      await tapVisible(tester, find.text('View receipt'));
      expect(find.text('SERVICE ORDER'), findsOneWidget);
      expect(find.text('Category: Fade'), findsOneWidget);
      expect(find.textContaining('Appointment:'), findsNothing);
      expect(find.text('PAYMENT PENDING — NOT PAID'), findsOneWidget);
      await capture(tester, 'salon-receipt-${profile.size.width.toInt()}');
      await tapVisible(tester, find.text('Close receipt'));
      expect(tester.takeException(), isNull);
    });
  }
}
