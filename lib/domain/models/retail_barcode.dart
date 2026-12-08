import 'universal_kiosk_models.dart';

class RetailBarcode {
  static const maxLength = 64;
  static String normalize(String value) => value.trim();
  static bool isValid(String value) =>
      value.isNotEmpty &&
      value.length <= maxLength &&
      RegExp(r'^[!-~]+$').hasMatch(value);
}

enum BarcodeLookupStatus { matched, invalid, notFound, ambiguous, unavailable }

class BarcodeLookupResult {
  const BarcodeLookupResult(
    this.status, {
    this.product,
    this.addedToCart = false,
  });
  final BarcodeLookupStatus status;
  final UniversalProduct? product;
  final bool addedToCart;

  String? get error => switch (status) {
    BarcodeLookupStatus.matched => null,
    BarcodeLookupStatus.invalid =>
      'Enter a barcode of 1–64 characters without spaces.',
    BarcodeLookupStatus.notFound =>
      'Item not recognised. Try scanning again or ask a staff member for help.',
    BarcodeLookupStatus.ambiguous =>
      'This barcode belongs to more than one item. Please ask staff to correct the catalog.',
    BarcodeLookupStatus.unavailable =>
      'Scanning is only available on the Retail scan-items screen.',
  };
}
