import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';

import '../../../domain/models/retail_barcode.dart';
import '../../../domain/models/retail_demo_items.dart';
import '../../../domain/models/universal_kiosk_models.dart';
import '../../core/money.dart';
import '../../core/universal_brand.dart';
import 'retail_barcode_dialog.dart';
import 'retail_sample_labels.dart';

// The scanner is a keyboard. Capture it only while this checkout workspace is
// mounted, never globally on staff/PIN/payment routes or inside manual entry.
class RetailSelfCheckout extends StatefulWidget {
  const RetailSelfCheckout({
    super.key,
    required this.lines,
    required this.totalMinor,
    required this.onScan,
    required this.lookup,
    required this.onQuantity,
    required this.onRemove,
    required this.onEdit,
    required this.onCheckout,
    this.includesCharges = false,
    this.demoActive = false,
    this.onStartDemo,
    this.paperBagSelected = false,
    this.onPaperBagChanged,
  });
  final List<CartLine> lines;
  final int totalMinor;
  final BarcodeLookupResult Function(String) onScan;
  final BarcodeLookupResult Function(String) lookup;
  final void Function(CartLine, int) onQuantity;
  final ValueChanged<CartLine> onRemove;
  final ValueChanged<CartLine> onEdit;
  final VoidCallback onCheckout;
  final bool includesCharges;
  final bool demoActive;
  final bool Function()? onStartDemo;
  final bool paperBagSelected;
  final ValueChanged<bool>? onPaperBagChanged;

  @override
  State<RetailSelfCheckout> createState() => _RetailSelfCheckoutState();
}

class _RetailSelfCheckoutState extends State<RetailSelfCheckout> {
  final _scannerFocus = FocusNode(debugLabel: 'Retail scan station');
  String _buffer = '';
  bool _overflow = false;
  bool _manualOpen = false;
  String? _feedback;
  bool _error = false;

  @override
  void dispose() {
    _scannerFocus.dispose();
    super.dispose();
  }

  BarcodeLookupResult _accept(String code) {
    final result = widget.onScan(code);
    if (mounted) {
      setState(() {
        _error = result.status != BarcodeLookupStatus.matched;
        _feedback = result.addedToCart
            ? '${result.product!.name} added. Scan your next item.'
            : result.error;
      });
    }
    return result;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (_manualOpen) return KeyEventResult.ignored;
    final enter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    final tabSuffix =
        event.logicalKey == LogicalKeyboardKey.tab && _buffer.isNotEmpty;
    if (enter || tabSuffix) {
      if (event is KeyDownEvent && (_buffer.isNotEmpty || _overflow)) {
        final code = _overflow ? '!' * (RetailBarcode.maxLength + 1) : _buffer;
        _buffer = '';
        _overflow = false;
        _accept(code);
        return KeyEventResult.handled;
      }
      // A held Enter must not count as repeated scans.
      return event is KeyRepeatEvent
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace &&
        _buffer.isNotEmpty) {
      _buffer = _buffer.substring(0, _buffer.length - 1);
      return KeyEventResult.handled;
    }
    final character = event.character;
    if (character == null ||
        character.isEmpty ||
        character.codeUnits.any((c) => c < 32)) {
      return KeyEventResult.ignored;
    }
    _scannerFocus.requestFocus();
    if (_buffer.length + character.length > RetailBarcode.maxLength) {
      _overflow = true;
    } else {
      _buffer += character;
    }
    return KeyEventResult.handled;
  }

  Future<void> _manual() async {
    _buffer = '';
    _overflow = false;
    _manualOpen = true;
    final code = await showDialog<String>(
      context: context,
      barrierColor: UniversalColors.dialogBarrier,
      builder: (_) =>
          RetailBarcodeDialog(lookup: widget.lookup, manualEntry: true),
    );
    if (!mounted) return;
    _manualOpen = false;
    if (code != null) _accept(code);
    if (mounted) _scannerFocus.requestFocus();
  }

  Future<void> _demo() async {
    _buffer = '';
    _overflow = false;
    _manualOpen = true;
    await showDialog<void>(
      context: context,
      barrierColor: UniversalColors.dialogBarrier,
      builder: (_) => RetailDemoItemsDialog(
        alreadyActive: widget.demoActive,
        onAddSample: (item) {
          if (widget.onStartDemo?.call() != true) return false;
          return _accept(item.barcode!).addedToCart;
        },
      ),
    );
    if (!mounted) return;
    _manualOpen = false;
    if (mounted) _scannerFocus.requestFocus();
  }

