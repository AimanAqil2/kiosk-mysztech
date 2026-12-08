import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/kiosk_settings_store.dart';
import '../../../data/repositories/staff_credentials_store.dart';
import '../../../domain/services/staff_access.dart';

import '../../../data/repositories/universal_catalog_repository.dart';
import '../../../domain/models/universal_kiosk_models.dart';
import '../../../domain/models/kiosk_device_settings.dart';
import '../../../domain/models/checkout_receipt.dart';
import '../../../domain/models/retail_barcode.dart';
import '../../../domain/models/retail_demo_items.dart';

/// Owns the anonymous demo session and the locally saved kiosk configuration.
class UniversalKioskViewModel extends ChangeNotifier {
  UniversalKioskViewModel({
    required this.repository,
    KioskSettingsStore? settingsStore,
    StaffAccess? staffAccess,
    this.allowLegacySetupUpgrade = false,
    this.servicesEnabled = false,
    DateTime Function()? clock,
  }) : settingsStore = settingsStore ?? MemoryKioskSettingsStore(),
       staffAccess =
           staffAccess ?? StaffAccess(store: MemoryStaffCredentialsStore()),
       _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  // Services is on hold. Keep its catalog and implementation for a later
  // release; only retained-flow regression tests explicitly enable it.
  final bool servicesEnabled;
  bool isModeAvailable(BusinessMode mode) =>
      mode != BusinessMode.services || servicesEnabled;

  final KioskSettingsStore settingsStore;
  // Enabled by the approved Android debug-demo policy or an explicit operator
  // recovery launch. Release builds enable neither at the composition root.
  // Never infer permission to create a PIN from a failed storage read.
  final bool allowLegacySetupUpgrade;
  bool _isUpgradingLegacySetup = false;
  bool get isUpgradingLegacySetup => _isUpgradingLegacySetup;
  final Map<BusinessMode, List<String>> _categoryNames = {};
  static const demoAppointmentTimes = [
    '10:00',
    '10:30',
    '11:00',
    '11:30',
    '14:00',
    '14:30',
    '15:00',
    '15:30',
  ];
  final StaffAccess staffAccess;
  List<String> _appointmentTimes = List.of(demoAppointmentTimes);
  bool _initialized = false;
  bool _recoveryRequired = false;
  bool _staffSession = false;
  bool _pinPrompt = false;
  bool _mainPageAccess = false;
  bool _unlocking = false;
  int _accessEpoch = 0;
  String? _staffError;
  String? _publishedSettings;
  String? _staffBaseline;
  bool _pendingFormEdits = false;
  bool Function()? _staffFormFlush;
  void registerStaffForm(bool Function() flush) => _staffFormFlush = flush;
  void unregisterStaffForm(bool Function() flush) {
    if (_staffFormFlush == flush) _staffFormFlush = null;
  }

  bool flushStaffForm() =>
      !_pendingFormEdits || (_staffFormFlush?.call() ?? false);
  bool get hasPendingFormEdits => _pendingFormEdits;
  KioskPrinterSettings _printerSettings = const KioskPrinterSettings();
  KioskConnectionSettings _connectionSettings = const KioskConnectionSettings();
  KioskPrinterSettings get printerSettings => _printerSettings;
  KioskConnectionSettings get connectionSettings => _connectionSettings;
  bool get isStaffWorkspace => _isActivated && _staffSession && isAdmin;
  bool get hasUnsavedSettings =>
      isStaffWorkspace &&
      _staffBaseline != null &&
      (_pendingFormEdits || _serialize() != _staffBaseline);
  bool get recoveryRequired => _recoveryRequired;
  bool get hasStaffSession => _staffSession;
  bool get staffPromptVisible => _pinPrompt;
  bool get mainPageAccessRequested => _pinPrompt && _mainPageAccess;
  bool get isUnlocking => _unlocking;
  String? get staffError => _staffError;
  bool get canEditConfiguration =>
      _initialized &&
      !_recoveryRequired &&
      isAdmin &&
      !_isSaving &&
      (!_isActivated || _staffSession);
  bool get canOpenKiosk =>
      _initialized &&
      !_recoveryRequired &&
      _isActivated &&
      !_staffSession &&
      !isAdmin;
  bool get canOrder => canOpenKiosk && isModeAvailable(_configuredMode);
  String get startLabel => switch (_configuredMode) {
    BusinessMode.food => 'Start order',
    BusinessMode.retail => 'Start checkout',
    BusinessMode.services =>
      servicesEnabled ? 'Choose services' : 'Coming soon',
  };
  String? _setupBackup;
  bool _isSaving = false;
  String? _settingsError;

  bool get isSaving => _isSaving;
  String? get settingsError => _settingsError;
  List<String> get appointmentTimes => List.unmodifiable(_appointmentTimes);
  static DateTime get malaysiaToday {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    return DateTime(now.year, now.month, now.day);
  }

