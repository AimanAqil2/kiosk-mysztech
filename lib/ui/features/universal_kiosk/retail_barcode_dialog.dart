import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';

import '../../../domain/models/retail_barcode.dart';
import '../../core/universal_brand.dart';

class RetailBarcodeDialog extends StatefulWidget {
  const RetailBarcodeDialog({
    super.key,
    required this.lookup,
    this.manualEntry = false,
  });
  final BarcodeLookupResult Function(String) lookup;
  final bool manualEntry;

  @override
  State<RetailBarcodeDialog> createState() => _RetailBarcodeDialogState();
}

class _RetailBarcodeDialogState extends State<RetailBarcodeDialog> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _manual = false;
  bool _submitted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _manual = widget.manualEntry;
    _focus.onKeyEvent = (_, event) {
      if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter) {
        if (event is KeyDownEvent) _submit();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    };
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (_submitted) return;
    final result = widget.lookup(_controller.text);
    if (result.status == BarcodeLookupStatus.matched) {
      _submitted = true;
      Navigator.pop(context, RetailBarcode.normalize(_controller.text));
      return;
    }
    setState(() => _error = result.error);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('retailBarcodeDialog'),
    insetPadding: const EdgeInsets.all(20),
    title: Text(widget.manualEntry ? 'Enter item code' : 'Scan barcode'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.barcode_reader,
              size: 44,
              color: UniversalColors.orange,
            ),
            const SizedBox(height: 16),
            Text(
              widget.manualEntry
                  ? 'Type the barcode printed on the item, then tap Find item.'
                  : 'Scan an item using your USB/Bluetooth keyboard-style scanner. Set its suffix to Enter, or tap Find item after scanning.',
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('retailBarcodeField'),
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              style: UniversalType.input,
              keyboardType: _manual ? TextInputType.text : TextInputType.none,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              enableSuggestions: false,
              smartDashesType: SmartDashesType.disabled,
              smartQuotesType: SmartQuotesType.disabled,
              // Retain one excess character so an overlong scan is rejected,
              // never silently matched to a valid 64-character prefix.
              maxLength: RetailBarcode.maxLength + 1,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              decoration: const InputDecoration(
                labelText: 'Barcode',
                hintText: 'Scan or enter the full code',
                counterText: '',
                prefixIcon: Icon(Icons.qr_code_scanner),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const Key('retailBarcodeError'),
                  style: const TextStyle(color: UniversalColors.validation),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (!widget.manualEntry)
              TextButton.icon(
                key: const Key('retailBarcodeManualToggle'),
                onPressed: () {
                  _focus.unfocus();
                  setState(() => _manual = !_manual);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _focus.requestFocus();
                  });
                },
                icon: Icon(
                  _manual ? Icons.barcode_reader : Icons.keyboard_outlined,
                ),
                label: Text(_manual ? 'Use scanner' : 'Type barcode instead'),
              ),
            const Text(
              'A recognised item is added to your basket. If it has size or colour choices, you will be asked to select one.',
              style: UniversalType.metadata,
            ),
          ],
        ),
      ),
    ),
    actions: [
      SecondaryActionButton(
        label: 'Cancel',
        onPressed: () => Navigator.pop(context),
      ),
      PrimaryActionButton(
        key: const Key('findBarcodeItemButton'),
        label: 'Find item',
        icon: Icons.search,
        onPressed: _submit,
      ),
    ],
  );
}

@Preview(name: 'Scanner dialog', group: 'Retail', size: Size(768, 1366))
@Preview(
  name: 'Scanner small display',
  group: 'Retail',
  size: Size(390, 844),
  textScaleFactor: 1.3,
)
Widget retailBarcodePreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: Scaffold(
    body: RetailBarcodeDialog(
      lookup: (_) => const BarcodeLookupResult(BarcodeLookupStatus.notFound),
    ),
  ),
);
