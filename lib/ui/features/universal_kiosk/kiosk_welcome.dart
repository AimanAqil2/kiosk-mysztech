import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../../../domain/models/universal_kiosk_models.dart';
import '../../core/universal_brand.dart';

@immutable
class KioskWelcomeContent {
  const KioskWelcomeContent({
    required this.badge,
    required this.heading,
    required this.description,
    required this.startLabel,
    required this.imageAsset,
  });

  final String badge;
  final String heading;
  final String description;
  final String startLabel;
  final String imageAsset;

  static KioskWelcomeContent forMode(BusinessMode mode) => switch (mode) {
    BusinessMode.food => const KioskWelcomeContent(
      badge: 'F&B',
      heading: 'Order at your pace.',
      description:
          "Explore the menu and order for dine-in or takeaway when you're ready.",
      startLabel: 'Start order',
      imageAsset: 'assets/images/welcome-food-reference.png',
    ),
    BusinessMode.retail => const KioskWelcomeContent(
      badge: 'Retail',
      heading: 'Your items. Your pace.',
      description:
          'Scan your items one by one, check your basket, then pay at the counter.',
      startLabel: 'Start checkout',
      imageAsset: 'assets/images/welcome-retail-reference.png',
    ),
    BusinessMode.services => const KioskWelcomeContent(
      badge: 'Services',
      heading: 'Your style, your choice.',
      description: 'Choose one service per category, then pay at the counter.',
      startLabel: 'Choose services',
      imageAsset: 'assets/images/welcome-services-reference.png',
    ),
  };
}

// Pure presentation: previews and tests do not need storage or native plugins.
class KioskWelcome extends StatelessWidget {
  const KioskWelcome({
    super.key,
    required this.mode,
    required this.onStart,
    this.onStaffAccess,
    this.headingOverride,
    this.onMainPageAccess,
    this.comingSoon = false,
  });

  final BusinessMode mode;
  final VoidCallback onStart;
  final VoidCallback? onStaffAccess;
  final String? headingOverride;
  final VoidCallback? onMainPageAccess;
  final bool comingSoon;

