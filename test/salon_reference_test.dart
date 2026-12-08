import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/domain/models/salon_reference.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/ui/features/universal_kiosk/salon_reference_widgets.dart';

import 'support/kiosk_harness.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'expanded salon has 8 categories, 26 editable services and matching style panels',
    () {
      final items = LocalUniversalCatalogRepository.salonServices;
      expect(items.length, 26);
      expect(items.map((item) => item.id).toSet().length, items.length);
      expect(items.map((item) => item.category).toSet(), {
        'Hairstyle',
        'Fade',
        'Colour',
        'Keratin',
        'Wash & Treatment',
        'Scalp Care',
        'Perm & Texture',
        'Styling',
      });
      for (final id in [
        'wolf-cut',
        'butterfly-cut',
        'bob-cut',
        'layered-cut',
        'pixie-cut',
        'mullet',
        'burst-fade',
        'taper-fade',
        'keratin-smoothing',
        'wash-blow',
      ]) {
        final item = items.firstWhere((item) => item.id == id);
        final reference = SalonReference.forProduct(item)!;
        expect(reference.asset, item.imageAsset);
        expect(reference.column, inInclusiveRange(0, 2));
        expect(reference.row, inInclusiveRange(0, 1));
        expect(item.priceMinor, greaterThan(0));
      }
      final wolf = items.firstWhere((item) => item.id == 'wolf-cut');
      expect(
        SalonReference.forProduct(wolf.copyWith(imageAsset: 'custom.png')),
        isNull,
      );
      expect(SalonReference.forLength('LONG')!.column, 2);
      expect(SalonReference.forLength('Extra long'), isNull);
    },
  );

  testWidgets(
    'all four reference boards are bundled, decodable and have the expected panel geometry',
    (tester) async {
      await tester.runAsync(() async {
        for (final asset in [
          SalonReference.women,
          SalonReference.barber,
          SalonReference.treatments,
          SalonReference.lengths,
        ]) {
          final bytes = await rootBundle.load(asset);
          final codec = await ui.instantiateImageCodec(
            bytes.buffer.asUint8List(),
          );
          final frame = await codec.getNextFrame();
          expect(frame.image.width, 1536, reason: asset);
          expect(frame.image.height, 1024, reason: asset);
          frame.image.dispose();
          codec.dispose();
        }
      });
    },
  );

  for (final custom in [false, true]) {
    test(
      'seven-service salon upgrades in memory only when untouched (custom=$custom)',
      () async {
        final settings = MemoryKioskSettingsStore();
        final vm = testViewModel(settingsStore: settings);
        addTearDown(vm.dispose);
        await configureTestMode(vm, BusinessMode.services);
        final data = jsonDecode(settings.value!) as Map<String, dynamic>;
        data['categories']['services'] = ['Hairstyle', 'Fade', 'Colour'];
        data['catalogs']['services'] = [
          for (final item in LocalUniversalCatalogRepository.salonDemoV1)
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
        if (custom) {
          data['catalogs']['services'][1]['variants'][2]['price'] = 3333;
        }
        settings.value = jsonEncode(data);
        final saved = settings.value;
        final restarted = testViewModel(settingsStore: settings);
        addTearDown(restarted.dispose);
        await restarted.initialize();
        expect(restarted.recoveryRequired, isFalse);
        expect(
          restarted.catalogForMode(BusinessMode.services).length,
          custom ? 7 : 26,
        );
        expect(settings.value, saved);
        if (custom) {
          expect(
            restarted
                .catalogForMode(BusinessMode.services)[1]
                .variants
                .last
                .surchargeMinor,
            3333,
          );
        }
      },
    );
  }

  for (final profile in [
    (size: const Size(320, 568), scale: 2.0),
    (size: const Size(390, 844), scale: 1.3),
    (size: const Size(768, 1366), scale: 1.0),
    (size: const Size(1280, 800), scale: 1.0),
  ]) {
    testWidgets(
      'hair length pictures select real prices without overflow $profile',
      (tester) async {
        tester.view.physicalSize = profile.size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = profile.scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        String? selected;
        await tester.pumpWidget(
          MaterialApp(
            theme: UniversalTheme.theme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SalonHairLengthOptions(
                    options: const [
                      KioskOption(name: 'Short'),
                      KioskOption(name: 'Medium', surchargeMinor: 1000),
                      KioskOption(name: 'Long', surchargeMinor: 2000),
                    ],
                    basePriceMinor: 3500,
                    selectedName: selected,
                    onSelected: (value) => setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SalonReferenceImage), findsNWidgets(3));
        await tapVisible(tester, find.text('Long · RM 55.00'));
        expect(selected, 'Long');
        await tapVisible(tester, find.text('Short · RM 35.00'));
        expect(selected, 'Short');
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'wolf cut reference enlarges and selected length reaches checkout and receipt',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(768, 1366));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await startTestMode(vm, BusinessMode.services);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      final wolf = vm.products.firstWhere((item) => item.id == 'wolf-cut');
      vm.selectProduct(wolf);
      await tester.pumpAndSettle();
      await tapVisible(
        tester,
        find.byKey(const Key('viewServiceReferenceButton')),
      );
      expect(find.text('Wolf Cut reference'), findsOneWidget);
      expect(
        find.textContaining('Illustrative AI-generated example'),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('Close'));
      await tapVisible(tester, find.text('Long · RM 65.00'));
      await tapVisible(tester, find.byKey(const Key('addServiceButton')));
      expect(vm.cart.single.variant!.name, 'Long');
      expect(vm.totalMinor, 6500);
      vm.selectProduct(
        vm.products.firstWhere((item) => item.id == 'keratin-smoothing'),
      );
      vm.addSelectedProduct(variant: vm.selectedProduct!.variants.first);
      expect(vm.cart.length, 2);
      vm.startPayment();
      vm.completePayment();
      expect(vm.receiptSnapshot!.lines.map((line) => line.product.name), [
        'Wolf Cut',
        'Keratin Smoothing',
      ]);
      expect(vm.receiptSnapshot!.amounts.totalMinor, 21500);
      expect(vm.cart.every((line) => !line.isBooking), isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
