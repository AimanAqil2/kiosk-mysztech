import 'universal_kiosk_models.dart';

class SalonReference {
  const SalonReference(this.asset, this.index, this.label, {this.rows = 2});
  final String asset;
  final int index;
  final String label;
  final int rows;
  static const columns = 3;
  int get column => index % columns;
  int get row => index ~/ columns;

  static const women = 'assets/images/salon-women-reference.png';
  static const barber = 'assets/images/salon-barber-reference.png';
  static const treatments = 'assets/images/salon-treatments-reference.png';
  static const lengths = 'assets/images/salon-length-reference.png';

  static const styles = <String, SalonReference>{
    'mens-style': SalonReference(barber, 0, "Men's Hairstyle"),
    'womens-style': SalonReference(women, 5, "Women's Hairstyle"),
    'wolf-cut': SalonReference(women, 0, 'Wolf Cut'),
    'butterfly-cut': SalonReference(women, 1, 'Butterfly Cut'),
    'bob-cut': SalonReference(women, 2, 'Bob Cut'),
    'layered-cut': SalonReference(women, 3, 'Layered Cut'),
    'pixie-cut': SalonReference(women, 4, 'Pixie Cut'),
    'low-fade': SalonReference(barber, 0, 'Low Fade'),
    'mid-fade': SalonReference(barber, 1, 'Mid Fade'),
    'skin-fade': SalonReference(barber, 2, 'Skin Fade'),
    'mullet': SalonReference(barber, 3, 'Modern Mullet'),
    'burst-fade': SalonReference(barber, 4, 'Burst Fade'),
    'taper-fade': SalonReference(barber, 5, 'Taper Fade'),
    'keratin-smoothing': SalonReference(treatments, 0, 'Keratin Smoothing'),
    'express-keratin': SalonReference(treatments, 0, 'Express Keratin'),
    'wash-blow': SalonReference(treatments, 1, 'Wash & Blow-dry'),
    'deep-conditioning': SalonReference(treatments, 2, 'Deep Conditioning'),
    'repair-treatment': SalonReference(treatments, 2, 'Repair Treatment'),
    'scalp-cleanse': SalonReference(treatments, 3, 'Scalp Cleanse'),
    'scalp-massage': SalonReference(treatments, 3, 'Scalp Massage'),
    'soft-wave': SalonReference(treatments, 4, 'Soft Wave Perm'),
    'curl-perm': SalonReference(treatments, 4, 'Curl Perm'),
    'smooth-blow': SalonReference(treatments, 0, 'Smooth Blowout'),
    'occasion-updo': SalonReference(treatments, 5, 'Occasion Updo'),
  };

  static SalonReference? forProduct(UniversalProduct product) {
    final reference = styles[product.id];
    return product.mode == BusinessMode.services &&
            product.imageAsset == reference?.asset
        ? reference
        : null;
  }

  static SalonReference? forLength(String name) {
    final index = const [
      'short',
      'medium',
      'long',
    ].indexOf(name.trim().toLowerCase());
    return index < 0 ? null : SalonReference(lengths, index, name, rows: 1);
  }
}
