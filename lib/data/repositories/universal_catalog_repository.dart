import '../../domain/models/universal_kiosk_models.dart';
import '../../domain/models/salon_reference.dart';

abstract interface class UniversalCatalogRepository {
  Future<List<UniversalProduct>> getProducts(BusinessMode mode);
}

class LocalUniversalCatalogRepository implements UniversalCatalogRepository {
  const LocalUniversalCatalogRepository();
  @override
  Future<List<UniversalProduct>> getProducts(BusinessMode mode) async =>
      mode == BusinessMode.services
      ? salonServices
      : mode == BusinessMode.retail
      ? [
          for (final item in _catalogs[mode]!)
            item.copyWith(barcode: retailDemoBarcodes[item.id]),
        ]
      : _catalogs[mode]!;

  // Local demonstration codes, not registered manufacturer GTINs. Real items
  // must be assigned the barcode printed on their packaging by staff.
  static const retailDemoBarcodes = {
    'tee': 'MYSZ-TEE-001',
    'hoodie': 'MYSZ-HOODIE-001',
    'jacket': 'MYSZ-JACKET-001',
    'cap': 'MYSZ-CAP-001',
    'tote': 'MYSZ-TOTE-001',
    'pouch': 'MYSZ-POUCH-001',
    'tumbler': 'MYSZ-TUMBLER-001',
    'card': 'MYSZ-CARD-001',
  };

  static final salonServices = List<UniversalProduct>.unmodifiable([
    for (final item in salonDemoV1)
      item.copyWith(imageAsset: SalonReference.styles[item.id]?.asset),
    ..._additionalSalonServices,
  ]);

