import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/ui/features/universal_kiosk/kiosk_entry.dart';

import 'support/kiosk_harness.dart';

const _capture = bool.fromEnvironment('CAPTURE_KIOSK');

Future<void> _captureEntry(WidgetTester tester, String name) async {
  if (!_capture) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byType(Scaffold).first);
    await precacheImage(const AssetImage(kioskLogoAsset), context);
    await precacheImage(
      const AssetImage('assets/images/universal-kiosk-hero.png'),
      context,
    );
  });
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('entryReviewRoot')),
    );
    final screenshot = await boundary.toImage(pixelRatio: 1);
    final bytes = await screenshot.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.dart_tool/kiosk-review');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    screenshot.dispose();
  });
}

Future<void> _tapEntry(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await inter.load();
    final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
    final iconFont = File(
      '${artifacts.path}/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await iconFont.exists()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(ByteData.sublistView(await iconFont.readAsBytes())),
        );
      await loader.load();
    }
  });

  for (final mode in BusinessMode.values) {
    testWidgets(
      'splash then main page opens saved ${mode.name} without changing settings',
      (tester) async {
        final settings = MemoryKioskSettingsStore();
        final vm = testViewModel(settingsStore: settings);
        addTearDown(vm.dispose);
        await configureTestMode(vm, mode);
        final saved = settings.value;
        await tester.pumpWidget(KioskApp(viewModel: vm));
        expect(find.byKey(const Key('kioskSplashScreen')), findsOneWidget);
        expect(find.byKey(const Key('kioskMainPage')), findsNothing);
        await tester.pump(const Duration(milliseconds: 700));
        expect(find.byKey(const Key('kioskSplashScreen')), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('kioskMainPage')), findsOneWidget);
        expect(find.text('Ready · ${mode.label}'), findsOneWidget);
        expect(find.byKey(const Key('getStartedButton')), findsNothing);
        expect(vm.hasStaffSession, isFalse);
        await _tapEntry(tester, find.byKey(const Key('openKioskButton')));
        await tester.pumpAndSettle();
        expect(vm.screen, UniversalScreen.welcome);
        expect(find.text(vm.startLabel), findsOneWidget);
        final logo = tester.widget<Image>(
          find.byKey(const Key('mysztechLogo')),
        );
        expect((logo.image as AssetImage).assetName, kioskLogoAsset);
        await _tapEntry(tester, find.byKey(const Key('getStartedButton')));
        await tester.pumpAndSettle();
        expect(
          vm.screen,
          mode == BusinessMode.food
              ? UniversalScreen.foodOrderType
              : vm.catalogScreen,
        );
        await vm.startNewOrder();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('appMainPageButton')), findsNothing);
        await _tapEntry(tester, find.byKey(const Key('welcomeLogoGesture')));
        expect(find.byKey(const Key('kioskMainPage')), findsNothing);
        expect(
          find.textContaining('return to the device home page'),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const Key('staffPinField')),
          '000000',
        );
        await _tapEntry(tester, find.byKey(const Key('unlockStaffButton')));
        expect(find.byKey(const Key('kioskMainPage')), findsNothing);
        expect(vm.hasStaffSession, isFalse);
        expect(
          find.text('Incorrect staff PIN. Please try again.'),
          findsOneWidget,
        );
        await _tapEntry(tester, find.text('Cancel'));
        expect(find.byKey(const Key('getStartedButton')), findsOneWidget);
        await _tapEntry(tester, find.byKey(const Key('welcomeLogoGesture')));
        await tester.enterText(
          find.byKey(const Key('staffPinField')),
          testStaffPin,
        );
        await _tapEntry(tester, find.byKey(const Key('unlockStaffButton')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('kioskMainPage')), findsOneWidget);
        expect(vm.cart, isEmpty);
        expect(vm.hasStaffSession, isFalse);
        expect(settings.value, saved);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'main configuration uses shared PIN, supports cancel, and locks again after exit',
    (tester) async {
      final settings = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.retail);
      final saved = settings.value;
      await tester.pumpWidget(KioskApp(viewModel: vm));
      await tester.pumpAndSettle();
      await _tapEntry(tester, find.byKey(const Key('configureSettingsButton')));
      await tester.pumpAndSettle();
      expect(find.text('Staff access'), findsOneWidget);
      expect(vm.hasStaffSession, isFalse);
      await tester.enterText(find.byKey(const Key('staffPinField')), '000000');
      await _tapEntry(tester, find.byKey(const Key('unlockStaffButton')));
      await tester.pumpAndSettle();
      expect(
        find.text('Incorrect staff PIN. Please try again.'),
        findsOneWidget,
      );
      expect(vm.hasStaffSession, isFalse);
      await _tapEntry(tester, find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('kioskMainPage')), findsOneWidget);
      await _tapEntry(tester, find.byKey(const Key('configureSettingsButton')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('staffPinField')),
        testStaffPin,
      );
      await _tapEntry(tester, find.byKey(const Key('unlockStaffButton')));
      await tester.pumpAndSettle();
      expect(vm.hasStaffSession, isTrue);
      expect(vm.isAdmin, isTrue);
      expect(find.byKey(const Key('kioskMainPage')), findsNothing);
      await _tapEntry(tester, find.byKey(const Key('returnToKioskButton')));
      await tester.pumpAndSettle();
      expect(vm.hasStaffSession, isFalse);
      expect(find.byKey(const Key('getStartedButton')), findsOneWidget);
      await tester.longPress(find.byKey(const Key('welcomeLogoGesture')));
      await tester.pumpAndSettle();
      expect(find.textContaining('to open Staff Settings'), findsOneWidget);
      await _tapEntry(tester, find.text('Cancel'));
      await _tapEntry(tester, find.byKey(const Key('welcomeLogoGesture')));
      await tester.enterText(
        find.byKey(const Key('staffPinField')),
        testStaffPin,
      );
      await _tapEntry(tester, find.byKey(const Key('unlockStaffButton')));
      await tester.pumpAndSettle();
      await _tapEntry(tester, find.byKey(const Key('configureSettingsButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('staffPinField')), findsOneWidget);
      expect(vm.hasStaffSession, isFalse);
      expect(settings.value, saved);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'new device main page blocks ordering until configuration and activation',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await vm.initialize();
      await tester.pumpWidget(KioskApp(viewModel: vm));
      await tester.pumpAndSettle();
      expect(find.text('Setup required'), findsOneWidget);
      final button = tester.widget<PrimaryActionButton>(
        find.byKey(const Key('openKioskButton')),
      );
      expect(button.onPressed, isNull);
      await _tapEntry(tester, find.byKey(const Key('openKioskButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('kioskMainPage')), findsOneWidget);
      await _tapEntry(tester, find.byKey(const Key('configureSettingsButton')));
      await tester.pumpAndSettle();
      expect(find.text('Set up this kiosk'), findsOneWidget);
      expect(find.byKey(const Key('staffPinField')), findsNothing);
      expect(vm.canOrder, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid saved setup stays in recovery after splash with no configure bypass',
    (tester) async {
      final settings = MemoryKioskSettingsStore()..value = '{broken';
      final vm = testViewModel(settingsStore: settings);
      addTearDown(vm.dispose);
      await vm.initialize();
      await tester.pumpWidget(KioskApp(viewModel: vm));
      expect(find.byKey(const Key('kioskSplashScreen')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Staff recovery required'), findsOneWidget);
      expect(find.byKey(const Key('kioskMainPage')), findsNothing);
      expect(find.byKey(const Key('configureSettingsButton')), findsNothing);
      expect(find.byKey(const Key('createStaffPinField')), findsNothing);
      expect(settings.value, '{broken');
      expect(vm.canOrder, isFalse);
    },
  );

  testWidgets(
    'restart always returns to splash and main without restoring staff access',
    (tester) async {
      final settings = MemoryKioskSettingsStore();
      final first = testViewModel(settingsStore: settings);
      addTearDown(first.dispose);
      await configureTestMode(first, BusinessMode.services);
      await openTestConfiguration(first);
      expect(first.hasStaffSession, isTrue);
      final restarted = testViewModel(settingsStore: settings);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      await tester.pumpWidget(KioskApp(viewModel: restarted));
      expect(find.byKey(const Key('kioskSplashScreen')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('kioskMainPage')), findsOneWidget);
      expect(restarted.configuredMode, BusinessMode.services);
      expect(restarted.hasStaffSession, isFalse);
      await _tapEntry(tester, find.byKey(const Key('configureSettingsButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('staffPinField')), findsOneWidget);
    },
  );

  testWidgets('disposing during splash cancels its timer', (tester) async {
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await vm.initialize();
    await tester.pumpWidget(
      KioskApp(viewModel: vm, splashDuration: const Duration(seconds: 5)),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(768, 1366),
    const Size(1080, 1920),
    const Size(1280, 800),
    const Size(1920, 1080),
  ]) {
    testWidgets('main page fills $size without a centered outer frame', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final activated in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: UniversalTheme.theme,
            home: KioskMainPage(
              key: ValueKey(activated),
              activated: activated,
              modeLabel: 'Food & Beverage',
              onOpenKiosk: () {},
              onConfigure: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/images/universal-kiosk-hero.png'),
            tester.element(find.byKey(const Key('mainPageLogo'))),
          );
        });
        await tester.pumpAndSettle();
        final header = tester.getRect(find.byKey(const Key('mainPageHeader')));
        final logo = tester.getRect(find.byKey(const Key('mainPageLogo')));
        final image = tester.getRect(find.byKey(const Key('mainPageHero')));
        final details = tester.getRect(
          find.byKey(const Key('mainPageDetails')),
        );
        final scroll = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byKey(const Key('mainPageScroll')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        expect(header.top, 0);
        expect(header.width, size.width);
        expect(logo.top, 16);
        expect(image.top, closeTo(header.bottom, .1));
        expect(details.bottom, lessThanOrEqualTo(size.height + .1));
        expect(scroll.maxScrollExtent, closeTo(0, .1));
        if (size.width > size.height) {
          expect(image.height, greaterThan(size.height * .65));
          expect(details.left, greaterThanOrEqualTo(image.right));
          expect(details.right, closeTo(size.width, .1));
        } else {
          expect(image.height, greaterThan(size.height * .4));
          expect(details.width, size.width);
          expect(details.top, closeTo(image.bottom, .1));
        }
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(768, 1366),
    const Size(1280, 800),
  ]) {
    testWidgets('entry screens fit $size with standard and doubled text', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opens = 0;
      var configurations = 0;
      for (final scale in [1.0, 2.0]) {
        for (final screen in [
          const KioskSplashScreen(),
          KioskMainPage(
            activated: true,
            modeLabel: 'Food & Beverage',
            onOpenKiosk: () => opens++,
            onConfigure: () => configurations++,
          ),
        ]) {
          await tester.pumpWidget(
            RepaintBoundary(
              key: const Key('entryReviewRoot'),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: UniversalTheme.theme,
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: screen,
                ),
              ),
            ),
          );
          await tester.pump();
          if (screen is KioskMainPage) {
            await tester.ensureVisible(
              find.byKey(const Key('openKioskButton')),
            );
            await _tapEntry(tester, find.byKey(const Key('openKioskButton')));
            await tester.ensureVisible(
              find.byKey(const Key('configureSettingsButton')),
            );
            await _tapEntry(
              tester,
              find.byKey(const Key('configureSettingsButton')),
            );
          }
          expect(tester.takeException(), isNull);
          if (scale == 1) {
            if (screen is KioskMainPage) {
              await tester.drag(
                find.byKey(const Key('mainPageScroll')),
                const Offset(0, 2000),
              );
              await tester.pump(const Duration(seconds: 1));
            }
            await _captureEntry(
              tester,
              '${screen is KioskMainPage ? 'app-main' : 'app-splash'}-${size.width.toInt()}',
            );
          }
        }
      }
      expect(opens, 2);
      expect(configurations, 2);
    });
  }
}
