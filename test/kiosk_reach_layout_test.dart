import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/ui/core/kiosk_reach_layout.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';

import 'support/kiosk_harness.dart';

void main() {
  for (final size in [
    const Size(768, 1366),
    const Size(1080, 1920),
    const Size(1280, 800),
  ]) {
    for (final mode in BusinessMode.values) {
      testWidgets(
        '${mode.name} keeps details at the top and centers checkout stages at $size',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final vm = testViewModel();
          addTearDown(vm.dispose);
          await configureTestMode(vm, mode);
          await openTestCatalog(vm);
          await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
          await tester.pumpAndSettle();
          final modeLabel = tester.getRect(
            find.byKey(const Key('kioskModeLabel')),
          );
          final cart = tester.getRect(find.byKey(const Key('kioskCartButton')));
          final actions = tester.getRect(
            find.byKey(const Key('kioskHeaderActions')),
          );
          expect(cart.left - modeLabel.right, closeTo(12, .1));
          expect(cart.right, closeTo(actions.right, .1));
          expect(cart.center.dy, closeTo(modeLabel.center.dy, .1));

          void expectPanelImmediatelyBelowProgress() {
            final progress = tester.getRect(
              find.byKey(const Key('kioskProgress')),
            );
            final panel = tester.getRect(
              find.byKey(const Key('kioskFlowContent')),
            );
            expect(panel.top - progress.bottom, closeTo(12, .1));
            expect(tester.takeException(), isNull);
          }

          void expectPanelCenteredInAvailableSpace() {
            final region = tester.getRect(
              find.byKey(const Key('kioskFlowRegion')),
            );
            final panel = tester.getRect(
              find.byKey(const Key('kioskFlowContent')),
            );
            final progress = tester.getRect(
              find.byKey(const Key('kioskProgress')),
            );
            expect(region.top - progress.bottom, closeTo(12, .1));
            expect(panel.center.dy, closeTo(region.center.dy, .1));
            expect(panel.center.dx, closeTo(region.center.dx, .1));
            expect(panel.top, greaterThanOrEqualTo(region.top));
            expect(panel.bottom, lessThanOrEqualTo(region.bottom + .1));
            expect(tester.takeException(), isNull);
          }

          vm.selectProduct(vm.products.first);
          await tester.pumpAndSettle();
          expectPanelImmediatelyBelowProgress();
          if (mode == BusinessMode.services) {
            vm.chooseBookingTime('10:00');
            vm.confirmBooking();
            vm.openSummary();
          } else {
            vm.addSelectedProduct();
            vm.openSummary();
          }
          await tester.pumpAndSettle();
          expect(vm.screen, UniversalScreen.orderSummary);
          expect(find.text('Categories'), findsNothing);
          expectPanelCenteredInAvailableSpace();
          vm.startPayment();
          await tester.pumpAndSettle();
          expect(find.text('Categories'), findsNothing);
          expectPanelCenteredInAvailableSpace();
          vm.completePayment();
          await tester.pumpAndSettle();
          expect(vm.screen, UniversalScreen.success);
          expectPanelCenteredInAvailableSpace();
        },
      );
    }
  }

  for (final sample in [
    (size: const Size(768, 1366), scale: 1.0, keyboard: 0.0, banner: true),
    (size: const Size(1080, 1920), scale: 1.0, keyboard: 0.0, banner: true),
    (size: const Size(600, 1000), scale: 1.2, keyboard: 0.0, banner: true),
    (size: const Size(320, 568), scale: 1.0, keyboard: 0.0, banner: false),
    (size: const Size(1280, 800), scale: 1.0, keyboard: 0.0, banner: false),
    (size: const Size(768, 1366), scale: 2.0, keyboard: 0.0, banner: false),
    (size: const Size(768, 1366), scale: 1.0, keyboard: 300.0, banner: false),
  ]) {
    testWidgets('lower workspace adapts to $sample', (tester) async {
      await tester.binding.setSurfaceSize(sample.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: UniversalTheme.theme,
          home: MediaQuery(
            data: MediaQueryData(
              size: sample.size,
              textScaler: TextScaler.linear(sample.scale),
              viewInsets: EdgeInsets.only(bottom: sample.keyboard),
            ),
            child: Scaffold(
              body: KioskReachStage(
                keyboardVisible: sample.keyboard > 0,
                title: 'A little time, just for you.',
                description: 'Take your time. Your selection is just below.',
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: PrimaryActionButton(
                      key: const Key('reachAction'),
                      label: 'Continue',
                      onPressed: () => taps++,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final banner = find.byKey(const Key('kioskAtmosphereHeader'));
      expect(banner, sample.banner ? findsOneWidget : findsNothing);
      final workspace = tester.getRect(
        find.byKey(const Key('kioskInteractionArea')),
      );
      final action = tester.getRect(find.byKey(const Key('reachAction')));
      expect(action.bottom, closeTo(workspace.bottom - 20, .1));
      expect(action.height, greaterThanOrEqualTo(48));
      if (sample.banner) {
        expect(workspace.top, greaterThanOrEqualTo(240));
        expect(workspace.height, greaterThanOrEqualTo(600));
      }
      await tester.tap(find.byKey(const Key('reachAction')));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('catalog action stays at the bottom when the menu scrolls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(768, 1366));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestCatalog(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    final dock = find.byKey(const Key('catalogActionDock'));
    final original = tester.getRect(dock);
    expect(original.top, greaterThan(1366 * .75));
    expect(find.text('Your selection is empty'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('productCatalogScroll')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(dock), original);
    expect(tester.takeException(), isNull);
  });

  testWidgets('food category symbols and item detail fit the portrait kiosk', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(872, 1396));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestCatalog(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('category-icon-chicken')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-icon-rice')), findsOneWidget);
    vm.selectProduct(vm.products.first);
    await tester.pumpAndSettle();
    final photo = tester.getRect(find.byKey(const Key('productDetailPhoto')));
    final summary = tester.getRect(
      find.byKey(const Key('productDetailSummary')),
    );
    final controls = tester.getRect(
      find.byKey(const Key('productDetailControls')),
    );
    expect(photo.right, lessThan(summary.left));
    expect(photo.top, closeTo(summary.top, .1));
    expect(controls.top, greaterThanOrEqualTo(photo.bottom));
    expect(controls.top, greaterThanOrEqualTo(summary.bottom));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Large (+RM 4.00)'));
    await tester.tap(find.text('Extra cheese'));
    await tester.enterText(find.byType(TextField), 'No onions');
    final add = find.textContaining('Add to order ·');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(vm.itemCount, 1);
    expect(vm.cart.single.variant?.name, 'Large');
    expect(vm.cart.single.addOns.single.name, 'Extra cheese');
    expect(vm.cart.single.remark, 'No onions');
  });

  testWidgets('food menu shows two cards across with square photos', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(872, 1396));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestCatalog(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();

    final itemBounds = <Rect>[];
    for (final id in ['chicken-burger', 'beef-burger']) {
      final item = find.byKey(Key('product-$id'));
      expect(item, findsOneWidget);
      final bounds = tester.getRect(item);
      itemBounds.add(bounds);
    }
    expect(itemBounds[0].top, closeTo(itemBounds[1].top, .1));
    expect(itemBounds[1].left, greaterThan(itemBounds[0].right));
    final artwork = find.descendant(
      of: find.byKey(const Key('product-chicken-burger')),
      matching: find.byType(Image),
    );
    final imageBounds = tester.getRect(artwork);
    expect(imageBounds.width, closeTo(imageBounds.height, .1));
    expect(tester.widget<Image>(artwork).fit, BoxFit.cover);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'category sidebar fills the workspace and scrolls independently',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(768, 1366));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await openTestConfiguration(vm);
      vm.setConfiguredMode(BusinessMode.food);
      await vm.continueAdminMode();
      for (var i = 1; i <= 25; i++) {
        expect(vm.addCategory('Extra $i'), isTrue);
      }
      await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
      await openTestCatalog(vm);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();

      final sidebar = tester.getRect(find.byKey(const Key('categorySidebar')));
      final dock = tester.getRect(find.byKey(const Key('catalogActionDock')));
      expect(sidebar.width, 118);
      expect(sidebar.bottom, closeTo(dock.bottom, 12));
      final burgerTile = find.byKey(const ValueKey('category-Burgers'));
      final burgerIcon = find.descendant(
        of: burgerTile,
        matching: find.byIcon(Icons.lunch_dining_outlined),
      );
      expect(
        tester.getRect(burgerIcon).bottom,
        lessThan(tester.getRect(find.text('Burgers')).top),
      );
      final scroll = find.byKey(const Key('categorySidebarScroll'));
      final last = find.byKey(const ValueKey('category-Extra 25'));
      await tester.scrollUntilVisible(
        last,
        300,
        scrollable: find.descendant(
          of: scroll,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(last);
      await tester.pumpAndSettle();
      expect(vm.selectedCategory, 'Extra 25');
      expect(tester.getRect(find.byKey(const Key('catalogActionDock'))), dock);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('keyboard reclaims the tall customer workspace', (tester) async {
    await tester.binding.setSurfaceSize(const Size(768, 1366));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestCatalog(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kioskAtmosphereHeader')), findsOneWidget);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kioskAtmosphereHeader')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('staff save status remains visible while sections scroll', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(768, 1366));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.services);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('staffSettingsDock'));
    final original = tester.getRect(save);
    expect(original.bottom, greaterThan(1300));
    await tester.drag(
      find.byKey(const Key('staffSettingsHome')),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(save), original);
    expect(tester.takeException(), isNull);
  });
}
