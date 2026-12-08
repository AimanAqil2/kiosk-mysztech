import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import 'universal_brand.dart';

@Preview(
  name: 'Compact kiosk',
  group: 'MYSZTECH style guide',
  size: Size(390, 844),
)
@Preview(
  name: 'Wide kiosk',
  group: 'MYSZTECH style guide',
  size: Size(1280, 800),
)
@Preview(
  name: 'Larger text',
  group: 'MYSZTECH style guide',
  size: Size(631, 900),
  textScaleFactor: 1.5,
)
Widget universalStylePreview() => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: UniversalTheme.theme,
  home: LayoutBuilder(
    builder: (context, constraints) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: constraints.biggest),
      child: const _StylePreview(),
    ),
  ),
);

class _StylePreview extends StatefulWidget {
  const _StylePreview();

  @override
  State<_StylePreview> createState() => _StylePreviewState();
}

class _StylePreviewState extends State<_StylePreview> {
  bool _large = false;
  bool _enabled = true;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(UniversalLayout.of(context).pageInset),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeading(
                  title: 'Kiosk style guide',
                  subtitle: 'Shared typography, controls and states.',
                ),
                const SizedBox(height: 24),
                const Text(
                  'Customize your selection',
                  style: UniversalType.sectionHeading,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Body copy uses Inter with dark text and neutral surfaces.',
                ),
                const SizedBox(height: 16),
                const TextField(
                  style: UniversalType.input,
                  decoration: InputDecoration(
                    labelText: 'Remarks',
                    hintText: 'Add a note',
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Regular'),
                      selected: !_large,
                      onSelected: (_) => setState(() => _large = false),
                    ),
                    ChoiceChip(
                      label: const Text('Large'),
                      selected: _large,
                      onSelected: (_) => setState(() => _large = true),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('RM 15.90', style: UniversalType.price),
                const Text('30 min', style: UniversalType.metadata),
                const SizedBox(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable primary action'),
                  value: _enabled,
                  onChanged: (enabled) => setState(() => _enabled = enabled),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SecondaryActionButton(
                      label: 'Back',
                      icon: Icons.arrow_back,
                      onPressed: () {},
                    ),
                    PrimaryActionButton(
                      label: 'Continue',
                      onPressed: _enabled ? () {} : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
