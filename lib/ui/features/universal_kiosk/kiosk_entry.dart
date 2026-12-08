import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../../core/universal_brand.dart';
import '../../core/kiosk_reach_layout.dart';

class KioskSplashScreen extends StatelessWidget {
  const KioskSplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('kioskSplashScreen'),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset(
                    kioskLogoAsset,
                    key: const Key('splashLogo'),
                    width: math.min(
                      224,
                      math.min(
                        constraints.maxWidth * .55,
                        constraints.maxHeight * .42,
                      ),
                    ),
                    semanticLabel: 'MYSZTECH Kiosk',
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'MYSZTECH Kiosk',
                  style: UniversalType.sectionHeading,
                ),
                const SizedBox(height: 12),
                const Text('Getting your kiosk ready…'),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(minHeight: 3),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class KioskMainPage extends StatelessWidget {
  const KioskMainPage({
    super.key,
    required this.activated,
    required this.modeLabel,
    this.modeAvailable = true,
    required this.onOpenKiosk,
    required this.onConfigure,
  });

  final bool activated;
  final String modeLabel;
  final bool modeAvailable;
  final VoidCallback onOpenKiosk;
  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('kioskMainPage'),
    body: KioskAmbientBackground(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 600;
            final inset = compact ? 20.0 : 32.0;
            final wide =
                constraints.maxWidth >= 1000 &&
                constraints.maxWidth > constraints.maxHeight * 1.15 &&
                MediaQuery.textScalerOf(context).scale(1) <= 1.4;
            final artwork = Padding(
              padding: EdgeInsets.fromLTRB(inset, 0, wide ? 0 : inset, 0),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/images/universal-kiosk-hero.png',
                    key: const Key('mainPageHero'),
                    fit: BoxFit.cover,
                    alignment: const Alignment(.65, 0),
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            );
            final details = _details(context, compact, inset);
            // Grow the artwork into unused display space, rather than centering
            // the whole page. Intrinsic minimums preserve scroll access.
            return CustomScrollView(
              key: const Key('mainPageScroll'),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    key: const Key('mainPageHeader'),
                    padding: EdgeInsets.fromLTRB(inset, 16, inset, 20),
                    child: Row(
                      children: [
                        UniversalLogo(
                          key: const Key('mainPageLogo'),
                          compact: compact,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            'DEVICE HOME',
                            textAlign: TextAlign.right,
                            style: UniversalType.metadata.copyWith(
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: wide
                      ? Row(
                          key: const Key('mainPageWideLayout'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 5,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 24),
                                child: artwork,
                              ),
                            ),
                            Expanded(
                              flex: 6,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: details,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: artwork),
                            details,
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget _details(BuildContext context, bool compact, double inset) => Padding(
    key: const Key('mainPageDetails'),
    padding: EdgeInsets.fromLTRB(inset, 28, inset, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: UniversalColors.orangeSoft,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Text(
              'UNIVERSAL SELF-SERVICE',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: UniversalColors.orangeDark,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          activated ? 'One kiosk. Every business.' : 'Make this kiosk yours.',
          style: UniversalType.heading.copyWith(
            fontSize: compact ? 30 : 38,
            height: 1.12,
            letterSpacing: -.8,
            fontVariations: const [FontVariation('wght', 700)],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          activated
              ? modeAvailable
                    ? 'A simple way to order and shop. Your customer experience is ready to open.'
                    : 'Services is coming soon. Use Configure settings to choose Food & Beverage or Retail.'
              : 'Choose your business mode, prepare your catalog and personalize the customer experience.',
          style: TextStyle(
            fontSize: compact ? 17 : 18,
            height: 1.5,
            color: UniversalColors.muted,
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final mode in [
              (Icons.restaurant_outlined, 'Food & Beverage'),
              (Icons.shopping_bag_outlined, 'Retail'),
              (Icons.calendar_month_outlined, 'Services · Coming soon'),
            ])
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: UniversalColors.line),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(mode.$1, size: 18, color: UniversalColors.orangeDark),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        mode.$2,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          key: const Key('mainPageStatus'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: activated && modeAvailable
                ? const Color(0xFFF1F6F0)
                : UniversalColors.orangeSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                activated && modeAvailable
                    ? Icons.check_circle_outline
                    : Icons.settings_outlined,
                size: 20,
                color: activated && modeAvailable
                    ? UniversalColors.success
                    : UniversalColors.orangeDark,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  activated
                      ? modeAvailable
                            ? 'Ready · $modeLabel'
                            : '$modeLabel · Coming soon'
                      : 'Setup required',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: PrimaryActionButton(
            key: const Key('openKioskButton'),
            label: 'Open kiosk',
            icon: Icons.arrow_forward,
            iconAtEnd: true,
            kiosk: true,
            expanded: true,
            onPressed: activated ? onOpenKiosk : null,
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: SecondaryActionButton(
            key: const Key('configureSettingsButton'),
            label: 'Configure settings',
            icon: Icons.settings_outlined,
            onPressed: onConfigure,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          activated
              ? 'Admin & staff · Shared PIN protected'
              : 'Create the shared staff PIN during setup.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        const Text(
          'Local demo · Simulated checkout',
          textAlign: TextAlign.center,
          style: UniversalType.metadata,
        ),
      ],
    ),
  );
}

@Preview(name: 'Splash', group: 'App entry', size: Size(768, 1366))
Widget kioskSplashPreview() =>
    MaterialApp(theme: UniversalTheme.theme, home: const KioskSplashScreen());

@Preview(name: 'Main page', group: 'App entry', size: Size(768, 1366))
@Preview(name: 'Tall main page', group: 'App entry', size: Size(1080, 1920))
@Preview(name: 'Wide main page', group: 'App entry', size: Size(1280, 800))
@Preview(name: 'Compact main page', group: 'App entry', size: Size(320, 568))
@Preview(
  name: 'Accessible main page',
  group: 'App entry',
  size: Size(390, 844),
  textScaleFactor: 2,
)
Widget kioskMainPagePreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: KioskMainPage(
    activated: true,
    modeLabel: 'Food & Beverage',
    onOpenKiosk: () {},
    onConfigure: () {},
  ),
);
