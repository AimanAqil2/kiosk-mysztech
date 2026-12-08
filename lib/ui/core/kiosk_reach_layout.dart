import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import 'universal_brand.dart';

// Reserve the upper part of a tall kiosk for atmosphere, not touch controls.
// Compact windows, large text and keyboards get the full working area back.
class KioskReachStage extends StatelessWidget {
  const KioskReachStage({
    super.key,
    required this.title,
    required this.description,
    required this.child,
    this.image,
    this.eyebrow = 'MYSZTECH KIOSK',
    this.keyboardVisible = false,
    this.enableBanner = true,
  });

  final String title;
  final String description;
  final String eyebrow;
  final Widget? image;
  final Widget child;
  final bool keyboardVisible;
  final bool enableBanner;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const eyebrowStyle = TextStyle(
        color: Color(0xFFFFD7BF),
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.3,
      );
      final titleStyle = UniversalType.heading.copyWith(
        color: Colors.white,
        fontSize: 32,
        height: 1.15,
      );
      const descriptionStyle = TextStyle(
        color: Color(0xFFF4E8DD),
        fontSize: 16,
        height: 1.4,
      );
      double measuredHeight(String value, TextStyle style) {
        final painter =
            TextPainter(
              text: TextSpan(
                text: value,
                style: DefaultTextStyle.of(context).style.merge(style),
              ),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
            )..layout(
              maxWidth: math
                  .min(constraints.maxWidth - 72, constraints.maxWidth * .68)
                  .clamp(1.0, double.infinity),
            );
        final height = painter.height;
        painter.dispose();
        return height;
      }

      final bannerHeight = math.max(
        (constraints.maxHeight * .22).clamp(240.0, 320.0),
        measuredHeight(eyebrow, eyebrowStyle) +
            measuredHeight(title, titleStyle) +
            measuredHeight(description, descriptionStyle) +
            70,
      );
      final showBanner =
          enableBanner &&
          constraints.maxHeight >= 900 &&
          constraints.maxWidth >= 600 &&
          bannerHeight <= 360 &&
          constraints.maxHeight - bannerHeight >= 600 &&
          constraints.maxHeight > constraints.maxWidth * 1.1 &&
          MediaQuery.textScalerOf(context).scale(1) <= 1.2 &&
          !keyboardVisible &&
          MediaQuery.viewInsetsOf(context).bottom == 0;
      return KioskAmbientBackground(
        child: Column(
          children: [
            if (showBanner)
              SizedBox(
                key: const Key('kioskAtmosphereHeader'),
                height: bannerHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Color(0xFF372B23)),
                    if (image != null) ExcludeSemantics(child: image!),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xF029211C), Color(0x3329211C)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 36,
                          vertical: 24,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * .68,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(eyebrow, style: eyebrowStyle),
                              const SizedBox(height: 12),
                              Text(title, style: titleStyle),
                              const SizedBox(height: 10),
                              Text(description, style: descriptionStyle),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(showBanner ? 28 : 0),
                ),
                child: ColoredBox(
                  key: const Key('kioskInteractionArea'),
                  color: UniversalColors.canvas,
                  child: child,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class KioskAmbientBackground extends StatelessWidget {
  const KioskAmbientBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFFF1E6DA), UniversalColors.canvas],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
    ),
    child: child,
  );
}

@Preview(
  name: 'Compact working area',
  group: 'Kiosk layout',
  size: Size(768, 1366),
)
@Preview(name: 'Compact workspace', group: 'Kiosk layout', size: Size(800, 600))
Widget kioskReachStagePreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: Scaffold(
    body: KioskReachStage(
      title: 'Made for your pace.',
      description: 'Browse above. Continue with the controls below.',
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: PrimaryActionButton(
            label: 'Continue',
            expanded: true,
            onPressed: () {},
          ),
        ),
      ),
    ),
  ),
);