  static const _cream = Color(0xFFFCF8F3);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // A portrait composition remains readable on wide kiosk windows.
      // Only the photograph is fitted; text and controls retain real sizing.
      final wide = constraints.maxWidth > constraints.maxHeight;
      final width = math.min(constraints.maxWidth, wide ? 840.0 : 1200.0);
      final height = constraints.maxHeight;
      final content = KioskWelcomeContent.forMode(mode);
      final heading = comingSoon
          ? 'Coming soon'
          : headingOverride ?? content.heading;
      final description = comingSoon
          ? 'Services mode is on hold for now. Please ask staff for assistance.'
          : content.description;
      final scaler = MediaQuery.textScalerOf(context);
      final headerHeight = width > 630 ? 72.0 : 65.0;
      final inset = (width * .06).clamp(24.0, 64.0);
      const textInset = 0.0;
      final topPadding = width > 630 ? 52.0 : 38.0;
      const gap = 12.0;
      const actionGap = 32.0;
      const radius = 28.0;
      final headingStyle = UniversalType.heading.copyWith(
        fontFamily: 'Inter',
        fontSize: (width * .040).clamp(27.0, 36.0),
        height: 1.12,
        letterSpacing: -.8,
        fontVariations: const [FontVariation('wght', 700)],
      );
      final bodyStyle = TextStyle(
        fontFamily: 'Inter',
        fontSize: (width * .023).clamp(16.0, 19.0),
        height: 1.5,
        color: UniversalColors.muted,
      );
      final actionStyle = UniversalType.button.copyWith(fontSize: 18);
      double textHeight(String text, TextStyle style, double maxWidth) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout(maxWidth: maxWidth);
        final measured = painter.height;
        painter.dispose();
        return measured;
      }

      final contentWidth = math.min(width - inset * 2, 720.0);
      final textWidth = contentWidth - textInset * 2;
      final descriptionWidth = math.min(textWidth, 560.0);
      final buttonWidth = textWidth;
      final buttonHeight = math.max(
        64.0,
        BusinessMode.values
                .map(
                  (mode) => textHeight(
                    comingSoon
                        ? 'Coming soon'
                        : KioskWelcomeContent.forMode(mode).startLabel,
                    actionStyle,
                    buttonWidth - 64,
                  ),
                )
                .reduce(math.max) +
            20,
      );
      // Reserve the same text slots across modes so their controls line up.
      final headingHeight = BusinessMode.values
          .map(
            (mode) => textHeight(
              comingSoon
                  ? heading
                  : headingOverride ??
                        KioskWelcomeContent.forMode(mode).heading,
              headingStyle,
              textWidth,
            ),
          )
          .reduce(math.max);
      final descriptionHeight = BusinessMode.values
          .map(
            (mode) => textHeight(
              comingSoon
                  ? description
                  : KioskWelcomeContent.forMode(mode).description,
              bodyStyle,
              descriptionWidth,
            ),
          )
          .reduce(math.max);
      final panelHeight =
          topPadding +
          headingHeight +
          gap +
          descriptionHeight +
          actionGap +
          buttonHeight +
          topPadding;
      // Grow and scroll only when the available height cannot accommodate
      // readable text, a usable action, and a meaningful area of the photo.
      final pageHeight = math.max(
        height,
        headerHeight + panelHeight + 200 - radius,
      );
      return ColoredBox(
        color: _cream,
        child: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              key: const Key('welcomeScroll'),
              child: SizedBox(
                height: pageHeight,
                child: Column(
                  children: [
                    _WelcomeHeader(
                      width: width,
                      height: headerHeight,
                      badge: content.badge,
                      onStaffAccess: onStaffAccess,
                      onMainPageAccess: onMainPageAccess,
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            bottom: panelHeight - radius,
                            child: WelcomeReferencePhoto(
                              key: const Key('welcomeImage'),
                              asset: content.imageAsset,
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: panelHeight,
                            child: DecoratedBox(
                              key: const Key('welcomePanel'),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(radius),
                                ),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFFCF8F3),
                                    Color(0xFFFFFCF8),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  inset,
                                  topPadding,
                                  inset,
                                  topPadding,
                                ),
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: SizedBox(
                                    width: contentWidth,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: textInset,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              SizedBox(
                                                height: headingHeight,
                                                child: Text(
                                                  heading,
                                                  key: const Key(
                                                    'welcomeHeading',
                                                  ),
                                                  style: headingStyle,
                                                ),
                                              ),
                                              SizedBox(height: gap),
                                              SizedBox(
                                                height: descriptionHeight,
                                                child: Align(
                                                  alignment: Alignment.topLeft,
                                                  child: SizedBox(
                                                    width: descriptionWidth,
                                                    child: Text(
                                                      description,
                                                      key: const Key(
                                                        'welcomeDescription',
                                                      ),
                                                      style: bodyStyle,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        SizedBox(height: actionGap),
                                        Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: textInset,
                                          ),
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: SizedBox(
                                              width: buttonWidth,
                                              height: buttonHeight,
                                              child: PrimaryActionButton(
                                                key: const Key(
                                                  'getStartedButton',
                                                ),
                                                label: comingSoon
                                                    ? 'Coming soon'
                                                    : content.startLabel,
                                                icon: comingSoon
                                                    ? Icons.schedule_outlined
                                                    : Icons.arrow_forward,
                                                iconAtEnd: true,
                                                kiosk: true,
                                                expanded: true,
                                                onPressed: comingSoon
                                                    ? null
                                                    : onStart,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader({
    required this.width,
    required this.height,
    required this.badge,
    this.onStaffAccess,
    this.onMainPageAccess,
  });

  final double width;
  final double height;
  final String badge;
  final VoidCallback? onStaffAccess;
  final VoidCallback? onMainPageAccess;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('welcomeHeader'),
    height: height,
    padding: EdgeInsets.symmetric(horizontal: (width * .04).clamp(12.0, 40.0)),
    color: KioskWelcome._cream,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        InkWell(
          key: const Key('welcomeLogoGesture'),
          onLongPress: onStaffAccess,
          onTap: onMainPageAccess,
          child: SizedBox(
            height: 48,
            child: UniversalLogo(compact: width <= 630),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Container(
                  key: const Key('welcomeModeBadge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2E9DE),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: UniversalColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Shows only the photographic rectangle of the supplied design reference.
/// The original logo, caption and button are outside this clipped source
/// viewport; the corresponding controls above are live Flutter widgets.
class WelcomeReferencePhoto extends StatelessWidget {
  const WelcomeReferencePhoto({super.key, required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        alignment: const Alignment(0, .35),
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: 982,
          height: 998,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 982,
              maxWidth: 982,
              minHeight: 1602,
              maxHeight: 1602,
              child: Transform.translate(
                offset: const Offset(0, -114),
                child: Image.asset(
                  asset,
                  width: 982,
                  height: 1602,
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _welcomePreview(BusinessMode mode) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: UniversalTheme.theme,
  home: Scaffold(
    body: KioskWelcome(mode: mode, onStart: () {}),
  ),
);

@Preview(name: 'F&B reference', group: 'Kiosk welcome', size: Size(982, 1602))
Widget foodWelcomePreview() => _welcomePreview(BusinessMode.food);

@Preview(name: 'Retail kiosk', group: 'Kiosk welcome', size: Size(768, 1366))
@Preview(name: 'Compact retail', group: 'Kiosk welcome', size: Size(390, 844))
@Preview(name: 'Wide kiosk', group: 'Kiosk welcome', size: Size(1280, 800))
Widget kioskWelcomePreview() => _welcomePreview(BusinessMode.retail);

@Preview(
  name: 'Services reference',
  group: 'Kiosk welcome',
  size: Size(982, 1602),
)
@Preview(
  name: 'Accessible text',
  group: 'Kiosk welcome',
  size: Size(390, 844),
  textScaleFactor: 1.5,
)
Widget servicesWelcomePreview() => _welcomePreview(BusinessMode.services);