  static const _hairLengths = [
    KioskOption(name: 'Short'),
    KioskOption(name: 'Medium', surchargeMinor: 1000),
    KioskOption(name: 'Long', surchargeMinor: 2000),
  ];
  static const _treatmentLengths = [
    KioskOption(name: 'Short'),
    KioskOption(name: 'Medium', surchargeMinor: 2000),
    KioskOption(name: 'Long', surchargeMinor: 4000),
  ];
  static const _keratinLengths = [
    KioskOption(name: 'Short'),
    KioskOption(name: 'Medium', surchargeMinor: 5000),
    KioskOption(name: 'Long', surchargeMinor: 10000),
  ];
  static const _additionalSalonServices = <UniversalProduct>[
    UniversalProduct(
      id: 'wolf-cut',
      name: 'Wolf Cut',
      description: 'Choppy layers with a textured, shaggy finish. Demo prices.',
      category: 'Hairstyle',
      priceMinor: 4500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.women,
      variants: _hairLengths,
    ),
    UniversalProduct(
      id: 'butterfly-cut',
      name: 'Butterfly Cut',
      description: 'Face-framing layers and a feathered finish. Demo prices.',
      category: 'Hairstyle',
      priceMinor: 4500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.women,
      variants: _hairLengths,
    ),
    UniversalProduct(
      id: 'bob-cut',
      name: 'Bob Cut',
      description:
          'A clean bob shape tailored to your preference. Demo prices.',
      category: 'Hairstyle',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.women,
      variants: _hairLengths,
    ),
    UniversalProduct(
      id: 'layered-cut',
      name: 'Layered Cut',
      description: 'Graduated layers for shape and movement. Demo prices.',
      category: 'Hairstyle',
      priceMinor: 4000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.women,
      variants: _hairLengths,
    ),
    UniversalProduct(
      id: 'pixie-cut',
      name: 'Pixie Cut',
      description: 'A short, shaped cut with a textured finish. Demo price.',
      category: 'Hairstyle',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.women,
    ),
    UniversalProduct(
      id: 'mullet',
      name: 'Modern Mullet',
      description: 'Shorter sides with length kept at the back. Demo price.',
      category: 'Fade',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.barber,
    ),
    UniversalProduct(
      id: 'burst-fade',
      name: 'Burst Fade',
      description:
          'A curved fade around the ear with texture above. Demo price.',
      category: 'Fade',
      priceMinor: 4000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.barber,
    ),
    UniversalProduct(
      id: 'taper-fade',
      name: 'Taper Fade',
      description: 'A gradual taper at the temples and neckline. Demo price.',
      category: 'Fade',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.barber,
    ),
    UniversalProduct(
      id: 'keratin-smoothing',
      name: 'Keratin Smoothing',
      description:
          'Smoothing service; confirm suitability with the stylist. Demo prices.',
      category: 'Keratin',
      priceMinor: 15000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _keratinLengths,
    ),
    UniversalProduct(
      id: 'express-keratin',
      name: 'Express Keratin',
      description:
          'A lighter smoothing service. Demo prices; discuss suitability at the counter.',
      category: 'Keratin',
      priceMinor: 9000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _treatmentLengths,
    ),
    UniversalProduct(
      id: 'wash-blow',
      name: 'Wash & Blow-dry',
      description: 'Wash, condition and blow-dry. Demo prices.',
      category: 'Wash & Treatment',
      priceMinor: 2500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _hairLengths,
    ),
    UniversalProduct(
      id: 'deep-conditioning',
      name: 'Deep Conditioning',
      description: 'Conditioning treatment and a gentle finish. Demo prices.',
      category: 'Wash & Treatment',
      priceMinor: 5000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _treatmentLengths,
    ),
    UniversalProduct(
      id: 'repair-treatment',
      name: 'Repair Treatment',
      description:
          'A conditioning care service for dry-feeling hair. Demo prices.',
      category: 'Wash & Treatment',
      priceMinor: 7000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _treatmentLengths,
    ),
    UniversalProduct(
      id: 'scalp-cleanse',
      name: 'Scalp Cleanse',
      description:
          'Salon cleansing care for the scalp. Not a medical treatment. Demo price.',
      category: 'Scalp Care',
      priceMinor: 4500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
    ),
    UniversalProduct(
      id: 'scalp-massage',
      name: 'Scalp Massage',
      description: 'Gentle scalp massage and a refreshing finish. Demo price.',
      category: 'Scalp Care',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
    ),
    UniversalProduct(
      id: 'soft-wave',
      name: 'Soft Wave Perm',
      description:
          'A soft-wave texture service; confirm suitability with the stylist. Demo prices.',
      category: 'Perm & Texture',
      priceMinor: 12000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _treatmentLengths,
    ),
    UniversalProduct(
      id: 'curl-perm',
      name: 'Curl Perm',
      description: 'A curl-focused texture service. Demo prices.',
      category: 'Perm & Texture',
      priceMinor: 14000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _treatmentLengths,
    ),
    UniversalProduct(
      id: 'smooth-blow',
      name: 'Smooth Blowout',
      description:
          'A smooth styling finish without a chemical smoothing service. Demo prices.',
      category: 'Styling',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
      variants: _hairLengths,
    ),
    UniversalProduct(
      id: 'occasion-updo',
      name: 'Occasion Updo',
      description: 'Pinned styling for a special occasion. Demo price.',
      category: 'Styling',
      priceMinor: 7000,
      mode: BusinessMode.services,
      imageAsset: SalonReference.treatments,
    ),
  ];

