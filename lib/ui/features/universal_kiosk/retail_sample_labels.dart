import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

import '../../../domain/models/retail_demo_items.dart';
import '../../../domain/models/universal_kiosk_models.dart';
import '../../core/money.dart';
import '../../core/universal_brand.dart';

class RetailItemPhoto extends StatelessWidget {
  const RetailItemPhoto({super.key, required this.product, this.size = 104});

  final UniversalProduct product;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Container(
      width: size,
      height: size * 1.12,
      color: UniversalColors.retailSurface,
      child: product.imageAsset == null
          ? const Icon(
              Icons.shopping_bag_outlined,
              color: UniversalColors.retailIcon,
              size: 32,
            )
          : Image.asset(
              product.imageAsset!,
              key: ValueKey('retailPhoto-${product.id}'),
              semanticLabel: product.name,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.shopping_bag_outlined),
            ),
    ),
  );
}

class RetailDemoItemsDialog extends StatefulWidget {
  const RetailDemoItemsDialog({
    super.key,
    this.alreadyActive = false,
    required this.onAddSample,
  });

  final bool alreadyActive;
  final bool Function(UniversalProduct item) onAddSample;

  @override
  State<RetailDemoItemsDialog> createState() => _RetailDemoItemsDialogState();
}

class _RetailDemoItemsDialogState extends State<RetailDemoItemsDialog> {
  final Map<String, int> _addedQuantities = {};
  String? _error;

  void _add(UniversalProduct item) {
    final added = widget.onAddSample(item);
    if (!mounted) return;
    setState(() {
      if (added) {
        _addedQuantities.update(
          item.id,
          (quantity) => quantity + 1,
          ifAbsent: () => 1,
        );
        _error = null;
      } else {
        _error =
            'This sample cannot be added while another retail basket is active.';
      }
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('retailDemoItemsDialog'),
    insetPadding: const EdgeInsets.all(20),
    title: const Text('Clothing sample items'),
    content: SizedBox(
      width: 500,
      child: SingleChildScrollView(
        key: const Key('retailSampleLabelsScroll'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.alreadyActive
                  ? 'Choose another sample below. It will be added directly to your basket.'
                  : 'Choose a sample below to add it directly to your basket. No scanner is required for these demo items.',
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('retailSampleAddError'),
                style: const TextStyle(
                  color: UniversalColors.validation,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            for (final item in retailDemoItems)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: UniversalColors.line),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: RetailItemPhoto(product: item, size: 124)),
                    const SizedBox(height: 12),
                    Text(
                      item.name,
                      style: UniversalType.sectionHeading.copyWith(
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(item.description, style: UniversalType.metadata),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'SKU ${item.barcode}',
                            style: UniversalType.metadata,
                          ),
                        ),
                        Text(
                          formatMoney(item.priceMinor),
                          style: UniversalType.price,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: ValueKey('addRetailSample-${item.id}'),
                      onPressed: () => _add(item),
                      icon: const Icon(Icons.add_shopping_cart_outlined),
                      label: Text(
                        (_addedQuantities[item.id] ?? 0) == 0
                            ? 'Add to basket'
                            : 'Add another',
                      ),
                    ),
                    if ((_addedQuantities[item.id] ?? 0) > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Added to basket · Qty ${_addedQuantities[item.id]}',
                        key: ValueKey('retailSampleAdded-${item.id}'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: UniversalColors.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const Text(
              'Internal demo items only. The displayed size, colour, image and price are carried into the basket, checkout and receipt. Saved store products are not changed.',
              style: UniversalType.metadata,
            ),
          ],
        ),
      ),
    ),
    actions: [
      PrimaryActionButton(
        key: const Key('doneRetailSamplePickerButton'),
        label: 'Done',
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

@Preview(name: 'Clothing sample items', group: 'Retail', size: Size(390, 844))
Widget retailDemoItemsPreview() => MaterialApp(
  theme: UniversalTheme.theme,
  home: Scaffold(body: RetailDemoItemsDialog(onAddSample: (_) => true)),
);
