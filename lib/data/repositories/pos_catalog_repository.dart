import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Only the documented, read-only catalogue endpoints are included here.
enum PosCatalogResource {
  items('items', {
    'id',
    'name',
    'category_id',
    'variants_enabled',
    'tracking_enabled',
    'outlet_pricing_enabled',
    'barcode',
    'description',
    'sold_by',
    'unit',
    'sku',
    'price',
    'item_representation_id',
    'inventory_id',
    'updated_at',
  }),
  categories('categories', {'id', 'name', 'color', 'updated_at'}),
  itemOutlet('item-outlet', {'item_id', 'outlet_id', 'updated_at'}),
  itemOutletPrices('item-outlet-prices', {
    'id',
    'item_id',
    'outlet_id',
    'variant_key',
    'selling_price',
    'updated_at',
    'deleted_at',
  }),
  representations('item-representations', {
    'id',
    'use_image',
    'image_path',
    'image_name',
    'download_url',
    'updated_at',
  }),
  itemModifiers('item-modifiers', {
    'item_id',
    'modifier_id',
    'required_num',
    'updated_at',
  }),
  modifiers('modifiers', {'id', 'name', 'updated_at'}),
  modifierOptions('modifier-options', {
    'id',
    'modifier_id',
    'name',
    'price',
    'order_column',
    'updated_at',
  }),
  variantOptions('variant-options', {
    'id',
    'variant_id',
    'sku',
    'barcode',
    'name',
    'price',
    'order_column',
    'updated_at',
  }),
  inventories('inventories', {
    'id',
    'name',
    'current_quantity',
    'is_enabled',
    'updated_at',
  }),
  inventoryOutlet('inventory-outlet', {
    'inventory_id',
    'outlet_id',
    'current_quantity',
    'is_enabled',
    'updated_at',
  }),
  taxes('taxes', {
    'id',
    'name',
    'rate',
    'type',
    'option',
    'is_order_option_checked',
    'updated_at',
  }),
  itemTaxes('item-taxes', {'item_id', 'tax_id', 'updated_at'}),
  categoryTaxes('category-tax', {'category_id', 'tax_id', 'updated_at'}),
  outletTaxes('outlet-tax', {'outlet_id', 'tax_id', 'updated_at'}),
  orderOptionTaxes('order-option-tax', {
    'order_option_id',
    'tax_id',
    'updated_at',
  }),
  orderOptions('order-options', {
    'id',
    'name',
    'outlet_id',
    'order_column',
    'updated_at',
  }),
  tables('tables', {'id', 'name', 'outlet_id', 'updated_at'}),
  paymentTypes('payment-types', {
    'id',
    'name',
    'payment_type_category',
    'auto_rounding',
    'updated_at',
  }),
  outletPaymentTypes('outlet-payment-types', {
    'payment_type_id',
    'outlet_id',
    'updated_at',
  });

  const PosCatalogResource(this.path, this.allowedFields);
  final String path;
  final Set<String> allowedFields;
}

class PosCatalogSnapshot {
  PosCatalogSnapshot({
    required this.scope,
    required this.fetchedAt,
    required this.resources,
  });

  /// An opaque, non-secret tenant/outlet identifier supplied by the caller.
  final String scope;
  final DateTime fetchedAt;
  final Map<String, List<Map<String, dynamic>>> resources;

  Map<String, dynamic> toJson() => {
    'scope': scope,
    'fetchedAt': fetchedAt.toUtc().toIso8601String(),
    'resources': resources,
  };

  factory PosCatalogSnapshot.fromJson(Map<String, dynamic> json) {
    final resourceMap = json['resources'] as Map<String, dynamic>;
    return PosCatalogSnapshot(
      scope: json['scope'] as String,
      fetchedAt: DateTime.parse(json['fetchedAt'] as String),
      resources: resourceMap.map(
        (key, value) => MapEntry(
          key,
          (value as List)
              .map((row) => Map<String, dynamic>.from(row as Map))
              .toList(),
        ),
      ),
    );
  }
}

abstract interface class PosCatalogCache {
  Future<PosCatalogSnapshot?> read(String scope);
  Future<void> write(PosCatalogSnapshot snapshot);
}

/// Fetches a complete snapshot before replacing the cached one. No credentials
/// are stored, and failed requests leave the last snapshot untouched.
class PosCatalogRepository {
  PosCatalogRepository({
    required this.baseUri,
    required this.scope,
    required this.client,
    required this.cache,
    required this.headers,
    this.timeout = const Duration(seconds: 20),
  }) {
    if (baseUri.scheme != 'https' ||
        baseUri.host.isEmpty ||
        baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment ||
        scope.trim().isEmpty) {
      throw ArgumentError(
        'A valid HTTPS base URI and non-empty scope are required.',
      );
    }
  }

  final Uri baseUri;
  final String scope;
  final http.Client client;
  final PosCatalogCache cache;

  /// Supplies short-lived authentication headers; never included in the cache.
  final Future<Map<String, String>> Function() headers;
  final Duration timeout;

  Future<PosCatalogSnapshot?> readCached() => cache.read(scope);

  Future<PosCatalogSnapshot> refresh() async {
    final data = <String, List<Map<String, dynamic>>>{};
    final auth = await headers();
    for (final resource in PosCatalogResource.values) {
      data[resource.name] = await _fetch(resource, auth);
    }
    final snapshot = PosCatalogSnapshot(
      scope: scope,
      fetchedAt: DateTime.now().toUtc(),
      resources: data,
    );
    await cache.write(snapshot);
    return snapshot;
  }

  Future<List<Map<String, dynamic>>> _fetch(
    PosCatalogResource resource,
    Map<String, String> auth,
  ) async {
    final prefix = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';
    final uri = baseUri.replace(path: '${prefix}v2/${resource.path}/list');
    final request = http.Request('GET', uri)..followRedirects = false;
    request.headers.addAll(auth);
    request.headers['Accept'] = 'application/json';
    final streamed = await client.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed).timeout(timeout);
    if (response.statusCode != 200) {
      throw StateError(
        'Catalogue request for ${resource.path} failed (HTTP ${response.statusCode}).',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> ||
        decoded['is_success'] != true ||
        decoded['data'] is! List ||
        decoded['paginator'] is! Map) {
      throw const FormatException('Invalid catalogue response.');
    }
    final paginator = decoded['paginator'] as Map;
    final lastPage = int.tryParse('${paginator['lastPage']}');
    // The supplied reference does not document the page request parameter.
    // Refuse incomplete snapshots until pagination is confirmed.
    if (lastPage == null || lastPage < 1 || lastPage > 1) {
      throw StateError(
        'Catalogue pagination requires confirmation before syncing.',
      );
    }
    return (decoded['data'] as List)
        .map((row) {
          if (row is! Map) {
            throw const FormatException('Invalid catalogue record.');
          }
          final filtered = <String, dynamic>{};
          for (final field in resource.allowedFields) {
            final value = row[field];
            if (value == null ||
                value is String ||
                value is num ||
                value is bool) {
              if (field == 'download_url' && value is String) {
                final imageUri = Uri.tryParse(value);
                // Do not persist potentially sensitive signed URL query strings.
                if (imageUri == null ||
                    imageUri.scheme != 'https' ||
                    imageUri.host.isEmpty ||
                    imageUri.hasQuery ||
                    imageUri.hasFragment ||
                    imageUri.userInfo.isNotEmpty) {
                  continue;
                }
              }
              if (row.containsKey(field)) filtered[field] = value;
            }
          }
          return filtered;
        })
        .toList(growable: false);
  }
}