  static const salonDemoV1 = <UniversalProduct>[
    UniversalProduct(
      id: 'mens-style',
      name: "Men's Hairstyle",
      description: 'A tailored cut and finish. Demo price.',
      category: 'Hairstyle',
      priceMinor: 2500,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-09.webp',
    ),
    UniversalProduct(
      id: 'womens-style',
      name: "Women's Hairstyle",
      description: 'Cut and finish, priced by hair length. Demo prices.',
      category: 'Hairstyle',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-09.webp',
      variants: [
        KioskOption(name: 'Short'),
        KioskOption(name: 'Medium', surchargeMinor: 1000),
        KioskOption(name: 'Long', surchargeMinor: 2000),
      ],
      addOns: [KioskOption(name: 'Wash & blow-dry', surchargeMinor: 1500)],
    ),
    UniversalProduct(
      id: 'low-fade',
      name: 'Low Fade',
      description: 'A subtle fade around the lower sides. Demo price.',
      category: 'Fade',
      priceMinor: 3000,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-09.webp',
    ),
    UniversalProduct(
      id: 'mid-fade',
      name: 'Mid Fade',
      description: 'A balanced fade through the sides. Demo price.',
      category: 'Fade',
      priceMinor: 3500,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-09.webp',
    ),
    UniversalProduct(
      id: 'skin-fade',
      name: 'Skin Fade',
      description: 'A clean, close fade and finish. Demo price.',
      category: 'Fade',
      priceMinor: 4000,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-09.webp',
    ),
    UniversalProduct(
      id: 'womens-colour',
      name: "Women's Hair Colour",
      description: 'All-over colour, priced by hair length. Demo prices.',
      category: 'Colour',
      priceMinor: 9000,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-10.webp',
      variants: [
        KioskOption(name: 'Short'),
        KioskOption(name: 'Medium', surchargeMinor: 2000),
        KioskOption(name: 'Long', surchargeMinor: 3500),
      ],
    ),
    UniversalProduct(
      id: 'mens-colour',
      name: "Men's Hair Colour",
      description: 'All-over colour and finish. Demo price.',
      category: 'Colour',
      priceMinor: 6000,
      mode: BusinessMode.services,
      imageAsset: 'assets/images/catalog-10.webp',
    ),
  ];

  static List<UniversalProduct> get legacyServiceDemo =>
      _catalogs[BusinessMode.services]!;

  // The original food demo had ten items. Only expand that exact catalog;
  // customized menus must remain entirely under staff control.
  static bool isUntouchedOriginalFoodDemo(List<UniversalProduct> products) =>
      _matchesProducts(
        products,
        _catalogs[BusinessMode.food]!.take(10).toList(),
      );

  static bool isUntouchedLegacyServices(List<UniversalProduct> products) {
    return _matchesProducts(products, _catalogs[BusinessMode.services]!);
  }

  static bool isUntouchedSalonV1(List<UniversalProduct> products) =>
      _matchesProducts(products, salonDemoV1);

  static bool _matchesProducts(
    List<UniversalProduct> products,
    List<UniversalProduct> legacy,
  ) {
    bool optionsMatch(List<KioskOption> a, List<KioskOption> b) =>
        a.length == b.length &&
        Iterable<int>.generate(a.length).every(
          (i) =>
              a[i].name == b[i].name &&
              a[i].surchargeMinor == b[i].surchargeMinor,
        );
    return products.length == legacy.length &&
        Iterable<int>.generate(products.length).every((i) {
          final a = products[i];
          final b = legacy[i];
          return a.id == b.id &&
              a.name == b.name &&
              a.description == b.description &&
              a.category == b.category &&
              a.priceMinor == b.priceMinor &&
              a.durationMinutes == b.durationMinutes &&
              a.imageAsset == b.imageAsset &&
              optionsMatch(a.variants, b.variants) &&
              optionsMatch(a.addOns, b.addOns);
        });
  }

