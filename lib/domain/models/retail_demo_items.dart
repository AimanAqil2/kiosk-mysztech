import 'universal_kiosk_models.dart';

// Session-only samples. Never merge these into the operator's saved catalog.
const retailDemoItems = <UniversalProduct>[
  UniversalProduct(
    id: 'practice-hoodie',
    name: 'Everyday Hoodie',
    description: 'Stone / M · Cotton fleece',
    category: 'Clothing samples',
    priceMinor: 7900,
    mode: BusinessMode.retail,
    barcode: '10001001',
    imageAsset: 'assets/images/retail-demo-hoodie.png',
  ),
  UniversalProduct(
    id: 'practice-jeans',
    name: 'Straight-leg Jeans',
    description: 'Mid blue / 32 · Straight fit',
    category: 'Clothing samples',
    priceMinor: 9900,
    mode: BusinessMode.retail,
    barcode: '10002001',
    imageAsset: 'assets/images/retail-demo-jeans.png',
  ),
];

const retailPaperBag = UniversalProduct(
  id: 'checkout-paper-bag',
  name: 'Paper bag',
  description: 'Optional carry bag · Demo price',
  category: 'Packaging',
  priceMinor: 50,
  mode: BusinessMode.retail,
);
