import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';
import 'package:kiosk/ui/features/universal_kiosk/kiosk_welcome.dart';

import 'support/kiosk_harness.dart';

void main() {
  setUpAll(() async {
    final inter = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await inter.load();
  });

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(768, 1366),
    const Size(982, 1602),
    const Size(1080, 1920),
    const Size(1200, 2400),
    const Size(1280, 800),
    const Size(1920, 1080),
    const Size(800, 480),
  ]) {
    testWidgets('reference welcome has live controls at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final vm = testViewModel();
      addTearDown(vm.dispose);
      Rect? firstButton;
      Rect? firstPanel;
      for (final mode in BusinessMode.values) {
        await configureTestMode(vm, mode);
        await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
        await tester.pumpAndSettle();
        final content = KioskWelcomeContent.forMode(mode);
        expect(find.text(content.heading), findsOneWidget);
        expect(find.text(content.description), findsOneWidget);
        expect(find.text(content.startLabel), findsOneWidget);
        expect(find.text(content.badge), findsOneWidget);
        final photo = tester.widget<WelcomeReferencePhoto>(
          find.byKey(const Key('welcomeImage')),
        );
        expect(photo.asset, content.imageAsset);
        final image = tester.getRect(find.byKey(const Key('welcomeImage')));
        final header = tester.getRect(find.byKey(const Key('welcomeHeader')));
        final panel = tester.getRect(find.byKey(const Key('welcomePanel')));
        final heading = tester.getRect(find.byKey(const Key('welcomeHeading')));
        final description = tester.getRect(
          find.byKey(const Key('welcomeDescription')),
        );
        final start = find.byKey(const Key('getStartedButton'));
        final button = tester.getRect(start);
        expect(image.top, closeTo(header.bottom, .01));
        expect(image.width, closeTo(header.width, .01));
        expect(image.bottom, greaterThan(panel.top));
        expect(heading.top, greaterThan(panel.top));
        expect(heading.top - panel.top, inInclusiveRange(38, 52));
        expect(panel.bottom - button.bottom, inInclusiveRange(38, 52));
        expect(heading.bottom, lessThan(description.top));
        expect(description.bottom, lessThan(button.top));
        expect(button.height, closeTo(64, .01));
        expect(button.width, inInclusiveRange(220, 720));
        expect(button.width, greaterThanOrEqualTo(header.width * .6));
        expect(button.left, closeTo(heading.left, .01));
        expect(description.left, closeTo(heading.left, .01));
        expect(find.byKey(const Key('appMainPageButton')), findsNothing);
        expect(find.byIcon(Icons.home_outlined), findsNothing);
        final badge = tester.getRect(find.byKey(const Key('welcomeModeBadge')));
        expect(
          badge.right,
          closeTo(header.right - (header.width * .04).clamp(12, 40), .01),
        );
        if (firstButton != null) {
          expect(
            button,
            firstButton,
            reason: 'Start action stays aligned across modes',
          );
          expect(panel, firstPanel, reason: 'Panel stays aligned across modes');
        }
        firstButton ??= button;
        firstPanel ??= panel;
        final headingStyle = tester
            .widget<Text>(find.byKey(const Key('welcomeHeading')))
            .style!;
        expect(headingStyle.fontSize, inInclusiveRange(27, 36));
        expect(headingStyle.fontVariations, const [FontVariation('wght', 700)]);
        final bodyStyle = tester
            .widget<Text>(find.byKey(const Key('welcomeDescription')))
            .style!;
        expect(bodyStyle.fontSize, inInclusiveRange(16, 19));
        expect(bodyStyle.color, UniversalColors.muted);
        final action = tester.widget<TextButton>(
          find.descendant(of: start, matching: find.byType(TextButton)),
        );
        expect(action.style!.textStyle!.resolve({})!.fontSize, 18);
        expect(
          action.style!.textStyle!.resolve({})!.fontVariations,
          UniversalType.button.fontVariations,
        );
        expect(
          action.style!.backgroundColor!.resolve({}),
          UniversalColors.orange,
        );
        expect(
          action.style!.backgroundColor!.resolve({WidgetState.hovered}),
          UniversalColors.orangeHover,
        );
        expect(
          header.width,
          closeTo(
            size.width > size.height ? size.width.clamp(0, 840) : size.width,
            .01,
          ),
        );
        expect(
          find.descendant(of: start, matching: find.byType(TextButton)),
          findsOneWidget,
        );
        final arrow = tester.getRect(
          find.descendant(
            of: start,
            matching: find.byIcon(Icons.arrow_forward),
          ),
        );
        final label = tester.getRect(find.text(content.startLabel));
        expect(arrow.left, greaterThan(label.right));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(start);
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(
          vm.screen,
          mode == BusinessMode.food
              ? UniversalScreen.foodOrderType
              : vm.catalogScreen,
        );
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('enlarged text keeps all mode actions aligned and usable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Rect? firstButton;
    Rect? firstPanel;
    var starts = 0;
    for (final mode in BusinessMode.values) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          theme: UniversalTheme.theme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: KioskWelcome(mode: mode, onStart: () => starts++),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final start = find.byKey(const Key('getStartedButton'));
      final button = tester.getRect(start);
      final panel = tester.getRect(find.byKey(const Key('welcomePanel')));
      expect(button.height, greaterThanOrEqualTo(60));
      if (firstButton != null) {
        expect(button, firstButton);
        expect(panel, firstPanel);
      }
      firstButton ??= button;
      firstPanel ??= panel;
      await tester.ensureVisible(start);
      await tester.tap(start);
      expect(tester.takeException(), isNull);
    }
    expect(starts, BusinessMode.values.length);
  });

  testWidgets(
    'large text and custom headings scroll without hiding the action',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var starts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.8),
            ),
            child: Scaffold(
              body: KioskWelcome(
                mode: BusinessMode.retail,
                headingOverride: 'Welcome to our MYSZTECH neighbourhood store',
                onStart: () => starts++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Welcome to our MYSZTECH neighbourhood store'),
        findsOneWidget,
      );
      final start = find.byKey(const Key('getStartedButton'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      expect(starts, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