  static const _catalogs = <BusinessMode, List<UniversalProduct>>{
    BusinessMode.food: [
      UniversalProduct(
        id: 'chicken-burger',
        name: 'Crispy Chicken Burger',
        description:
            'Crispy chicken, lettuce and house sauce on a brioche bun.',
        category: 'Burgers',
        priceMinor: 1590,
        mode: BusinessMode.food,
        imageAsset: 'assets/images/catalog-01.webp',
        variants: [
          KioskOption(name: 'Regular', surchargeMinor: 0),
          KioskOption(name: 'Large', surchargeMinor: 400),
        ],
        addOns: [
          KioskOption(name: 'Extra cheese', surchargeMinor: 200),
          KioskOption(name: 'Extra chicken patty', surchargeMinor: 500),
          KioskOption(name: 'Extra sauce', surchargeMinor: 100),
        ],
      ),
      UniversalProduct(
        id: 'beef-burger',
        name: 'Classic Cheeseburger',
        description: 'Griddled beef, cheese and pickles on a brioche bun.',
        category: 'Burgers',
        priceMinor: 1690,
        mode: BusinessMode.food,
        imageAsset: 'assets/images/catalog-02.webp',
        variants: [
          KioskOption(name: 'Regular', surchargeMinor: 0),
          KioskOption(name: 'Double', surchargeMinor: 500),
        ],
        addOns: [KioskOption(name: 'Extra cheese', surchargeMinor: 200)],
      ),
      UniversalProduct(
        id: 'fish-burger',
        name: 'Crispy Fish Burger',
        description: 'Crispy fish fillet, lettuce and tartar sauce.',
        category: 'Burgers',
        priceMinor: 1590,
        mode: BusinessMode.food,
        imageAsset: 'assets/images/catalog-03.webp',
        addOns: [KioskOption(name: 'Extra sauce', surchargeMinor: 100)],
      ),
      UniversalProduct(
        id: 'cheese-burger',
        name: 'Double Cheeseburger',
        description:
            'Two layers of cheese with a grilled beef patty and pickles.',
        category: 'Burgers',
        priceMinor: 2090,
        mode: BusinessMode.food,
        imageAsset: 'assets/images/catalog-04.webp',
        variants: [
          KioskOption(name: 'Regular', surchargeMinor: 0),
          KioskOption(name: 'Double', surchargeMinor: 400),
        ],
      ),
      UniversalProduct(
        id: 'chicken-tenders',
        name: 'Chicken Tenders',
        description: 'Three crispy tenders with a side of house sauce.',
        category: 'Chicken',
        priceMinor: 1100,
        mode: BusinessMode.food,
        addOns: [KioskOption(name: 'Extra sauce', surchargeMinor: 100)],
      ),
      UniversalProduct(
        id: 'chicken-rice',
        name: 'Chicken Rice',
        description: 'Fragrant rice served with roasted chicken and cucumber.',
        category: 'Rice',
        priceMinor: 1250,
        mode: BusinessMode.food,
      ),
      UniversalProduct(
        id: 'fries',
        name: 'French Fries',
        description: 'Golden fries with a light sprinkle of sea salt.',
        category: 'Sides',
        priceMinor: 600,
        mode: BusinessMode.food,
        variants: [
          KioskOption(name: 'Regular', surchargeMinor: 0),
          KioskOption(name: 'Large', surchargeMinor: 200),
        ],
      ),
      UniversalProduct(
        id: 'iced-tea',
        name: 'Iced Tea',
        description: 'Freshly brewed tea, served cold.',
        category: 'Drinks',
        priceMinor: 400,
        mode: BusinessMode.food,
        variants: [
          KioskOption(name: 'Regular', surchargeMinor: 0),
          KioskOption(name: 'Large', surchargeMinor: 200),
        ],
      ),
      UniversalProduct(
        id: 'coffee',
        name: 'Iced Latte',
        description: 'Espresso and milk poured over ice.',
        category: 'Drinks',
        priceMinor: 850,
        mode: BusinessMode.food,
        addOns: [KioskOption(name: 'Extra shot', surchargeMinor: 200)],
      ),
      UniversalProduct(
        id: 'brownie',
        name: 'Chocolate Brownie',
        description: 'A rich, fudgy chocolate brownie.',
        category: 'Desserts',
        priceMinor: 750,
        mode: BusinessMode.food,
      ),
      UniversalProduct(
        id: 'demo-pizza',
        name: 'Cheese Pizza',
        description: 'A personal pizza with tomato and melted cheese.',
        category: 'Pizza',
        priceMinor: 1590,
        mode: BusinessMode.food,
      ),
      UniversalProduct(
        id: 'demo-pasta',
        name: 'Creamy Mushroom Pasta',
        description: 'Pasta with mushrooms in a creamy sauce.',
        category: 'Pasta',
        priceMinor: 1450,
        mode: BusinessMode.food,
      ),
      UniversalProduct(
        id: 'demo-breakfast',
        name: 'Breakfast Toast',
        description: 'Toasted bread served with eggs.',
        category: 'Breakfast',
        priceMinor: 990,
        mode: BusinessMode.food,
      ),
      UniversalProduct(
        id: 'demo-ice-cream',
        name: 'Vanilla Ice Cream',
        description: 'A scoop of creamy vanilla ice cream.',
        category: 'Ice Cream',
        priceMinor: 550,
        mode: BusinessMode.food,
      ),
    ],
    BusinessMode.retail: [
      UniversalProduct(
        id: 'tee',
        name: 'Classic T-Shirt',
        description: 'A soft cotton crew neck with a relaxed fit.',
        category: 'Apparel',
        priceMinor: 3900,
        mode: BusinessMode.retail,
        imageAsset: 'assets/images/catalog-05.webp',
        variants: [
          KioskOption(name: 'Black / S', surchargeMinor: 0),
          KioskOption(name: 'Black / M', surchargeMinor: 0),
          KioskOption(name: 'Black / L', surchargeMinor: 0),
          KioskOption(name: 'Black / XL', surchargeMinor: 0),
          KioskOption(name: 'White / S', surchargeMinor: 0),
          KioskOption(name: 'White / M', surchargeMinor: 0),
          KioskOption(name: 'White / L', surchargeMinor: 0),
          KioskOption(name: 'White / XL', surchargeMinor: 0),
          KioskOption(name: 'Olive / S', surchargeMinor: 0),
          KioskOption(name: 'Olive / M', surchargeMinor: 0),
          KioskOption(name: 'Olive / L', surchargeMinor: 0),
          KioskOption(name: 'Olive / XL', surchargeMinor: 0),
        ],
        addOns: [KioskOption(name: 'Gift wrapping', surchargeMinor: 500)],
      ),
      UniversalProduct(
        id: 'hoodie',
        name: 'Everyday Hoodie',
        description: 'A midweight pullover with a roomy front pocket.',
        category: 'Apparel',
        priceMinor: 7900,
        mode: BusinessMode.retail,
        imageAsset: 'assets/images/catalog-06.webp',
        variants: [
          KioskOption(name: 'Grey / S', surchargeMinor: 0),
          KioskOption(name: 'Grey / M', surchargeMinor: 0),
          KioskOption(name: 'Grey / L', surchargeMinor: 0),
          KioskOption(name: 'Grey / XL', surchargeMinor: 0),
          KioskOption(name: 'Black / S', surchargeMinor: 0),
          KioskOption(name: 'Black / M', surchargeMinor: 0),
          KioskOption(name: 'Black / L', surchargeMinor: 0),
          KioskOption(name: 'Black / XL', surchargeMinor: 0),
        ],
      ),
      UniversalProduct(
        id: 'jacket',
        name: 'Utility Jacket',
        description:
            'A lightweight layer with a button front and patch pockets.',
        category: 'Apparel',
        priceMinor: 9900,
        mode: BusinessMode.retail,
        imageAsset: 'assets/images/catalog-07.webp',
        variants: [
          KioskOption(name: 'S', surchargeMinor: 0),
          KioskOption(name: 'M', surchargeMinor: 0),
          KioskOption(name: 'L', surchargeMinor: 0),
          KioskOption(name: 'XL', surchargeMinor: 0),
        ],
      ),
      UniversalProduct(
        id: 'cap',
        name: 'Cotton Cap',
        description: 'An adjustable six-panel cap in washed cotton.',
        category: 'Accessories',
        priceMinor: 2500,
        mode: BusinessMode.retail,
        imageAsset: 'assets/images/catalog-08.webp',
        variants: [
          KioskOption(name: 'Sage', surchargeMinor: 0),
          KioskOption(name: 'Black', surchargeMinor: 0),
          KioskOption(name: 'Sand', surchargeMinor: 0),
        ],
      ),
      UniversalProduct(
        id: 'tote',
        name: 'Canvas Tote',
        description: 'A reusable cotton carryall for everyday essentials.',
        category: 'Accessories',
        priceMinor: 2900,
        mode: BusinessMode.retail,
        addOns: [KioskOption(name: 'Gift wrapping', surchargeMinor: 500)],
      ),
      UniversalProduct(
        id: 'pouch',
        name: 'Zip Pouch',
        description: 'A compact canvas pouch with a metal zip.',
        category: 'Accessories',
        priceMinor: 1900,
        mode: BusinessMode.retail,
      ),
      UniversalProduct(
        id: 'tumbler',
        name: 'Travel Tumbler',
        description: 'A 350 ml insulated stainless steel tumbler.',
        category: 'Lifestyle',
        priceMinor: 4500,
        mode: BusinessMode.retail,
        variants: [
          KioskOption(name: 'Sand', surchargeMinor: 0),
          KioskOption(name: 'Black', surchargeMinor: 0),
        ],
      ),
      UniversalProduct(
        id: 'card',
        name: 'Gift Card',
        description: 'A RM50 gift card in a paper sleeve.',
        category: 'Others',
        priceMinor: 5000,
        mode: BusinessMode.retail,
      ),
    ],
    BusinessMode.services: [
      UniversalProduct(
        id: 'haircut',
        name: 'Haircut',
        description: 'Consultation, haircut and a quick finish.',
        category: 'Hair Services',
        priceMinor: 3000,
        mode: BusinessMode.services,
        imageAsset: 'assets/images/catalog-09.webp',
        durationMinutes: 30,
        variants: [
          KioskOption(name: 'Standard', surchargeMinor: 0),
          KioskOption(name: 'Wash & blow-dry', surchargeMinor: 1500),
        ],
        addOns: [KioskOption(name: 'Scalp treatment', surchargeMinor: 2000)],
      ),
      UniversalProduct(
        id: 'colour',
        name: 'Hair Colour',
        description: 'An all-over colour and finish.',
        category: 'Hair Services',
        priceMinor: 9000,
        mode: BusinessMode.services,
        imageAsset: 'assets/images/catalog-10.webp',
        durationMinutes: 60,
        variants: [
          KioskOption(name: 'Short', surchargeMinor: 0),
          KioskOption(name: 'Medium', surchargeMinor: 2000),
          KioskOption(name: 'Long', surchargeMinor: 3500),
        ],
      ),
      UniversalProduct(
        id: 'treatment',
        name: 'Hair Treatment',
        description: 'A conditioning treatment and blow-dry.',
        category: 'Hair Services',
        priceMinor: 7000,
        mode: BusinessMode.services,
        imageAsset: 'assets/images/catalog-11.webp',
        durationMinutes: 45,
      ),
      UniversalProduct(
        id: 'hand-treatment',
        name: 'Hand Treatment',
        description: 'A hand soak, scrub and moisturising treatment.',
        category: 'Wellness',
        priceMinor: 4500,
        mode: BusinessMode.services,
        imageAsset: 'assets/images/catalog-12.webp',
        durationMinutes: 30,
      ),
      UniversalProduct(
        id: 'consult',
        name: 'Style Consultation',
        description: 'Talk through your preferences with a stylist.',
        category: 'Consultations',
        priceMinor: 2000,
        mode: BusinessMode.services,
        durationMinutes: 20,
      ),
    ],
  };
}
