import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';

import '../../core/universal_brand.dart';

class StaffPinPrompt extends StatefulWidget {
  const StaffPinPrompt({
    super.key,
    required this.onSubmit,
    required this.onCancel,
    this.busy = false,
    this.error,
    this.returnToMainPage = false,
  });
  final Future<void> Function(String pin) onSubmit;
  final VoidCallback onCancel;
  final bool busy;
  final String? error;
  final bool returnToMainPage;

  @override
  State<StaffPinPrompt> createState() => _StaffPinPromptState();
}

class _StaffPinPromptState extends State<StaffPinPrompt> {
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await widget.onSubmit(_pin.text);
    if (mounted) _pin.clear();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Staff access'),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.returnToMainPage
                  ? 'Enter the six-digit staff PIN to return to the device home page.'
                  : 'Enter the six-digit staff PIN to open Staff Settings.',
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('staffPinField'),
              controller: _pin,
              style: UniversalType.input,
              obscureText: true,
              autofocus: true,
              enableSuggestions: false,
              autocorrect: false,
              enabled: !widget.busy,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(labelText: 'Staff PIN'),
              onSubmitted: widget.busy ? null : (_) => _submit(),
            ),
            if (widget.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  widget.error!,
                  key: const Key('staffPinError'),
                  style: const TextStyle(color: UniversalColors.validation),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      SecondaryActionButton(label: 'Cancel', onPressed: widget.onCancel),
      PrimaryActionButton(
        key: const Key('unlockStaffButton'),
        label: widget.busy ? 'Checking…' : 'Unlock',
        icon: Icons.lock_open_outlined,
        onPressed: widget.busy ? null : _submit,
      ),
    ],
  );
}

@Preview(
  name: 'Staff PIN prompt',
  group: 'MYSZTECH staff access',
  size: Size(390, 844),
)
Widget staffPinPromptPreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: Scaffold(
    body: StaffPinPrompt(onSubmit: (_) async {}, onCancel: () {}),
  ),
);
