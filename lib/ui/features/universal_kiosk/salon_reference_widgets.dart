import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../../../domain/models/salon_reference.dart';
import '../../../domain/models/universal_kiosk_models.dart';
import '../../core/money.dart';
import '../../core/universal_brand.dart';

// The reference boards are bundled once. Clip their panels at render time so
// catalog cards, dialogs and length choices all use the same offline images.
class SalonReferenceImage extends StatelessWidget {
  const SalonReferenceImage({super.key, required this.reference});
  final SalonReference reference;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: '${reference.label}, illustrative AI-generated salon reference',
    child: ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) => OverflowBox(
          alignment: Alignment(
            -1 + reference.column * 2 / (SalonReference.columns - 1),
            reference.rows == 1
                ? 0
                : -1 + reference.row * 2 / (reference.rows - 1),
          ),
          minWidth: constraints.maxWidth * SalonReference.columns,
          maxWidth: constraints.maxWidth * SalonReference.columns,
          minHeight: constraints.maxHeight * reference.rows,
          maxHeight: constraints.maxHeight * reference.rows,
          child: Image.asset(
            reference.asset,
            fit: BoxFit.fill,
            excludeFromSemantics: true,
          ),
        ),
      ),
    ),
  );
}

Future<void> showSalonReference(
  BuildContext context,
  SalonReference reference,
) => showDialog<void>(
  context: context,
  builder: (context) => Dialog(
    insetPadding: const EdgeInsets.all(20),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${reference.label} reference',
              style: UniversalType.sectionHeading,
            ),
            const SizedBox(height: 14),
            AspectRatio(
              aspectRatio: reference.rows == 1 ? .5 : 1,
              child: SalonReferenceImage(reference: reference),
            ),
            const SizedBox(height: 12),
            const Text(
              'Illustrative AI-generated example, not a guaranteed result. Hair texture and finish vary. Confirm your preferred look and pricing with staff.',
              style: UniversalType.metadata,
            ),
            const SizedBox(height: 16),
            SecondaryActionButton(
              label: 'Close',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  ),
);

class SalonHairLengthOptions extends StatelessWidget {
  const SalonHairLengthOptions({
    super.key,
    required this.options,
    required this.basePriceMinor,
    required this.selectedName,
    required this.onSelected,
  });
  final List<KioskOption> options;
  final int basePriceMinor;
  final String? selectedName;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Choose your current hair length for pricing. These are approximate examples; confirm the length with staff.',
        style: UniversalType.metadata,
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final count =
              ((constraints.maxWidth + 12) / (scale > 1.4 ? 200 : 150))
                  .floor()
                  .clamp(1, 3);
          final width = math.min(
            220.0,
            (constraints.maxWidth - (count - 1) * 12) / count,
          );
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final option in options)
                Semantics(
                  key: ValueKey('hair-length-${option.name.toLowerCase()}'),
                  button: true,
                  selected: selectedName == option.name,
                  child: SizedBox(
                    width: width,
                    child: Material(
                      color: selectedName == option.name
                          ? UniversalColors.orangeSoft
                          : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: selectedName == option.name
                              ? UniversalColors.orange
                              : UniversalColors.line,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onSelected(option.name),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (SalonReference.forLength(option.name) != null)
                                SizedBox(
                                  height: 152,
                                  child: AspectRatio(
                                    aspectRatio: .5,
                                    child: SalonReferenceImage(
                                      reference: SalonReference.forLength(
                                        option.name,
                                      )!,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight:
                                      MediaQuery.textScalerOf(
                                        context,
                                      ).scale(16) *
                                      2.8,
                                ),
                                child: Center(
                                  child: Text(
                                    '${option.name} · ${formatMoney(basePriceMinor + option.surchargeMinor)}',
                                    textAlign: TextAlign.center,
                                    softWrap: true,
                                    style: UniversalType.button,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight:
                                      MediaQuery.textScalerOf(
                                        context,
                                      ).scale(12) *
                                      2.8,
                                ),
                                child: Center(
                                  child: Text(
                                    _lengthCaption(option.name),
                                    style: UniversalType.metadata,
                                    textAlign: TextAlign.center,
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
          );
        },
      ),
    ],
  );

  static String _lengthCaption(String name) =>
      switch (name.trim().toLowerCase()) {
        'short' => 'Above shoulders',
        'medium' => 'Around shoulders',
        'long' => 'Below shoulders',
        _ => 'Confirm with staff',
      };
}

@Preview(
  name: 'Hair length picture choices',
  group: 'MYSZTECH salon',
  size: Size(768, 650),
)
@Preview(
  name: 'Hair length small display',
  group: 'MYSZTECH salon',
  size: Size(390, 844),
  textScaleFactor: 1.3,
)
Widget salonHairLengthPreview() =>
    MaterialApp(theme: UniversalTheme.theme, home: const _LengthPreview());

class _LengthPreview extends StatefulWidget {
  const _LengthPreview();
  @override
  State<_LengthPreview> createState() => _LengthPreviewState();
}

class _LengthPreviewState extends State<_LengthPreview> {
  String? _selected;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SalonHairLengthOptions(
        options: const [
          KioskOption(name: 'Short'),
          KioskOption(name: 'Medium', surchargeMinor: 1000),
          KioskOption(name: 'Long', surchargeMinor: 2000),
        ],
        basePriceMinor: 3500,
        selectedName: _selected,
        onSelected: (value) => setState(() => _selected = value),
      ),
    ),
  );
}