  static String dateValue(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static String timeLabel(String time) {
    final parts = time.split(':');
    final hour = int.parse(parts.first);
    return '${hour % 12 == 0 ? 12 : hour % 12}:${parts.last} ${hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> initialize() async {
    if (_isSaving) return;
    _initialized = false;
    _isUpgradingLegacySetup = false;
    var legacySetupDetected = false;
    _setupBackup = null;
    _publishedSettings = null;
    _staffBaseline = null;
    _pendingFormEdits = false;
    _staffSession = false;
    _pinPrompt = false;
    _accessEpoch++;
    _history.clear();
    try {
      final saved = await settingsStore.read();
      await staffAccess.load();
      if (saved == null) {
        if (staffAccess.hasPin) {
          throw const FormatException('Incomplete activation');
        }
        _isActivated = false;
        _recoveryRequired = false;
        _screen = UniversalScreen.adminWelcome;
        for (final mode in BusinessMode.values) {
          await ensureCatalogForMode(mode);
        }
      } else {
        final data = Map<String, dynamic>.from(jsonDecode(saved) as Map);
        final legacy =
            !data.containsKey('configVersion') &&
            !data.containsKey('staffCredentialId') &&
            data['activated'] == true &&
            !staffAccess.hasPin;
        _restore(legacy ? jsonEncode({...data, 'configVersion': 2}) : saved);
        _validateConfiguration();
        if (legacy) {
          legacySetupDetected = true;
          if (!allowLegacySetupUpgrade) {
            throw const FormatException('Operator upgrade required');
          }
          // Retain the original stored setup until PIN creation and activation
          // both succeed. Customer routes remain blocked throughout the upgrade.
          _isActivated = false;
          _isUpgradingLegacySetup = true;
        } else {
          if (!_isActivated ||
              !staffAccess.hasPin ||
              data['staffCredentialId'] != staffAccess.credentialId) {
            throw const FormatException('Activation requires staff recovery');
          }
          _publishedSettings = saved;
        }
        _recoveryRequired = false;
      }
      _settingsError = null;
    } catch (error) {
      _recoveryRequired = true;
      _isActivated = false;
      _settingsError = error is DemoStaffStorageUnavailable
          ? 'Demo staff storage could not be read, or this device already has keystore-protected staff credentials. No PIN has been reset and no data erased. Ask the operator to check the demo storage or restore the original staff storage.'
          : error is StaffStorageUnavailable
          ? 'Android protected staff storage is unavailable. Restart the kiosk device, then retry loading. If this continues, an operator must check the device security service. Your saved setup has not been erased.'
          : legacySetupDetected
          ? 'This kiosk has settings from the older demo, before staff PINs were added. An operator must run the legacy setup upgrade once. Your business details and catalogue are still saved.'
          : 'Saved setup or staff access could not be verified. Ask an authorized operator to restore this device.';
    }
    _initialized = true;
    await startNewOrder();
  }

  void _validateConfiguration() {
    if (!_checkoutCharges.isValid ||
        !_printerSettings.isValid ||
        !_connectionSettings.isValid ||
        _appointmentTimes.toSet().length != _appointmentTimes.length ||
        _appointmentTimes.any(
          (time) => !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time),
        )) {
      throw const FormatException('Invalid device settings');
    }
    if (_businessName.trim().isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_companyEmail) ||
        _maxTableNumber < 1 ||
        _maxTableNumber > 999 ||
        !_catalogs.containsKey(_configuredMode)) {
      throw const FormatException('Invalid kiosk configuration');
    }
    for (final mode in _catalogs.keys) {
      final barcodes = <String>{};
      final categories = categoriesForMode(mode);
      if (categories.any((name) => name.trim().isEmpty || name == 'All') ||
          categories.map((name) => name.toLowerCase()).toSet().length !=
              categories.length) {
        throw const FormatException('Invalid categories');
      }
      for (final item in _catalogs[mode]!) {
        final barcode = item.barcode;
        if (barcode != null &&
            barcode.isNotEmpty &&
            (mode != BusinessMode.retail ||
                !RetailBarcode.isValid(barcode) ||
                !barcodes.add(barcode))) {
          throw const FormatException('Invalid or duplicate retail barcode');
        }
        if (item.name.trim().isEmpty ||
            item.id.isEmpty ||
            item.priceMinor < 0 ||
            !categories.contains(item.category) ||
            (item.durationMinutes != null && item.durationMinutes! <= 0) ||
            [...item.variants, ...item.addOns].any(
              (option) =>
                  option.name.trim().isEmpty || option.surchargeMinor < 0,
            )) {
          throw const FormatException('Invalid catalogue');
        }
      }
    }
  }

  void requestStaffAccess({bool returnToMainPage = false}) {
    if (!canOpenKiosk || _screen != UniversalScreen.welcome) return;
    _pinPrompt = true;
    _mainPageAccess = returnToMainPage;
    _staffError = null;
    _accessEpoch++;
    notifyListeners();
  }

  void cancelStaffAccess() {
    _pinPrompt = false;
    _mainPageAccess = false;
    _staffError = null;
    _accessEpoch++;
    notifyListeners();
  }

  Future<void> unlockStaff(String pin) async {
    await _unlockStaff(pin, returnToMainPage: false);
  }

  Future<bool> unlockMainPage(String pin) =>
      _unlockStaff(pin, returnToMainPage: true);

  Future<bool> _unlockStaff(
    String pin, {
    required bool returnToMainPage,
  }) async {
    if (!_pinPrompt ||
        _mainPageAccess != returnToMainPage ||
        _screen != UniversalScreen.welcome ||
        _unlocking ||
        !canOpenKiosk) {
      return false;
    }
    final epoch = _accessEpoch;
    _unlocking = true;
    _staffError = null;
    notifyListeners();
    try {
      final result = await staffAccess.verify(pin);
      if (epoch != _accessEpoch || !_pinPrompt) return false;
      if (result == StaffPinResult.verified) {
        if (returnToMainPage) {
          await startNewOrder();
          return true;
        }
        _staffSession = true;
        _pinPrompt = false;
        await beginAdminSetup();
        return true;
      } else {
        _staffError = result == StaffPinResult.locked
            ? 'Too many attempts. Wait 30 seconds before trying again.'
            : 'Incorrect staff PIN. Please try again.';
      }
    } catch (_) {
      _recoveryRequired = true;
      _staffSession = false;
      _pinPrompt = false;
      _settingsError =
          'Staff access could not be verified. Operator recovery is required.';
      _screen = UniversalScreen.recovery;
      _history.clear();
    } finally {
      _unlocking = false;
      notifyListeners();
    }
    return false;
  }

  final UniversalCatalogRepository repository;
  final List<UniversalScreen> _history = [];
  final List<CartLine> _cart = [];
  final Map<BusinessMode, List<UniversalProduct>> _catalogs = {};

  UniversalScreen _screen = UniversalScreen.adminWelcome;
  BusinessMode? _activeMode;
  BusinessMode _configuredMode = BusinessMode.food;
  OrderType? _orderType;
  UniversalProduct? _selectedProduct;
  CartLine? _editingLine;
  List<UniversalProduct> _products = [];
  bool _retailDemoActive = false;
  bool get retailDemoActive => _retailDemoActive;
  bool get retailPaperBagSelected =>
      _activeMode == BusinessMode.retail &&
      _cart.any((line) => line.product.id == retailPaperBag.id);
  List<CartLine> get retailMerchandise => List.unmodifiable(
    _cart.where((line) => line.product.id != retailPaperBag.id),
  );
  String _selectedCategory = 'All';
  String _searchQuery = '';
  String _tableNumber = '';
  String _bookingDate = dateValue(malaysiaToday.add(const Duration(days: 1)));
  String _bookingTime = '';
  String _businessName = 'MYSZTECH Demo Store';
  String _companyEmail = 'kiosk@example.com';
  String _phone = '';
  String _address = 'Kuala Lumpur';
  String _welcomeHeading = 'Welcome to MYSZTECH';
  String _receiptHeader = '';
  String _receiptFooter = 'Thank you for visiting.';
  bool _receiptEnabled = true;
  bool _tableEntryEnabled = true;
  int _maxTableNumber = 20;
  bool _isLoading = false;
  bool _isActivated = false;
  int _referenceSequence = 104;
  String? _reference;
  KioskCheckoutCharges _checkoutCharges = const KioskCheckoutCharges();
  DemoReceiptSnapshot? _receiptSnapshot;
  KioskCheckoutCharges get checkoutCharges => _checkoutCharges;
  DemoReceiptSnapshot? get receiptSnapshot => _receiptSnapshot;
  CheckoutAmounts get amounts =>
      _receiptSnapshot?.amounts ??
      CheckoutAmounts.fromLines(_cart, _checkoutCharges);

  UniversalScreen get screen => _screen;
  BusinessMode? get activeMode => _activeMode;
  BusinessMode get configuredMode => _configuredMode;
  OrderType? get orderType => _orderType;
  UniversalProduct? get selectedProduct => _selectedProduct;
  CartLine? get editingLine => _editingLine;
  List<UniversalProduct> get products => List.unmodifiable(_products);
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  String get tableNumber => _tableNumber;
  String get bookingDate => _bookingDate;
  String get bookingTime => _bookingTime;
  String get businessName => _businessName;
  String get companyEmail => _companyEmail;
  String get phone => _phone;
  String get businessLocation => _address;
  String get welcomeHeading => _welcomeHeading;
  String get receiptHeader => _receiptHeader;
  String get receiptFooter => _receiptFooter;
  bool get receiptEnabled => _receiptEnabled;
  bool get tableEntryEnabled => _tableEntryEnabled;
  int get maxTableNumber => _maxTableNumber;
  int get maxTableNumberDigits => _maxTableNumber.toString().length;
  bool get isLoading => _isLoading;
  bool get isActivated => _isActivated;
  String? get reference => _reference;
  int get orderNumber => _referenceSequence;
  List<CartLine> get cart => List.unmodifiable(_cart);
  int get itemCount => _cart.fold(0, (sum, line) => sum + line.quantity);
  int get baseSubtotalMinor => _cart.fold(
    0,
    (sum, line) => sum + line.product.priceMinor * line.quantity,
  );
  int get variantTotalMinor => _cart.fold(
    0,
    (sum, line) => sum + (line.variant?.surchargeMinor ?? 0) * line.quantity,
  );
  int get addOnTotalMinor => _cart.fold(
    0,
    (sum, line) =>
        sum +
        line.addOns.fold(
              0,
              (addOnSum, addOn) => addOnSum + addOn.surchargeMinor,
            ) *
            line.quantity,
  );
  int get totalMinor => amounts.totalMinor;
  bool get hasBooking => _cart.any((line) => line.isBooking);
  bool get canGoBack => _history.isNotEmpty;
  bool get isAdmin => _screen.index >= UniversalScreen.adminWelcome.index;

  List<String> get categories => [
    'All',
    ...categoriesForMode(_activeMode ?? _configuredMode),
  ];

  List<UniversalProduct> get visibleProducts {
    final query = _searchQuery.trim().toLowerCase();
    return _products.where((product) {
      final categoryMatches =
          _selectedCategory == 'All' || product.category == _selectedCategory;
      final searchMatches =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query);
      return categoryMatches && searchMatches;
    }).toList();
  }

  BarcodeLookupResult lookupRetailBarcode(String value) {
    if (!canOrder ||
        _pinPrompt ||
        _reference != null ||
        _activeMode != BusinessMode.retail ||
        _screen != UniversalScreen.retailCatalog) {
      return const BarcodeLookupResult(BarcodeLookupStatus.unavailable);
    }
    final code = RetailBarcode.normalize(value);
    if (!RetailBarcode.isValid(code)) {
      return const BarcodeLookupResult(BarcodeLookupStatus.invalid);
    }
    // Match the full catalog, independently of the visible category/search.
    // Codes are exact strings: keep leading zeros and letter case intact.
    final matches = _products.where((item) => item.barcode == code).toList();
    if (matches.isEmpty) {
      return const BarcodeLookupResult(BarcodeLookupStatus.notFound);
    }
    if (matches.length != 1) {
      return const BarcodeLookupResult(BarcodeLookupStatus.ambiguous);
    }
    return BarcodeLookupResult(
      BarcodeLookupStatus.matched,
      product: matches.single,
    );
  }

  bool startRetailDemo() {
    if (!canOrder ||
        _pinPrompt ||
        _reference != null ||
        _activeMode != BusinessMode.retail ||
        _screen != UniversalScreen.retailCatalog) {
      return false;
    }
    if (_retailDemoActive) return true;
    // Do not mix training samples with an existing store basket. The saved
    // catalog remains untouched, including on older installations without SKUs.
    if (_cart.isNotEmpty) return false;
    _retailDemoActive = true;
    _products = List.of(retailDemoItems);
    _selectedCategory = 'All';
    _searchQuery = '';
    notifyListeners();
    return true;
  }

  BarcodeLookupResult openRetailBarcode(String value) {
    final result = lookupRetailBarcode(value);
    if (result.product != null &&
        result.status == BarcodeLookupStatus.matched) {
      selectProduct(result.product!);
    }
    return result;
  }

  BarcodeLookupResult scanRetailItem(String value) {
    final result = lookupRetailBarcode(value);
    final product = result.product;
    if (result.status != BarcodeLookupStatus.matched || product == null) {
      return result;
    }
    if (product.variants.isNotEmpty) {
      // Existing product-level barcodes do not identify size/colour. Never
      // silently choose a variant; exact-SKU catalog items need no variants.
      selectProduct(product);
      return result;
    }
    final index = _cart.indexWhere(
      (line) =>
          line.product.id == product.id &&
          line.variant == null &&
          line.addOns.isEmpty &&
          line.remark.isEmpty,
    );
    if (index < 0) {
      _cart.add(CartLine(product: product, quantity: 1));
    } else {
      _cart[index] = _cart[index].copyWith(quantity: _cart[index].quantity + 1);
    }
    notifyListeners();
    return BarcodeLookupResult(
      BarcodeLookupStatus.matched,
      product: product,
      addedToCart: true,
    );
  }

  String? retailBarcodeError(String? value, {String? excludingId}) {
    final code = RetailBarcode.normalize(value ?? '');
    if (code.isEmpty) return null;
    if (_configuredMode != BusinessMode.retail) {
      return 'Barcodes are only available in Retail.';
    }
    if (!RetailBarcode.isValid(code)) {
      return 'Use 1–64 characters without spaces.';
    }
    if (catalogForMode(
      BusinessMode.retail,
    ).any((item) => item.id != excludingId && item.barcode == code)) {
      return 'This barcode is already assigned to another item.';
    }
    return null;
  }

  Future<void> startMode(BusinessMode mode) async {
    if (!canOrder ||
        mode != _configuredMode ||
        _pinPrompt ||
        _screen != UniversalScreen.welcome) {
      return;
    }
    _activeMode = mode;
    _retailDemoActive = false;
    _selectedProduct = null;
    _editingLine = null;
    _selectedCategory = 'All';
    _searchQuery = '';
    _cart.clear();
    _orderType = null;
    _tableNumber = '';
    _bookingTime = '';
    _bookingDate = dateValue(malaysiaToday.add(const Duration(days: 1)));
    _reference = null;
    _receiptSnapshot = null;
    if (mode == BusinessMode.food) {
      _navigate(UniversalScreen.foodOrderType);
      return;
    }
    await _loadProducts(mode);
    _navigate(
      mode == BusinessMode.retail
          ? UniversalScreen.retailCatalog
          : UniversalScreen.serviceCatalog,
    );
  }

  Future<void> chooseOrderType(OrderType type) async {
    if (!canOrder || _activeMode != BusinessMode.food) return;
    _orderType = type;
    if (type == OrderType.dineIn && _tableEntryEnabled) {
      _navigate(UniversalScreen.foodTable);
    } else {
      _tableNumber = '';
      await _openFoodCatalog();
    }
  }

  bool isValidTableNumber(String value) {
    final text = value.trim();
    if (text.length > maxTableNumberDigits ||
        !RegExp(r'^\d+$').hasMatch(text)) {
      return false;
    }
    final number = int.tryParse(text);
    return number != null && number >= 1 && number <= _maxTableNumber;
  }

  Future<bool> saveTableNumber(String number) async {
    if (!canOrder ||
        _activeMode != BusinessMode.food ||
        _orderType != OrderType.dineIn ||
        !isValidTableNumber(number)) {
      return false;
    }
    _tableNumber = number.trim();
    await _openFoodCatalog();
    return true;
  }

  Future<void> _openFoodCatalog() async {
    await _loadProducts(BusinessMode.food);
    _navigate(UniversalScreen.foodCatalog);
  }

  Future<void> _loadProducts(BusinessMode mode) async {
    _isLoading = true;
    notifyListeners();
    var catalog = _catalogs[mode] ??= List.of(
      await repository.getProducts(mode),
    );
    final savedCategories = _categoryNames[mode];
    final originalCategories = catalog.map((item) => item.category).toSet();
    if (mode == BusinessMode.food &&
        repository is LocalUniversalCatalogRepository &&
        LocalUniversalCatalogRepository.isUntouchedOriginalFoodDemo(catalog) &&
        savedCategories != null &&
        savedCategories.length == originalCategories.length &&
        savedCategories.toSet().containsAll(originalCategories)) {
      // Expand the untouched demo in memory. Staff changes are persisted only
      // through the existing settings save flow.
      catalog = List.of(await repository.getProducts(mode));
      _catalogs[mode] = catalog;
      _categoryNames[mode] = catalog
          .map((item) => item.category)
          .toSet()
          .toList();
    }
    _categoryNames.putIfAbsent(
      mode,
      () => catalog.map((item) => item.category).toSet().toList(),
    );
    _products = List.of(catalog);
    _isLoading = false;
    notifyListeners();
  }

  void chooseCategory(String category) {
    if (!canOrder || _reference != null) return;
    _selectedCategory = category;
    if (!isAdmin) _screen = catalogScreen;
    notifyListeners();
  }

  UniversalScreen get catalogScreen => switch (_activeMode) {
    BusinessMode.retail => UniversalScreen.retailCatalog,
    BusinessMode.services => UniversalScreen.serviceCatalog,
    _ => UniversalScreen.foodCatalog,
  };

  void continueBrowsing() {
    if (!canOrder || _reference != null) return;
    _selectedProduct = null;
    _editingLine = null;
    _screen = catalogScreen;
    _history.clear();
    notifyListeners();
  }

  void editOrderType() {
    if (canOrder && _activeMode == BusinessMode.food) {
      _navigate(UniversalScreen.foodOrderType);
    }
  }

  void updateSearch(String query) {
    if (!canOrder || _reference != null) return;
    _searchQuery = query;
    notifyListeners();
  }

  void selectProduct(UniversalProduct product, {CartLine? editLine}) {
    if (!canOrder ||
        product.mode != _activeMode ||
        !_products.any((item) => item.id == product.id)) {
      return;
    }
    _selectedProduct = product;
    _editingLine = editLine;
    if (product.mode == BusinessMode.services) {
      final current = serviceForCategory(product.category);
      _editingLine =
          editLine ?? (current?.product.id == product.id ? current : null);
    }
    _navigate(
      product.mode == BusinessMode.services
          ? UniversalScreen.serviceBooking
          : UniversalScreen.productDetail,
    );
  }

  void addSelectedProduct({
    int quantity = 1,
    String? optionLabel,
    KioskOption? variant,
    List<KioskOption> addOns = const [],
    String remark = '',
  }) {
    final product = _selectedProduct;
    if (!canOrder ||
        _reference != null ||
        product == null ||
        quantity < 1 ||
        (product.mode == BusinessMode.services &&
            ((product.variants.isNotEmpty || variant != null) &&
                    !product.variants.any(
                      (option) =>
                          option.name == variant?.name &&
                          option.surchargeMinor == variant?.surchargeMinor,
                    ) ||
                addOns.map((option) => option.name).toSet().length !=
                    addOns.length ||
                addOns.any(
                  (extra) => !product.addOns.any(
                    (option) =>
                        option.name == extra.name &&
                        option.surchargeMinor == extra.surchargeMinor,
                  ),
                )))) {
      return;
    }
    final line = CartLine(
      product: product,
      quantity: product.mode == BusinessMode.services ? 1 : quantity,
      optionLabel: optionLabel,
      variant: variant,
      addOns: addOns,
      remark: remark.trim(),
    );
    final editingLine = _editingLine;
    if (product.mode == BusinessMode.services) {
      final index = _cart.indexWhere(
        (item) => item.product.category == product.category,
      );
      if (index < 0) {
        _cart.add(line);
      } else {
        _cart[index] = line;
      }
    } else if (editingLine != null) {
      final index = _cart.indexOf(editingLine);
      if (index >= 0) _cart[index] = line;
    } else {
      final sameRetailLine = product.mode == BusinessMode.retail
          ? _cart.indexWhere(
              (existing) =>
                  existing.product.id == product.id &&
                  existing.variant?.name == line.variant?.name &&
                  existing.variant?.surchargeMinor ==
                      line.variant?.surchargeMinor &&
                  existing.remark == line.remark &&
                  existing.addOns.length == line.addOns.length &&
                  existing.addOns.every(
                    (extra) => line.addOns.any(
                      (candidate) =>
                          candidate.name == extra.name &&
                          candidate.surchargeMinor == extra.surchargeMinor,
                    ),
                  ),
            )
          : -1;
      if (sameRetailLine < 0) {
        _cart.add(line);
      } else {
        _cart[sameRetailLine] = line.copyWith(
          quantity: _cart[sameRetailLine].quantity + quantity,
        );
      }
    }
    _editingLine = null;
    if (editingLine != null) {
      _screen = UniversalScreen.orderSummary;
      _history.clear();
      _history.add(catalogScreen);
      notifyListeners();
    } else {
      continueBrowsing();
    }
  }

  void editLine(CartLine line) => selectProduct(line.product, editLine: line);

  CartLine? serviceForCategory(String category) {
    for (final line in _cart) {
      if (line.isService && line.product.category == category) return line;
    }
    return null;
  }

  void removeLine(CartLine line) {
    if (!canOrder || _reference != null) return;
    _cart.remove(line);
    _removeOrphanedRetailBag();
    notifyListeners();
  }

  void changeQuantity(CartLine line, int quantity) {
    if (!canOrder || _reference != null) return;
    final index = _cart.indexOf(line);
    if (index < 0) return;
    if (quantity <= 0) {
      _cart.removeAt(index);
    } else {
      _cart[index] = line.copyWith(quantity: line.isService ? 1 : quantity);
    }
    _removeOrphanedRetailBag();
    notifyListeners();
  }

  void setRetailPaperBag(bool selected) {
    if (!canOrder ||
        _pinPrompt ||
        _reference != null ||
        _activeMode != BusinessMode.retail ||
        !const [
          UniversalScreen.retailCatalog,
          UniversalScreen.orderSummary,
        ].contains(_screen)) {
      return;
    }
    _cart.removeWhere((line) => line.product.id == retailPaperBag.id);
    if (selected && retailMerchandise.isNotEmpty) {
      _cart.add(const CartLine(product: retailPaperBag, quantity: 1));
    }
    notifyListeners();
  }

  void _removeOrphanedRetailBag() {
    if (_activeMode == BusinessMode.retail && retailMerchandise.isEmpty) {
      _cart.removeWhere((line) => line.product.id == retailPaperBag.id);
    }
  }

  void openSummary() {
    if (!canOrder || _reference != null) return;
    if (_cart.isNotEmpty) _navigate(UniversalScreen.orderSummary);
  }

  void startPayment() {
    if (!canOrder || _reference != null) return;
    if (_cart.isNotEmpty) _navigate(UniversalScreen.payment);
  }

  void completePayment({
    DemoPaymentMethod paymentMethod = DemoPaymentMethod.payAtCounter,
  }) {
    if (!canOrder || _reference != null) return;
    if (_cart.isEmpty ||
        _activeMode == null ||
        _screen != UniversalScreen.payment) {
      return;
    }
    if (_activeMode == BusinessMode.services &&
        paymentMethod != DemoPaymentMethod.payAtCounter) {
      return;
    }
    _referenceSequence++;
    const prefix = 'ORD';
    _reference = '$prefix-${_referenceSequence.toString().padLeft(4, '0')}';
    _receiptSnapshot = DemoReceiptSnapshot(
      reference: _reference!,
      createdAt: _clock(),
      mode: _activeMode!,
      businessName: _businessName,
      email: _companyEmail,
      phone: _phone,
      address: _address,
      header: _receiptHeader,
      footer: _receiptFooter,
      deviceName: _connectionSettings.deviceName,
      outletCode: _connectionSettings.outletCode,
      lines: _cart,
      charges: _checkoutCharges,
      paymentMethod: paymentMethod,
      orderContext: _activeMode == BusinessMode.food
          ? '${_orderType?.label ?? 'Take-away'}${_tableNumber.isEmpty ? '' : ' · Table $_tableNumber'}'
          : _retailDemoActive
          ? 'Retail - PRACTICE CHECKOUT - Sample items only'
          : _activeMode!.label,
    );
    _navigate(UniversalScreen.success);
  }

  void chooseBookingDate(String value) {
    if (!canOrder || _activeMode != BusinessMode.services) return;
    final date = DateTime.tryParse(value);
    if (date == null ||
        dateValue(date) != value ||
        date.isBefore(malaysiaToday)) {
      return;
    }
    _bookingDate = dateValue(date);
    _bookingTime = '';
    notifyListeners();
  }

  void chooseBookingTime(String value) {
    if (!canOrder || _reference != null) return;
    if (!_appointmentTimes.contains(value)) return;
    _bookingTime = value;
    notifyListeners();
  }

  void confirmBooking({
    KioskOption? variant,
    List<KioskOption> addOns = const [],
    String remark = '',
  }) {
    addSelectedProduct(variant: variant, addOns: addOns, remark: remark);
  }

  Future<void> startNewOrder() async {
    if (_isSaving) return;
    if (_setupBackup != null) _restore(_setupBackup!);
    _setupBackup = null;
    _staffBaseline = null;
    _pendingFormEdits = false;
    _staffSession = false;
    _pinPrompt = false;
    _mainPageAccess = false;
    _accessEpoch++;
    _history.clear();
    _cart.clear();
    _selectedProduct = null;
    _editingLine = null;
    _activeMode = _isActivated ? _configuredMode : null;
    _orderType = null;
    _tableNumber = '';
    _products = [];
    _retailDemoActive = false;
    _selectedCategory = 'All';
    _searchQuery = '';
    _bookingDate = dateValue(malaysiaToday.add(const Duration(days: 1)));
    _bookingTime = '';
    _reference = null;
    _receiptSnapshot = null;
    _screen = _recoveryRequired
        ? UniversalScreen.recovery
        : _isActivated
        ? UniversalScreen.welcome
        : UniversalScreen.adminWelcome;
    notifyListeners();
  }

  Future<void> beginAdminSetup() async {
    if (!_initialized) await initialize();
    if (_recoveryRequired || (_isActivated && !_staffSession)) return;
    _setupBackup ??= _publishedSettings;
    _settingsError = null;
    _screen = _isActivated
        ? UniversalScreen.staffSettings
        : UniversalScreen.adminWelcome;
    _history.clear();
    for (final mode in BusinessMode.values) {
      await ensureCatalogForMode(mode);
    }
    if (_isActivated) _staffBaseline ??= _serialize();
    notifyListeners();
  }

  void openStaffHome() {
    if (!canEditConfiguration || !isStaffWorkspace) return;
    if (_pendingFormEdits) _settingsError = null;
    _pendingFormEdits = false;
    _screen = UniversalScreen.staffSettings;
    _history.clear();
    notifyListeners();
  }

  void markConfigurationFormDirty() {
    if (!isStaffWorkspace || !_initialized || _recoveryRequired) return;
    _pendingFormEdits = true;
    _settingsError = null;
    notifyListeners();
  }

  bool updatePrinterSettings(
    KioskPrinterSettings settings, {
    bool stayOnPage = false,
  }) {
    if (!canEditConfiguration || !isStaffWorkspace || !settings.isValid) {
      return false;
    }
    _printerSettings = settings;
    _settingsError = null;
    _pendingFormEdits = false;
    if (stayOnPage) {
      notifyListeners();
    } else {
      openStaffHome();
    }
    return true;
  }

  bool updateConnectionSettings(
    KioskConnectionSettings settings, {
    bool stayOnPage = false,
  }) {
    if (!canEditConfiguration || !isStaffWorkspace || !settings.isValid) {
      return false;
    }
    _connectionSettings = settings;
    _settingsError = null;
    _pendingFormEdits = false;
    if (stayOnPage) {
      notifyListeners();
    } else {
      openStaffHome();
    }
    return true;
  }

  bool addAppointmentTime(String time) {
    if (!canEditConfiguration ||
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time) ||
        _appointmentTimes.contains(time)) {
      return false;
    }
    _appointmentTimes = [..._appointmentTimes, time]..sort();
    notifyListeners();
    return true;
  }

  void removeAppointmentTime(String time) {
    if (!canEditConfiguration) return;
    _appointmentTimes.remove(time);
    notifyListeners();
  }

  void exitAdminSetup() {
    startNewOrder();
  }

  void openAdminStep(UniversalScreen step) {
    if (!canEditConfiguration ||
        step.index < UniversalScreen.adminWelcome.index) {
      return;
    }
    if (step.index >= UniversalScreen.staffSettings.index &&
        !isStaffWorkspace) {
      return;
    }
    if (step == UniversalScreen.adminWelcome && isStaffWorkspace) {
      openStaffHome();
      return;
    }
    _navigate(step);
  }

  void updateBusinessInformation({
    required String name,
    required String email,
    String phone = '',
    String address = '',
    bool stayOnPage = false,
  }) {
    if (!canEditConfiguration ||
        name.trim().isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      return;
    }
    _businessName = name.trim();
    _companyEmail = email.trim();
    _phone = phone.trim();
    _address = address.trim();
    _pendingFormEdits = false;
    _settingsError = null;
    if (stayOnPage) {
      notifyListeners();
      return;
    }
    _navigate(
      isStaffWorkspace
          ? UniversalScreen.staffSettings
          : UniversalScreen.adminBusinessMode,
    );
  }

  void setConfiguredMode(BusinessMode mode) {
    if (!canEditConfiguration || !isModeAvailable(mode)) return;
    _configuredMode = mode;
    notifyListeners();
  }

  Future<void> continueAdminMode() async {
    if (!canEditConfiguration) return;
    await _loadProducts(_configuredMode);
    _navigate(
      isStaffWorkspace
          ? UniversalScreen.staffSettings
          : UniversalScreen.adminCatalog,
    );
  }

  void continueAdminCatalog() {
    if (canEditConfiguration) {
      _navigate(
        isStaffWorkspace
            ? UniversalScreen.staffSettings
            : UniversalScreen.adminDisplay,
      );
    }
  }

  List<UniversalProduct> catalogForMode(BusinessMode mode) =>
      List.unmodifiable(_catalogs[mode] ?? const []);

  Future<void> ensureCatalogForMode(BusinessMode mode) async {
    if (_catalogs.containsKey(mode)) return;
    _catalogs[mode] = List.of(await repository.getProducts(mode));
    _categoryNames.putIfAbsent(
      mode,
      () => _catalogs[mode]!.map((item) => item.category).toSet().toList(),
    );
    notifyListeners();
  }

  void addCatalogItem({
    required String name,
    required String category,
    required int priceMinor,
    String description = 'Local demo catalogue item.',
    String? barcode,
    int? durationMinutes,
    List<KioskOption> variants = const [],
    List<KioskOption> addOns = const [],
  }) {
    if (!canEditConfiguration ||
        retailBarcodeError(barcode) != null ||
        name.trim().isEmpty ||
        category.trim().isEmpty ||
        priceMinor < 0 ||
        (durationMinutes != null && durationMinutes <= 0)) {
      return;
    }
    final catalog = _catalogs.putIfAbsent(_configuredMode, () => []);
    addCategory(category);
    catalog.add(
      UniversalProduct(
        id: 'local-${DateTime.now().microsecondsSinceEpoch}',
        name: name.trim(),
        description: description.trim().isEmpty
            ? 'Local demo catalogue item.'
            : description.trim(),
        category: category.trim(),
        priceMinor: priceMinor,
        mode: _configuredMode,
        barcode: barcode?.trim(),
        durationMinutes: durationMinutes,
        variants: variants,
        addOns: addOns,
      ),
    );
    notifyListeners();
  }

  void removeCatalogItem(UniversalProduct item) {
    if (!canEditConfiguration) return;
    _catalogs[item.mode]?.removeWhere((candidate) => candidate.id == item.id);
    notifyListeners();
  }

  void useSalonDemoCatalog() {
    if (!canEditConfiguration || _configuredMode != BusinessMode.services) {
      return;
    }
    _catalogs[BusinessMode.services] = List.of(
      LocalUniversalCatalogRepository.salonServices,
    );
    _categoryNames[BusinessMode.services] = _catalogs[BusinessMode.services]!
        .map((item) => item.category)
        .toSet()
        .toList();
    notifyListeners();
  }

  void updateDisplaySettings({
    KioskCheckoutCharges? checkoutCharges,
    required bool receiptEnabled,
    String? welcomeHeading,
    String? receiptHeader,
    String? receiptFooter,
    bool? tableEntryEnabled,
    int? maxTableNumber,
    bool stayOnPage = false,
  }) {
    if (checkoutCharges != null && !checkoutCharges.isValid) return;
    if (!canEditConfiguration) return;
    if (maxTableNumber != null &&
        (maxTableNumber < 1 || maxTableNumber > 999)) {
      _settingsError = 'Enter a highest table number from 1 to 999.';
      notifyListeners();
      return;
    }
    _receiptEnabled = receiptEnabled;
    if (checkoutCharges != null) _checkoutCharges = checkoutCharges;
    _pendingFormEdits = false;
    _settingsError = null;
    if (welcomeHeading != null && welcomeHeading.trim().isNotEmpty) {
      _welcomeHeading = welcomeHeading.trim();
    }
    if (receiptHeader != null) {
      _receiptHeader = receiptHeader.trim();
    }
    if (receiptFooter != null && receiptFooter.trim().isNotEmpty) {
      _receiptFooter = receiptFooter.trim();
    }
    if (tableEntryEnabled != null) {
      _tableEntryEnabled = tableEntryEnabled;
    }
    if (maxTableNumber != null &&
        maxTableNumber >= 1 &&
        maxTableNumber <= 999) {
      _maxTableNumber = maxTableNumber;
    }
    if (stayOnPage) {
      notifyListeners();
      return;
    }
    _navigate(
      isStaffWorkspace
          ? UniversalScreen.staffSettings
          : UniversalScreen.adminReview,
    );
  }

  Future<bool> saveStaffSettings({bool stayOnPage = false}) async {
    if (!canEditConfiguration || !isStaffWorkspace) return false;
    if (_pendingFormEdits) {
      _settingsError = 'Apply or cancel the current form before saving.';
      notifyListeners();
      return false;
    }
    await activateKiosk(stayInSettings: true, stayOnPage: stayOnPage);
    return _settingsError == null && hasStaffSession;
  }

  Future<void> activateKiosk({
    String? pin,
    String? confirmPin,
    bool stayInSettings = false,
    bool stayOnPage = false,
  }) async {
    if (!canEditConfiguration) return;
    try {
      _validateConfiguration();
    } catch (_) {
      _settingsError =
          'Check the business details, table range and catalogue before saving.';
      notifyListeners();
      return;
    }
    if (!_isActivated &&
        (!StaffAccess.validPin(pin ?? '') || pin != confirmPin)) {
      _settingsError = 'Create and confirm the same six-digit staff PIN.';
      notifyListeners();
      return;
    }
    _isSaving = true;
    _settingsError = null;
    notifyListeners();
    try {
      if (!_isActivated) await staffAccess.create(pin!);
      final settings = _serialize(activated: true);
      await settingsStore.write(settings);
      _publishedSettings = settings;
      _isActivated = true;
      _isUpgradingLegacySetup = false;
      _setupBackup = null;
      _isSaving = false;
      if (stayInSettings && _staffSession) {
        _setupBackup = settings;
        _staffBaseline = settings;
        if (!stayOnPage) {
          _screen = UniversalScreen.staffSettings;
          _history.clear();
        }
      } else {
        await startNewOrder();
      }
    } catch (_) {
      _settingsError = 'Settings could not be saved. Please try again.';
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void goBack() {
    if (_isSaving) return;
    if (_screen == UniversalScreen.success) {
      startNewOrder();
      return;
    }
    if (_pinPrompt) {
      cancelStaffAccess();
      return;
    }
    if (isStaffWorkspace) {
      if (_screen == UniversalScreen.staffSettings) {
        exitAdminSetup();
      } else {
        openStaffHome();
      }
      return;
    }
    if (_editingLine != null) {
      _editingLine = null;
      _selectedProduct = null;
      _screen = UniversalScreen.orderSummary;
      _history
        ..clear()
        ..add(catalogScreen);
      notifyListeners();
      return;
    }
    if (isAdmin && _screen == UniversalScreen.adminWelcome) {
      exitAdminSetup();
      return;
    }
    if (_history.isEmpty) {
      startNewOrder();
      return;
    }
    final previous = _history.removeLast();
    if (previous.index >= UniversalScreen.adminWelcome.index &&
        !canEditConfiguration) {
      startNewOrder();
      return;
    }
    _screen = previous;
    notifyListeners();
  }

  void _navigate(UniversalScreen destination) {
    if (destination.index >= UniversalScreen.adminWelcome.index) {
      if (!canEditConfiguration) return;
    } else if (destination != UniversalScreen.welcome && !canOrder) {
      return;
    }
    if (_screen != destination) _history.add(_screen);
    _screen = destination;
    notifyListeners();
  }

  List<String> categoriesForMode(BusinessMode mode) => List.unmodifiable(
    _categoryNames[mode] ??
        (_catalogs[mode] ?? []).map((item) => item.category).toSet().toList(),
  );

  bool addCategory(String name) {
    if (!canEditConfiguration) return false;
    final value = name.trim();
    final names = _categoryNames.putIfAbsent(_configuredMode, () => []);
    if (value.isEmpty ||
        value.toLowerCase() == 'all' ||
        names.any((entry) => entry.toLowerCase() == value.toLowerCase())) {
      return false;
    }
    names.add(value);
    notifyListeners();
    return true;
  }

  bool renameCategory(String original, String name) {
    if (!canEditConfiguration) return false;
    final names = _categoryNames[_configuredMode];
    final value = name.trim();
    if (names == null || value.isEmpty || value == 'All') return false;
    if (value != original &&
        names.any((entry) => entry.toLowerCase() == value.toLowerCase())) {
      return false;
    }
    final index = names.indexOf(original);
    if (index < 0) return false;
    names[index] = value;
    final catalog = _catalogs[_configuredMode] ?? [];
    for (var i = 0; i < catalog.length; i++) {
      if (catalog[i].category == original) {
        catalog[i] = catalog[i].copyWith(category: value);
      }
    }
    notifyListeners();
    return true;
  }

  bool removeCategory(String name) {
    if (!canEditConfiguration) return false;
    if (catalogForMode(_configuredMode).any((item) => item.category == name)) {
      return false;
    }
    _categoryNames[_configuredMode]?.remove(name);
    notifyListeners();
    return true;
  }

  void updateCatalogItem(UniversalProduct updated) {
    if (!canEditConfiguration ||
        retailBarcodeError(updated.barcode, excludingId: updated.id) != null ||
        updated.mode != _configuredMode ||
        updated.priceMinor < 0 ||
        updated.name.trim().isEmpty ||
        (updated.durationMinutes != null && updated.durationMinutes! <= 0)) {
      return;
    }
    final catalog = _catalogs[updated.mode];
    final index = catalog?.indexWhere((item) => item.id == updated.id) ?? -1;
    if (index < 0) return;
    addCategory(updated.category);
    catalog![index] = updated.copyWith(barcode: updated.barcode?.trim());
    notifyListeners();
  }

  String _serialize({bool? activated}) => jsonEncode({
    'configVersion': 2,
    'staffCredentialId': staffAccess.credentialId,
    'activated': activated ?? _isActivated,
    'mode': _configuredMode.name,
    'name': _businessName,
    'email': _companyEmail,
    'phone': _phone,
    'address': _address,
    'welcome': _welcomeHeading,
    'receiptHeader': _receiptHeader,
    'receiptFooter': _receiptFooter,
    'receiptEnabled': _receiptEnabled,
    'checkoutCharges': _checkoutCharges.toJson(),
    'tableEntryEnabled': _tableEntryEnabled,
    'maxTableNumber': _maxTableNumber,
    'appointmentTimes': _appointmentTimes,
    'printerSettings': _printerSettings.toJson(),
    'connectionSettings': _connectionSettings.toJson(),
    'categories': {
      for (final entry in _categoryNames.entries) entry.key.name: entry.value,
    },
    'catalogs': {
      for (final entry in _catalogs.entries)
        entry.key.name: [
          for (final item in entry.value)
            {
              'id': item.id,
              'name': item.name,
              'description': item.description,
              'category': item.category,
              'price': item.priceMinor,
              'duration': item.durationMinutes,
              'image': item.imageAsset,
              if (item.barcode != null) 'barcode': item.barcode,
              'variants': [
                for (final option in item.variants)
                  {'name': option.name, 'price': option.surchargeMinor},
              ],
              'addOns': [
                for (final option in item.addOns)
                  {'name': option.name, 'price': option.surchargeMinor},
              ],
            },
        ],
    },
  });

  void _restore(String value) {
    final data = Map<String, dynamic>.from(jsonDecode(value) as Map);
    if (data['configVersion'] != 2) {
      throw const FormatException('Unsupported saved setup');
    }
    _isActivated = data['activated'] as bool;
    _configuredMode = BusinessMode.values.byName(data['mode'] as String);
    _businessName = data['name'] as String;
    _companyEmail = data['email'] as String;
    _phone = data['phone'] as String;
    _address = data['address'] as String;
    _welcomeHeading = data['welcome'] as String;
    _receiptHeader = data['receiptHeader'] as String;
    _receiptFooter = data['receiptFooter'] as String;
    _receiptEnabled = data['receiptEnabled'] as bool;
    _checkoutCharges = data['checkoutCharges'] == null
        ? const KioskCheckoutCharges()
        : KioskCheckoutCharges.fromJson(
            Map<String, dynamic>.from(data['checkoutCharges'] as Map),
          );
    _tableEntryEnabled = data['tableEntryEnabled'] as bool;
    _maxTableNumber = data['maxTableNumber'] as int;
    _appointmentTimes = data['appointmentTimes'] == null
        ? List.of(demoAppointmentTimes)
        : (data['appointmentTimes'] as List).cast<String>().toList();
    _printerSettings = data['printerSettings'] == null
        ? const KioskPrinterSettings()
        : KioskPrinterSettings.fromJson(
            Map<String, dynamic>.from(data['printerSettings'] as Map),
          );
    _connectionSettings = data['connectionSettings'] == null
        ? const KioskConnectionSettings()
        : KioskConnectionSettings.fromJson(
            Map<String, dynamic>.from(data['connectionSettings'] as Map),
          );
    _categoryNames.clear();
    for (final entry in (data['categories'] as Map).entries) {
      _categoryNames[BusinessMode.values.byName(entry.key as String)] =
          (entry.value as List).cast<String>().toList();
    }
    _catalogs.clear();
    List<KioskOption> options(dynamic list) => [
      for (final option in list as List)
        KioskOption(
          name: option['name'] as String,
          surchargeMinor: option['price'] as int,
        ),
    ];
    for (final entry in (data['catalogs'] as Map).entries) {
      final mode = BusinessMode.values.byName(entry.key as String);
      _catalogs[mode] = [
        for (final item in entry.value as List)
          UniversalProduct(
            id: item['id'] as String,
            name: item['name'] as String,
            description: item['description'] as String,
            category: item['category'] as String,
            priceMinor: item['price'] as int,
            mode: mode,
            imageAsset: item['image'] as String?,
            barcode: item['barcode'] as String?,
            durationMinutes: item['duration'] as int?,
            variants: options(item['variants']),
            addOns: options(item['addOns']),
          ),
      ];
    }
    final services = _catalogs[BusinessMode.services];
    final categories = _categoryNames[BusinessMode.services];
    if (services != null &&
        categories != null &&
        categories.length == 3 &&
        ((categories.toSet().containsAll({
                  'Hair Services',
                  'Wellness',
                  'Consultations',
                }) &&
                LocalUniversalCatalogRepository.isUntouchedLegacyServices(
                  services,
                )) ||
            (categories.toSet().containsAll({'Hairstyle', 'Fade', 'Colour'}) &&
                LocalUniversalCatalogRepository.isUntouchedSalonV1(
                  services,
                )))) {
      _catalogs[BusinessMode.services] = List.of(
        LocalUniversalCatalogRepository.salonServices,
      );
      _categoryNames[BusinessMode.services] = LocalUniversalCatalogRepository
          .salonServices
          .map((item) => item.category)
          .toSet()
          .toList();
    }
  }

  KioskBusinessProfile get profile => KioskBusinessProfile(
    name: _businessName,
    email: _companyEmail,
    phone: _phone,
    address: _address,
    mode: _configuredMode,
    receiptEnabled: _receiptEnabled,
    tableEntryEnabled: _tableEntryEnabled,
    maxTableNumber: _maxTableNumber,
    welcomeHeading: _welcomeHeading,
    receiptHeader: _receiptHeader,
    receiptFooter: _receiptFooter,
  );
}
