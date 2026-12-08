import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

import 'support/kiosk_harness.dart';

void main() {
  setUpAll(() async {
    if (!const bool.fromEnvironment('CAPTURE_ORDER_TYPE')) return;
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await inter.load();
    final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
    final iconFont = File(
      '${artifacts.path}/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await iconFont.exists()) {
      final loader = FontLoader('MaterialIcons');
      loader.addFont(
        Future.value(ByteData.sublistView(await iconFont.readAsBytes())),
      );
      await loader.load();
    }
  });
  testWidgets(
    'food order types appear side by side with icons above their details',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1280));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      await vm.startMode(BusinessMode.food);

      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('orderTypeCapture'),
          child: KioskApp(viewModel: vm, showStartup: false),
        ),
      );
      await tester.pumpAndSettle();

      if (const bool.fromEnvironment('CAPTURE_ORDER_TYPE')) {
        await tester.runAsync(() async {
          final context = tester.element(
            find.byKey(const Key('orderTypeCapture')),
          );
          await Future.wait([
            precacheImage(
              const AssetImage('assets/images/welcome-food-reference.png'),
              context,
            ),
            precacheImage(
              const AssetImage('assets/images/kiosk-logo.jpeg'),
              context,
            ),
          ]);
        });
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('orderTypeCapture')),
          );
          final capture = await boundary.toImage();
          final bytes = await capture.toByteData(
            format: ui.ImageByteFormat.png,
          );
          await File(
            '.dart_tool/order-type-review.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          capture.dispose();
        });
      }

      final dineCard = find.byKey(const Key('orderTypeCard-dineIn'));
      final takeawayCard = find.byKey(const Key('orderTypeCard-takeaway'));
      final dineImage = find.byKey(const Key('orderTypeIllustration-dineIn'));
      final takeawayImage = find.byKey(
        const Key('orderTypeIllustration-takeaway'),
      );
      expect(dineCard, findsOneWidget);
      expect(takeawayCard, findsOneWidget);
      expect(dineImage, findsOneWidget);
      expect(takeawayImage, findsOneWidget);
      for (final card in [dineCard, takeawayCard]) {
        final surface = find.descendant(
          of: card,
          matching: find.byType(Material),
        );
        expect(
          tester.widget<Material>(surface.first).color,
          const Color(0xFFF4EAE0),
        );
      }
      for (final title in ['Dine-in', 'Takeaway']) {
        final details = find.byKey(ValueKey('orderTypeDetails-$title'));
        expect(details, findsOneWidget);
        expect(tester.widget<Container>(details).color, Colors.white);
        expect(
          find.descendant(of: details, matching: find.text(title)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: dineImage,
          matching: find.byIcon(Icons.restaurant_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: takeawayImage,
          matching: find.byIcon(Icons.shopping_bag_outlined),
        ),
        findsOneWidget,
      );

      final dineCardRect = tester.getRect(dineCard);
      final takeawayCardRect = tester.getRect(takeawayCard);
      final region = tester.getRect(find.byKey(const Key('kioskFlowRegion')));
      final panel = tester.getRect(find.byKey(const Key('orderTypePanel')));
      expect(
        find.descendant(
          of: find.byKey(const Key('orderTypePanel')),
          matching: find.byType(Image),
        ),
        findsNothing,
      );
      expect(panel.center.dy, closeTo(region.center.dy, 1));
      final dineImageRect = tester.getRect(dineImage);
      final takeawayImageRect = tester.getRect(takeawayImage);
      expect(panel.width, greaterThan(650));
      expect(dineCardRect.height, greaterThan(300));
      expect(dineCardRect.width, greaterThan(290));
      expect(takeawayCardRect.height, closeTo(dineCardRect.height, .01));
      expect(takeawayCardRect.top, closeTo(dineCardRect.top, .01));
      expect(takeawayCardRect.left, greaterThan(dineCardRect.right));
      expect(dineImageRect.height, greaterThan(60));
      expect(takeawayImageRect.height, greaterThan(60));
      expect(
        dineImageRect.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Dine-in')).top),
      );
      expect(
        takeawayImageRect.bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Takeaway')).top),
      );
      expect(tester.takeException(), isNull);

      await tester.tap(takeawayCard);
      await tester.pumpAndSettle();
      expect(vm.orderType, OrderType.takeaway);
      expect(vm.screen, UniversalScreen.foodCatalog);

      vm.editOrderType();
      await tester.pumpAndSettle();
      await tester.tap(dineCard);
      await tester.pumpAndSettle();
      expect(vm.orderType, OrderType.dineIn);
      expect(
        vm.screen,
        anyOf(UniversalScreen.foodTable, UniversalScreen.foodCatalog),
      );
    },
  );

  testWidgets('order type cards remain usable in a short narrow window', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await vm.startMode(BusinessMode.food);

    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final takeawayCard = find.byKey(const Key('orderTypeCard-takeaway'));
    await tester.ensureVisible(takeawayCard);
    await tester.pumpAndSettle();
    expect(takeawayCard, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(takeawayCard);
    await tester.pumpAndSettle();
    expect(vm.screen, UniversalScreen.foodCatalog);
  });
}
