import '../../../domain/models/universal_kiosk_models.dart';

// These are visual defaults for the built-in sample menu only. Staff-selected
// images and renamed or custom products always retain their own appearance.
String? foodDemoImage(UniversalProduct product) {
  if (product.mode != BusinessMode.food || product.imageAsset != null) {
    return product.imageAsset;
  }
  const images = <String, (String, String)>{
    'chicken-tenders': ('Chicken Tenders', 'chicken-tenders'),
    'chicken-rice': ('Chicken Rice', 'chicken-rice'),
    'fries': ('French Fries', 'fries'),
    'iced-tea': ('Iced Tea', 'iced-tea'),
    'coffee': ('Iced Latte', 'iced-latte'),
    'brownie': ('Chocolate Brownie', 'brownie'),
    'demo-pizza': ('Cheese Pizza', 'pizza'),
    'demo-pasta': ('Creamy Mushroom Pasta', 'pasta'),
    'demo-breakfast': ('Breakfast Toast', 'breakfast'),
    'demo-ice-cream': ('Vanilla Ice Cream', 'ice-cream'),
  };
  final match = images[product.id];
  if (match == null || product.name != match.$1) return null;
  return 'assets/images/food-demo-${match.$2}.png';
}