  void _adjust(VoidCallback action) {
    _buffer = '';
    _overflow = false;
    setState(() => _feedback = null);
    action();
    _scannerFocus.requestFocus();
  }

  Widget _scanner() => Container(
    key: const Key('retailScanPrompt'),
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [UniversalColors.retailSurface, Colors.white],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: UniversalColors.line),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'SELF-CHECKOUT',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                      color: UniversalColors.orangeDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Scan your items',
                    style: UniversalType.heading.copyWith(
                      fontSize: 30,
                      letterSpacing: -.8,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.qr_code_scanner,
                size: 36,
                color: UniversalColors.orangeDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          'Scan each barcode, then check your items below.',
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: UniversalColors.muted,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SecondaryActionButton(
              key: const Key('enterRetailBarcodeButton'),
              label: 'Enter code manually',
              icon: Icons.keyboard_outlined,
              onPressed: _manual,
            ),
            if (widget.onStartDemo != null)
              SecondaryActionButton(
                key: const Key('tryRetailDemoItemsButton'),
                label: 'Sample items',
                icon: Icons.inventory_2_outlined,
                onPressed: widget.demoActive || widget.lines.isEmpty
                    ? _demo
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 14),
        const Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline,
              color: UniversalColors.success,
              size: 16,
            ),
            Text('Scan mode active', style: UniversalType.metadata),
          ],
        ),
        if (widget.demoActive) ...[
          const SizedBox(height: 6),
          const Text(
            'Clothing samples active · Add more from Sample items or scan a printed label.',
            key: Key('retailDemoStatus'),
            style: UniversalType.metadata,
          ),
        ],
        if (_feedback != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              _feedback!,
              key: const Key('retailScanFeedback'),
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: _error
                    ? UniversalColors.validation
                    : UniversalColors.success,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _line(CartLine line, int index) => Container(
    key: ValueKey('retailBasketLine-$index'),
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: UniversalColors.line),
      boxShadow: const [
        BoxShadow(
          color: UniversalColors.shadow,
          blurRadius: 16,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RetailItemPhoto(
                product: line.product,
                size: constraints.maxWidth < 330 ? 78 : 104,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.product.name,
                      style: UniversalType.sectionHeading.copyWith(
                        fontSize: 17,
                        height: 1.25,
                        letterSpacing: -.25,
                        fontWeight: FontWeight.w600,
                        fontVariations: const [FontVariation('wght', 650)],
                      ),
                    ),
                    if (line.product.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        line.product.description,
                        style: UniversalType.metadata.copyWith(height: 1.5),
                      ),
                    ],
                    if (line.details.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(line.details, style: UniversalType.metadata),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      formatMoney(line.totalMinor),
                      style: UniversalType.price,
                    ),
                    if (line.quantity > 1)
                      Text(
                        '${formatMoney(line.product.priceMinor + line.extrasPerUnitMinor)} each',
                        style: UniversalType.metadata,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: UniversalColors.canvas,
                border: Border.all(color: UniversalColors.line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('retailMinus-$index'),
                    tooltip: 'Reduce quantity of ${line.product.name}',
                    onPressed: () => _adjust(
                      () => widget.onQuantity(line, line.quantity - 1),
                    ),
                    icon: const Icon(Icons.remove, size: 18),
                  ),
                  Text('${line.quantity}', style: UniversalType.button),
                  IconButton(
                    key: ValueKey('retailPlus-$index'),
                    tooltip: 'Increase quantity of ${line.product.name}',
                    onPressed: () => _adjust(
                      () => widget.onQuantity(line, line.quantity + 1),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                  ),
                ],
              ),
            ),
            if (line.product.variants.isNotEmpty ||
                line.product.addOns.isNotEmpty ||
                line.remark.isNotEmpty)
              TextButton(
                onPressed: () => widget.onEdit(line),
                child: const Text('Edit item'),
              ),
            TextButton.icon(
              key: ValueKey('retailRemove-$index'),
              onPressed: () => _adjust(() => widget.onRemove(line)),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Remove'),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _paperBag() => Container(
    key: const Key('retailPaperBagOption'),
    margin: const EdgeInsets.only(top: 4, bottom: 18),
    decoration: BoxDecoration(
      color: widget.paperBagSelected
          ? UniversalColors.orangeSoft
          : UniversalColors.retailSurface,
      border: Border.all(
        color: widget.paperBagSelected
            ? UniversalColors.selectedBorder
            : UniversalColors.line,
      ),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: CheckboxListTile(
        key: const Key('retailPaperBagCheckbox'),
        value: widget.paperBagSelected,
        onChanged: (value) =>
            _adjust(() => widget.onPaperBagChanged?.call(value ?? false)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        secondary: const Icon(
          Icons.shopping_bag_outlined,
          color: UniversalColors.retailIcon,
          size: 30,
        ),
        title: Text('Need a paper bag?', style: UniversalType.button),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '1 bag · ${formatMoney(retailPaperBag.priceMinor)} · Optional demo charge',
            style: UniversalType.metadata.copyWith(height: 1.4),
          ),
        ),
      ),
    ),
  );

  List<Widget> _basketSlivers() => [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          'Your basket',
          style: UniversalType.heading.copyWith(fontSize: 26),
        ),
      ),
    ),
    if (widget.lines.isEmpty)
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Column(
            children: [
              Icon(
                Icons.shopping_bag_outlined,
                size: 56,
                color: UniversalColors.muted,
              ),
              SizedBox(height: 16),
              Text(
                'Your basket is empty',
                style: UniversalType.sectionHeading,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8),
              Text(
                'Your scanned items will appear here.',
                style: UniversalType.metadata,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      )
    else
      SliverList.builder(
        itemCount: widget.lines.length,
        itemBuilder: (_, index) => _line(widget.lines[index], index),
      ),
    if (widget.lines.isNotEmpty && widget.onPaperBagChanged != null)
      SliverToBoxAdapter(child: _paperBag()),
  ];

  Widget _footer() {
    final count = widget.lines.fold(0, (sum, line) => sum + line.quantity);
    return Container(
      key: const Key('retailCheckoutDock'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: UniversalColors.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 8,
            children: [
              Text(
                '$count ${count == 1 ? 'item' : 'items'}${widget.paperBagSelected ? ' + 1 bag' : ''}',
                style: UniversalType.button,
              ),
              Text(
                'Total  ${formatMoney(widget.totalMinor)}',
                key: const Key('retailBasketTotal'),
                style: UniversalType.sectionHeading,
              ),
            ],
          ),
          if (widget.includesCharges) ...[
            const SizedBox(height: 6),
            const Text(
              'Includes configured demo charges. Review the breakdown before continuing.',
              style: UniversalType.metadata,
            ),
          ],
          const SizedBox(height: 16),
          PrimaryActionButton(
            key: const Key('retailReviewCheckoutButton'),
            label: 'Review & checkout',
            kiosk: true,
            expanded: true,
            icon: Icons.arrow_forward,
            iconAtEnd: true,
            onPressed: widget.lines.isEmpty ? null : widget.onCheckout,
          ),
          const SizedBox(height: 10),
          Text(
            widget.demoActive
                ? 'Practice checkout · Sample items only'
                : 'Demo checkout · Card, QR or counter',
            style: UniversalType.metadata,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    key: const Key('retailScannerCapture'),
    focusNode: _scannerFocus,
    autofocus: true,
    onKeyEvent: _key,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final pinFooter = constraints.maxHeight >= 500 && scale <= 1.5;
        final wide =
            constraints.maxWidth >= 900 &&
            constraints.maxHeight >= 500 &&
            scale <= 1.4;
        final basket = CustomScrollView(
          key: const Key('retailBasketScroll'),
          slivers: [
            if (!wide)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: _scanner(),
                ),
              ),
            ..._basketSlivers(),
            if (!pinFooter) SliverToBoxAdapter(child: _footer()),
          ],
        );
        return Column(
          children: [
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: SingleChildScrollView(child: _scanner()),
                        ),
                        const SizedBox(width: 24),
                        Expanded(flex: 6, child: basket),
                      ],
                    )
                  : basket,
            ),
            if (pinFooter) ...[const SizedBox(height: 16), _footer()],
          ],
        );
      },
    ),
  );
}

@Preview(
  name: 'Retail scan-first checkout',
  group: 'Retail',
  size: Size(768, 1100),
)
@Preview(
  name: 'Retail checkout landscape',
  group: 'Retail',
  size: Size(1280, 800),
)
Widget retailSelfCheckoutPreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: RetailSelfCheckout(
        lines: const [],
        totalMinor: 0,
        onStartDemo: () => true,
        onScan: (_) => const BarcodeLookupResult(BarcodeLookupStatus.notFound),
        lookup: (_) => const BarcodeLookupResult(BarcodeLookupStatus.notFound),
        onQuantity: (_, _) {},
        onRemove: (_) {},
        onEdit: (_) {},
        onCheckout: () {},
      ),
    ),
  ),
);
