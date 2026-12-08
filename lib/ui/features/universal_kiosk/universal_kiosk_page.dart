import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/universal_kiosk_models.dart';
import '../../../domain/models/checkout_receipt.dart';
import '../../../domain/models/salon_reference.dart';
import '../../core/money.dart';
import '../../core/kiosk_reach_layout.dart';
import '../../core/universal_brand.dart';
import 'universal_kiosk_view_model.dart';
import 'staff_pin_prompt.dart';
import 'kiosk_welcome.dart';
import 'staff_settings.dart';
import 'kiosk_receipt.dart';
import 'salon_reference_widgets.dart';
import 'food_demo_images.dart';
import 'retail_self_checkout.dart';
import '../../../domain/models/retail_barcode.dart';
import '../../../domain/models/retail_demo_items.dart';

class UniversalKioskPage extends StatelessWidget {
  const UniversalKioskPage({
    super.key,
    required this.viewModel,
    this.onOpenMainPage,
  });

  final UniversalKioskViewModel viewModel;
  final VoidCallback? onOpenMainPage;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: viewModel,
    builder: (context, _) {
      final screen = viewModel.screen;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            if (viewModel.isStaffWorkspace &&
                viewModel.screen == UniversalScreen.staffSettings) {
              requestStaffExit(context, viewModel);
            } else if (viewModel.isStaffWorkspace &&
                viewModel.hasPendingFormEdits) {
              requestStaffHome(context, viewModel);
            } else {
              viewModel.goBack();
            }
          }
        },
        child: LayoutBuilder(
          builder: (context, constraints) => MediaQuery(
            data: MediaQuery.of(context).copyWith(size: constraints.biggest),
            child: Stack(
              children: [
                Scaffold(
                  body: SafeArea(
                    child: screen == UniversalScreen.recovery
                        ? _RecoveryScreen(viewModel: viewModel)
                        : screen == UniversalScreen.welcome
                        ? _WelcomeScreen(
                            viewModel: viewModel,
                            onOpenMainPage: onOpenMainPage,
                          )
                        : viewModel.isStaffWorkspace
                        ? StaffSettingsWorkspace(
                            viewModel: viewModel,
                            keyboardVisible:
                                MediaQuery.viewInsetsOf(context).bottom > 0,
                            child: _screenFor(screen),
                          )
                        : _KioskShell(
                            viewModel: viewModel,
                            keyboardVisible:
                                MediaQuery.viewInsetsOf(context).bottom > 0,
                            child: _screenFor(screen),
                          ),
                  ),
                ),
                if (viewModel.staffPromptVisible) ...[
                  ModalBarrier(
                    color: UniversalColors.dialogBarrier,
                    dismissible: true,
                    onDismiss: viewModel.cancelStaffAccess,
                  ),
                  Center(
                    child: StaffPinPrompt(
                      onSubmit: (pin) async {
                        if (viewModel.mainPageAccessRequested) {
                          final verified = await viewModel.unlockMainPage(pin);
                          if (verified) onOpenMainPage?.call();
                        } else {
                          await viewModel.unlockStaff(pin);
                        }
                      },
                      returnToMainPage: viewModel.mainPageAccessRequested,
                      onCancel: viewModel.cancelStaffAccess,
                      busy: viewModel.isUnlocking,
                      error: viewModel.staffError,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _screenFor(UniversalScreen screen) => switch (screen) {
    UniversalScreen.foodOrderType => _OrderTypeScreen(viewModel: viewModel),
    UniversalScreen.foodTable => _TableNumberScreen(viewModel: viewModel),
    UniversalScreen.retailCatalog => RetailSelfCheckout(
      demoActive: viewModel.retailDemoActive,
      onStartDemo: viewModel.startRetailDemo,
      lines: viewModel.retailMerchandise,
      paperBagSelected: viewModel.retailPaperBagSelected,
      onPaperBagChanged: viewModel.setRetailPaperBag,
      totalMinor: viewModel.totalMinor,
      includesCharges:
          viewModel.amounts.taxMinor > 0 || viewModel.amounts.serviceMinor > 0,
      onScan: viewModel.scanRetailItem,
      lookup: viewModel.lookupRetailBarcode,
      onQuantity: viewModel.changeQuantity,
      onRemove: viewModel.removeLine,
      onEdit: viewModel.editLine,
      onCheckout: viewModel.openSummary,
    ),
    UniversalScreen.foodCatalog ||
    UniversalScreen.serviceCatalog => _CatalogScreen(viewModel: viewModel),
    UniversalScreen.productDetail => _ProductDetailScreen(viewModel: viewModel),
    UniversalScreen.orderSummary => _OrderSummaryScreen(viewModel: viewModel),
    UniversalScreen.payment => _PaymentScreen(viewModel: viewModel),
    UniversalScreen.serviceBooking => _ServiceBookingScreen(
      viewModel: viewModel,
    ),
    UniversalScreen.success => _SuccessScreen(viewModel: viewModel),
    UniversalScreen.adminWelcome => _AdminWelcomeScreen(viewModel: viewModel),
    UniversalScreen.adminBusinessInfo => _BusinessInformationScreen(
      viewModel: viewModel,
    ),
    UniversalScreen.adminBusinessMode => _BusinessModeScreen(
      viewModel: viewModel,
    ),
    UniversalScreen.adminCatalog => _AdminCatalogScreen(viewModel: viewModel),
    UniversalScreen.adminDisplay => _DisplayReceiptScreen(viewModel: viewModel),
    UniversalScreen.adminReview => _ReviewActivateScreen(viewModel: viewModel),
    UniversalScreen.staffSettings => StaffSettingsHome(viewModel: viewModel),
    UniversalScreen.staffPrinter => PrinterSettingsScreen(viewModel: viewModel),
    UniversalScreen.staffConnection => ConnectionSettingsScreen(
      viewModel: viewModel,
    ),
    UniversalScreen.staffDevice => DeviceDiagnosticsScreen(
      viewModel: viewModel,
    ),
    UniversalScreen.staffCustomerDisplay ||
    UniversalScreen.staffOrderDisplay ||
    UniversalScreen.staffPermissions ||
    UniversalScreen.staffReceiptQueue ||
    UniversalScreen.staffSystemConfig => ReferenceStaffSettingsScreen(
      viewModel: viewModel,
      screen: screen,
    ),
    UniversalScreen.welcome ||
    UniversalScreen.recovery => const SizedBox.shrink(),
  };
}

class _KioskShell extends StatelessWidget {
  const _KioskShell({
    required this.viewModel,
    required this.child,
    required this.keyboardVisible,
  });
  final UniversalKioskViewModel viewModel;
  final Widget child;
  final bool keyboardVisible;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _TopBar(viewModel: viewModel),
      Expanded(
        child: KioskReachStage(
          keyboardVisible: keyboardVisible,
          enableBanner:
              viewModel.isAdmin || viewModel.activeMode != BusinessMode.retail,
          title: viewModel.isAdmin
              ? 'Make this kiosk yours.'
              : switch (viewModel.activeMode ?? BusinessMode.food) {
                  BusinessMode.food => 'Something good starts here.',
                  BusinessMode.retail => 'Find your next favourite.',
                  BusinessMode.services => 'Create your next look.',
                },
          description: viewModel.isAdmin
              ? 'Prepare your business, catalog and customer experience.'
              : 'Take your time. Your selection is just below.',
          image: viewModel.isAdmin
              ? Image.asset(
                  'assets/images/universal-kiosk-hero.png',
                  fit: BoxFit.cover,
                )
              : WelcomeReferencePhoto(
                  asset: KioskWelcomeContent.forMode(
                    viewModel.activeMode ?? BusinessMode.food,
                  ).imageAsset,
                ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: UniversalLayout.frameWidth,
              ),
              child: Padding(
                padding: EdgeInsets.all(UniversalLayout.of(context).pageInset),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final admin = viewModel.isAdmin;
                    final hasCategories =
                        !admin &&
                        viewModel.activeMode != BusinessMode.retail &&
                        [
                          UniversalScreen.foodCatalog,
                          UniversalScreen.retailCatalog,
                          UniversalScreen.serviceCatalog,
                          UniversalScreen.productDetail,
                          UniversalScreen.serviceBooking,
                        ].contains(viewModel.screen);
                    final wide = UniversalLayout.of(context).isTablet;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!admin) ...[
                          _Progress(
                            steps: [
                              viewModel.activeMode == BusinessMode.retail
                                  ? 'Scan items'
                                  : 'Browse',
                              'Review',
                              'Payment',
                              'Complete',
                            ],
                            active: switch (viewModel.screen) {
                              UniversalScreen.orderSummary => 1,
                              UniversalScreen.payment => 2,
                              UniversalScreen.success => 3,
                              _ => 0,
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (!wide && admin) ...[
                          _AdminSteps(viewModel: viewModel, horizontal: true),
                          const SizedBox(height: 16),
                        ],
                        if (!wide && hasCategories) ...[
                          _CategoryRail(viewModel: viewModel, horizontal: true),
                          const SizedBox(height: 16),
                        ],
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (wide && (admin || hasCategories)) ...[
                                SizedBox(
                                  width: admin
                                      ? UniversalLayout.adminSidebarWidth
                                      : UniversalLayout.customerSidebarWidth,
                                  child: admin
                                      ? SingleChildScrollView(
                                          child: _AdminSteps(
                                            viewModel: viewModel,
                                          ),
                                        )
                                      : _CategoryRail(viewModel: viewModel),
                                ),
                                const SizedBox(
                                  width: UniversalLayout.sidebarGap,
                                ),
                              ],
                              Expanded(child: child),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
      _Footer(practice: viewModel.retailDemoActive),
    ],
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final layout = UniversalLayout.of(context);
    final compact =
        !layout.isTablet || MediaQuery.textScalerOf(context).scale(1) > 1.2;
    final showCart =
        !viewModel.isAdmin &&
        viewModel.activeMode != null &&
        viewModel.screen != UniversalScreen.welcome &&
        viewModel.screen != UniversalScreen.success &&
        viewModel.screen != UniversalScreen.recovery;
    final booking = viewModel.activeMode == BusinessMode.services;
    final cartLabel = '${booking ? 'Services' : 'Cart'} ${viewModel.itemCount}';
    return Container(
      key: const Key('kioskTopBar'),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: UniversalColors.line)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: UniversalLayout.frameWidth,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: layout.pageInset),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: layout.headerHeight),
              child: Row(
                children: [
                  InkWell(
                    key: const Key('welcomeLogoGesture'),
                    onTap: viewModel.isAdmin ? null : viewModel.startNewOrder,
                    onLongPress: viewModel.screen == UniversalScreen.welcome
                        ? viewModel.requestStaffAccess
                        : null,
                    child: const SizedBox(
                      height: 48,
                      child: UniversalLogo(compact: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
                      key: const Key('kioskHeaderActions'),
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (!compact && viewModel.isActivated) ...[
                          Text(
                            key: const Key('kioskModeLabel'),
                            viewModel.isAdmin
                                ? 'Staff Settings'
                                : viewModel.configuredMode.label,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: UniversalColors.orangeDark,
                            ),
                          ),
                        ],
                        if (showCart)
                          if (compact)
                            IconButton(
                              key: const Key('kioskCartButton'),
                              tooltip: cartLabel,
                              onPressed: viewModel.openSummary,
                              icon: Badge(
                                isLabelVisible: viewModel.itemCount > 0,
                                label: Text('${viewModel.itemCount}'),
                                child: Icon(
                                  booking
                                      ? Icons.content_cut_outlined
                                      : Icons.shopping_bag_outlined,
                                ),
                              ),
                            )
                          else
                            SecondaryActionButton(
                              key: const Key('kioskCartButton'),
                              label: cartLabel,
                              icon: booking
                                  ? Icons.content_cut_outlined
                                  : Icons.shopping_bag_outlined,
                              onPressed: viewModel.openSummary,
                            ),
                        if (viewModel.isAdmin && viewModel.isActivated)
                          if (compact)
                            IconButton(
                              tooltip: 'Return to kiosk',
                              icon: const Icon(Icons.logout),
                              onPressed: viewModel.isSaving
                                  ? null
                                  : viewModel.exitAdminSetup,
                            )
                          else
                            SecondaryActionButton(
                              key: const Key('returnToKioskButton'),
                              label: 'Return to kiosk',
                              icon: Icons.logout,
                              onPressed: viewModel.isSaving
                                  ? null
                                  : viewModel.exitAdminSetup,
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminSteps extends StatelessWidget {
  const _AdminSteps({required this.viewModel, this.horizontal = false});
  final UniversalKioskViewModel viewModel;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    const steps = [
      (UniversalScreen.adminWelcome, 'Welcome'),
      (UniversalScreen.adminBusinessInfo, 'Business information'),
      (UniversalScreen.adminBusinessMode, 'Business mode'),
      (UniversalScreen.adminCatalog, 'Catalog'),
      (UniversalScreen.adminDisplay, 'Checkout & receipt'),
      (UniversalScreen.adminReview, 'Review & activate'),
    ];
    final current = steps.indexWhere((entry) => entry.$1 == viewModel.screen);
    final tiles = [
      for (var i = 0; i < steps.length; i++)
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: i <= current
              ? () => viewModel.openAdminStep(steps[i].$1)
              : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: current == i
                  ? UniversalColors.orangeSoft
                  : Colors.transparent,
            ),
            child: Row(
              mainAxisSize: horizontal ? MainAxisSize.min : MainAxisSize.max,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: current == i
                      ? UniversalColors.orangeDark
                      : UniversalColors.canvas,
                  child: i < current
                      ? const Icon(
                          Icons.check,
                          size: 12,
                          color: UniversalColors.muted,
                        )
                      : Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            color: current == i
                                ? Colors.white
                                : UniversalColors.muted,
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  fit: FlexFit.loose,
                  child: Text(
                    steps[i].$2,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: current == i
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: current == i
                          ? UniversalColors.orangeDark
                          : UniversalColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
    if (horizontal) {
      return SizedBox(
        height: 28 + MediaQuery.textScalerOf(context).scale(24),
        child: ListView(scrollDirection: Axis.horizontal, children: tiles),
      );
    }
    return _Panel(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              viewModel.isActivated ? 'STAFF SETTINGS' : 'DEVICE SETUP',
              style: const TextStyle(
                color: UniversalColors.orange,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
          ...tiles,
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({this.practice = false});
  final bool practice;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: UniversalLayout.of(context).pageInset,
      vertical: 8,
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: UniversalLayout.frameWidth),
        child: Row(
          children: [
            const Text(
              'MYSZTECH',
              style: TextStyle(
                fontSize: 12,
                color: UniversalColors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                practice
                    ? 'Practice checkout · Sample items only'
                    : 'Local demo checkout',
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 12,
                  color: UniversalColors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WelcomeScreen extends StatelessWidget {
  const _WelcomeScreen({required this.viewModel, this.onOpenMainPage});

  final UniversalKioskViewModel viewModel;
  final VoidCallback? onOpenMainPage;

  @override
  Widget build(BuildContext context) => KioskWelcome(
    mode: viewModel.configuredMode,
    comingSoon: !viewModel.isModeAvailable(viewModel.configuredMode),
    headingOverride: viewModel.welcomeHeading == 'Welcome to MYSZTECH'
        ? null
        : viewModel.welcomeHeading,
    onStart: () => viewModel.startMode(viewModel.configuredMode),
    onStaffAccess: viewModel.requestStaffAccess,
    onMainPageAccess: onOpenMainPage == null
        ? null
        : () => viewModel.requestStaffAccess(returnToMainPage: true),
  );
}

class _OrderTypeScreen extends StatelessWidget {
  const _OrderTypeScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    maxWidth: 760,
    child: LayoutBuilder(
      builder: (context, viewport) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final availableHeight = viewport.hasBoundedHeight
            ? viewport.maxHeight
            : 520.0;
        final sideBySide = viewport.maxWidth >= 340 && textScale <= 1.25;
        final cardHeight =
            (sideBySide ? (availableHeight * .48).clamp(260.0, 440.0) : 260.0) +
            ((textScale - 1).clamp(0, 1) * 180);
        final cards = [
          _ChoiceCard(
            key: const Key('orderTypeCard-dineIn'),
            illustrationKey: const Key('orderTypeIllustration-dineIn'),
            icon: Icons.restaurant_outlined,
            title: 'Dine-in',
            detail: 'Enjoy your meal here.',
            height: cardHeight,
            onTap: () => viewModel.chooseOrderType(OrderType.dineIn),
          ),
          _ChoiceCard(
            key: const Key('orderTypeCard-takeaway'),
            illustrationKey: const Key('orderTypeIllustration-takeaway'),
            icon: Icons.shopping_bag_outlined,
            title: 'Takeaway',
            detail: 'Take your meal with you.',
            height: cardHeight,
            onTap: () => viewModel.chooseOrderType(OrderType.takeaway),
          ),
        ];
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: availableHeight),
            child: Center(
              child: KeyedSubtree(
                key: const Key('orderTypePanel'),
                child: _Panel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Where would you like to eat?',
                        textAlign: TextAlign.center,
                        style: UniversalType.sectionHeading.copyWith(
                          fontSize: 24,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Choose how you would like to enjoy your order.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: UniversalColors.muted,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (sideBySide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: cards[0]),
                            const SizedBox(width: 12),
                            Expanded(child: cards[1]),
                          ],
                        )
                      else ...[
                        cards[0],
                        const SizedBox(height: 12),
                        cards[1],
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _TableNumberScreen extends StatefulWidget {
  const _TableNumberScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  State<_TableNumberScreen> createState() => _TableNumberScreenState();
}

class _TableNumberScreenState extends State<_TableNumberScreen> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.viewModel.tableNumber);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    maxWidth: 760,
    child: LayoutBuilder(
      builder: (context, viewport) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: viewport.hasBoundedHeight ? viewport.maxHeight : 0,
          ),
          child: Center(
            child: KeyedSubtree(
              key: const Key('tableNumberPanel'),
              child: _Panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      key: const Key('tableNumberIllustration'),
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4EAE0),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white,
                          child: Icon(
                            Icons.restaurant_outlined,
                            color: UniversalColors.orangeDark,
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Enter your table number',
                      textAlign: TextAlign.center,
                      style: UniversalType.sectionHeading.copyWith(
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Look for the number on your table card.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: UniversalColors.muted,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      style: UniversalType.input,
                      key: const Key('tableNumberField'),
                      controller: _controller,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(
                          widget.viewModel.maxTableNumberDigits,
                          maxLengthEnforcement: MaxLengthEnforcement.enforced,
                        ),
                      ],
                      onChanged: (value) => setState(() {
                        _error =
                            value.isEmpty ||
                                widget.viewModel.isValidTableNumber(value)
                            ? null
                            : 'Enter a number from 1 to ${widget.viewModel.maxTableNumber}.';
                      }),
                      decoration: InputDecoration(
                        hintText:
                            'Enter 1 to ${widget.viewModel.maxTableNumber}',
                        prefixIcon: Icon(Icons.table_restaurant_outlined),
                        errorText: _error,
                      ),
                    ),
                    const SizedBox(height: 15),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final table in [1, 2, 3, 4, 5])
                          if (table <= widget.viewModel.maxTableNumber)
                            ChoiceChip(
                              label: Text('$table'),
                              selected: _controller.text == '$table',
                              onSelected: (_) => setState(() {
                                _controller.text = '$table';
                                _error = null;
                              }),
                            ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SecondaryActionButton(
                          label: 'Back',
                          onPressed: widget.viewModel.goBack,
                          icon: Icons.arrow_back,
                        ),
                        const SizedBox(width: 10),
                        PrimaryActionButton(
                          key: const Key('tableContinueButton'),
                          label: 'Continue',
                          onPressed:
                              !widget.viewModel.isValidTableNumber(
                                _controller.text,
                              )
                              ? null
                              : () async {
                                  final saved = await widget.viewModel
                                      .saveTableNumber(_controller.text);
                                  if (!saved && mounted) {
                                    setState(() {
                                      _error =
                                          'Enter a number from 1 to ${widget.viewModel.maxTableNumber}.';
                                    });
                                  }
                                },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

IconData _categoryIcon(String category, BusinessMode? mode) {
  final name = category.toLowerCase();
  if (name == 'all') return Icons.grid_view_outlined;
  if (name.contains('burger')) return Icons.lunch_dining_outlined;
  if (name.contains('pizza')) return Icons.local_pizza_outlined;
  if (name.contains('pasta')) return Icons.ramen_dining_outlined;
  if (name.contains('breakfast')) return Icons.free_breakfast_outlined;
  if (name.contains('ice cream') || name.contains('dessert')) {
    return Icons.icecream_outlined;
  }
  if (name.contains('chicken')) return Icons.set_meal_outlined;
  if (name.contains('rice')) return Icons.rice_bowl_outlined;
  if (name.contains('side')) return Icons.tapas_outlined;
  if (name.contains('drink') || name.contains('lifestyle')) {
    return Icons.local_cafe_outlined;
  }
  if (name.contains('hair')) return Icons.content_cut;
  if (name.contains('wellness')) return Icons.favorite_border;
  if (name.contains('consult')) return Icons.person_outline;
  if (name.contains('apparel') ||
      name.contains('top') ||
      name.contains('outer')) {
    return Icons.checkroom_outlined;
  }
  if (name.contains('accessor')) return Icons.shopping_bag_outlined;
  return switch (mode) {
    BusinessMode.retail => Icons.shopping_bag_outlined,
    BusinessMode.services => Icons.content_cut_outlined,
    _ => Icons.restaurant_outlined,
  };
}

class _CatalogScreen extends StatelessWidget {
  const _CatalogScreen({required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final mode = viewModel.activeMode ?? BusinessMode.food;
    return LayoutBuilder(
      builder: (context, constraints) {
        final pinOrder = constraints.maxHeight >= 240;
        final orderBar = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...[
              const SizedBox(height: 12),
              _Panel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  key: const Key('catalogActionDock'),
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            viewModel.itemCount == 0
                                ? 'Your selection is empty'
                                : '${viewModel.itemCount} ${mode == BusinessMode.services
                                      ? (viewModel.itemCount == 1 ? 'service' : 'services')
                                      : viewModel.itemCount == 1
                                      ? 'item'
                                      : 'items'}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (viewModel.itemCount > 0)
                            Text(
                              formatMoney(viewModel.totalMinor),
                              style: UniversalType.price,
                            ),
                        ],
                      ),
                    ),
                    PrimaryActionButton(
                      label: mode == BusinessMode.services
                          ? 'Review services'
                          : 'View order',
                      icon: Icons.shopping_cart_outlined,
                      onPressed: viewModel.itemCount > 0
                          ? viewModel.openSummary
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                key: const Key('productCatalogScroll'),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final heading = SectionHeading(
                              title: switch (mode) {
                                BusinessMode.food => 'Our menu',
                                BusinessMode.retail => 'Shop products',
                                BusinessMode.services => 'Browse services',
                              },
                              subtitle: mode == BusinessMode.services
                                  ? 'Choose one service per category. No appointment date or time needed.'
                                  : null,
                            );
                            final search = TextFormField(
                              style: UniversalType.input,
                              key: ValueKey('catalogSearchField-${mode.name}'),
                              initialValue: viewModel.searchQuery,
                              onChanged: viewModel.updateSearch,
                              decoration: InputDecoration(
                                hintText: mode == BusinessMode.food
                                    ? 'Search menu'
                                    : mode == BusinessMode.retail
                                    ? 'Search products'
                                    : 'Search services',
                                prefixIcon: const Icon(Icons.search, size: 18),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                            );
                            return constraints.maxWidth < 530
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      heading,
                                      const SizedBox(height: 14),
                                      search,
                                    ],
                                  )
                                : Row(
                                    children: [
                                      Expanded(child: heading),
                                      const SizedBox(width: 18),
                                      SizedBox(width: 240, child: search),
                                    ],
                                  );
                          },
                        ),
                        const SizedBox(height: 16),
                        if (mode == BusinessMode.food) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: UniversalColors.orangeSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.shopping_bag_outlined,
                                  size: 17,
                                  color: UniversalColors.orange,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${viewModel.orderType?.label ?? 'Take-away'}${viewModel.tableNumber.isEmpty ? '' : ' · Table ${viewModel.tableNumber}'}',
                                    style: const TextStyle(
                                      color: UniversalColors.orangeDark,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                if (MediaQuery.sizeOf(context).width < 420 ||
                                    MediaQuery.textScalerOf(context).scale(1) >
                                        1.3)
                                  IconButton(
                                    tooltip: 'Edit order type',
                                    onPressed: viewModel.editOrderType,
                                    icon: const Icon(Icons.edit_outlined),
                                  )
                                else
                                  TextButton(
                                    onPressed: viewModel.editOrderType,
                                    child: const Text('Edit order type'),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text(
                          viewModel.selectedCategory == 'All'
                              ? (mode == BusinessMode.services
                                    ? 'All services'
                                    : 'All items')
                              : viewModel.selectedCategory,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: UniversalColors.ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                  _ProductGrid(viewModel: viewModel, mode: mode),
                  if (!pinOrder) SliverToBoxAdapter(child: orderBar),
                ],
              ),
            ),
            if (pinOrder) orderBar,
          ],
        );
      },
    );
  }
}

class _CategoryRail extends StatelessWidget {
  const _CategoryRail({required this.viewModel, this.horizontal = false});
  final UniversalKioskViewModel viewModel;
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    Widget tile(String category) {
      final selected = viewModel.selectedCategory == category;
      final categoryName = category.trim().toLowerCase();
      final foodSymbol =
          viewModel.activeMode == BusinessMode.food &&
          (categoryName == 'chicken' || categoryName == 'rice');
      final Widget icon = !foodSymbol
          ? Icon(
              _categoryIcon(category, viewModel.activeMode),
              size: horizontal ? 18 : 26,
              color: selected
                  ? UniversalColors.orangeDark
                  : UniversalColors.muted,
            )
          : CustomPaint(
              key: ValueKey('category-icon-$categoryName'),
              size: Size.square(horizontal ? 18 : 26),
              painter: _FoodCategoryIconPainter(
                chicken: categoryName == 'chicken',
                color: selected
                    ? UniversalColors.orangeDark
                    : UniversalColors.muted,
              ),
            );
      final label = Text(
        category == 'All'
            ? viewModel.activeMode == BusinessMode.services
                  ? 'All services'
                  : 'All items'
            : category,
        textAlign: horizontal ? TextAlign.start : TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? UniversalColors.orangeDark : UniversalColors.ink,
        ),
      );
      return Padding(
        padding: EdgeInsets.only(
          bottom: horizontal ? 0 : 3,
          right: horizontal ? 8 : 0,
        ),
        child: Material(
          color: selected ? UniversalColors.orangeSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          child: InkWell(
            key: ValueKey('category-$category'),
            onTap: () => viewModel.chooseCategory(category),
            borderRadius: BorderRadius.circular(9),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal ? 12 : 8,
                vertical: 14,
              ),
              child: horizontal
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(width: 10),
                        Flexible(child: label),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [icon, const SizedBox(height: 8), label],
                    ),
            ),
          ),
        ),
      );
    }

    final tiles = [for (final category in viewModel.categories) tile(category)];
    if (horizontal) {
      return SizedBox(
        height: 28 + MediaQuery.textScalerOf(context).scale(24),
        child: ListView(scrollDirection: Axis.horizontal, children: tiles),
      );
    }
    return KeyedSubtree(
      key: const Key('categorySidebar'),
      child: _Panel(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          label: 'Product categories',
          child: ListView(
            key: const Key('categorySidebarScroll'),
            padding: EdgeInsets.zero,
            children: tiles,
          ),
        ),
      ),
    );
  }
}

class _FoodCategoryIconPainter extends CustomPainter {
  const _FoodCategoryIconPainter({required this.chicken, required this.color});

  final bool chicken;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (chicken) {
      final drumstick = Path()
        ..moveTo(13, 4)
        ..cubicTo(17, 1.8, 21, 4.8, 20, 8.6)
        ..cubicTo(19.4, 11.5, 16.6, 13.4, 13.8, 14)
        ..lineTo(9.1, 18.7)
        ..cubicTo(9.4, 20.1, 8.2, 21.3, 6.8, 20.8)
        ..cubicTo(5.8, 21.6, 4.3, 20.9, 4.5, 19.7)
        ..cubicTo(3.2, 18.8, 4.1, 17.1, 5.6, 17.3)
        ..lineTo(10, 12.9)
        ..cubicTo(9.4, 9.3, 10.2, 5.6, 13, 4)
        ..close();
      canvas.drawPath(drumstick, paint);
    } else {
      final bowl = Path()
        ..moveTo(3, 12)
        ..quadraticBezierTo(4, 20, 12, 20)
        ..quadraticBezierTo(20, 20, 21, 12)
        ..close();
      final rice = Path()
        ..moveTo(5, 12)
        ..quadraticBezierTo(5, 9, 8, 9)
        ..quadraticBezierTo(8.4, 6.5, 11, 7.5)
        ..quadraticBezierTo(13, 5.5, 15, 8)
        ..quadraticBezierTo(18.5, 7.6, 19, 12);
      canvas.drawPath(bowl, paint);
      canvas.drawPath(rice, paint);
      canvas.drawLine(const Offset(9, 22), const Offset(15, 22), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FoodCategoryIconPainter oldDelegate) =>
      oldDelegate.chicken != chicken || oldDelegate.color != color;
}

class _ProductGrid extends StatelessWidget {
  const _ProductGrid({required this.viewModel, required this.mode});
  final UniversalKioskViewModel viewModel;
  final BusinessMode mode;

  @override
  Widget build(BuildContext context) {
    if (viewModel.isLoading) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (viewModel.visibleProducts.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Text(
            'No matches in this category. Try another category or search.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final viewport = MediaQuery.sizeOf(context).width;
        final preferred = viewport > 1160
            ? 4
            : viewport > 900
            ? 3
            : 2;
        final scaled = MediaQuery.textScalerOf(context).scale(17) / 17;
        final minimumWidth = 168 * scaled.clamp(1, 1.4);
        final fit = ((constraints.crossAxisExtent + 14) / (minimumWidth + 14))
            .floor()
            .clamp(1, 4);
        final count = preferred.clamp(1, fit);
        final width = (constraints.crossAxisExtent - (count - 1) * 14) / count;
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: 8),
          sliver: SliverGrid(
            key: const Key('productCatalogGrid'),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: count,
              mainAxisExtent: width + 26 + 148 * scaled,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final product = viewModel.visibleProducts[index];
              return _ProductCard(
                product: product,
                onTap: () => viewModel.selectProduct(product),
              );
            }, childCount: viewModel.visibleProducts.length),
          ),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});
  final UniversalProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
      side: const BorderSide(color: UniversalColors.line),
    ),
    child: InkWell(
      key: Key('product-${product.id}'),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 1, child: _ProductArtwork(product: product)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: UniversalColors.ink,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Expanded(
                    child: Text(
                      product.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: UniversalColors.muted,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              formatMoney(product.priceMinor),
                              style: UniversalType.price,
                            ),
                            if (product.mode != BusinessMode.services &&
                                product.durationMinutes != null)
                              Text(
                                '${product.durationMinutes} min',
                                style: UniversalType.metadata,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: onTap,
                        tooltip: 'Customize ${product.name}',
                        style: IconButton.styleFrom(
                          backgroundColor: UniversalColors.orangeSoft,
                          foregroundColor: UniversalColors.orangeDark,
                        ),
                        icon: const Icon(Icons.add, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ProductArtwork extends StatelessWidget {
  const _ProductArtwork({required this.product});
  final UniversalProduct product;

  @override
  Widget build(BuildContext context) {
    final reference = SalonReference.forProduct(product);
    if (reference != null) return SalonReferenceImage(reference: reference);
    final asset = foodDemoImage(product);
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Container(
    color: switch (product.mode) {
      BusinessMode.food => UniversalColors.foodSurface,
      BusinessMode.retail => UniversalColors.retailSurface,
      BusinessMode.services => UniversalColors.servicesSurface,
    },
    alignment: Alignment.center,
    child: Icon(
      _categoryIcon(product.category, product.mode),
      size: 54,
      color: switch (product.mode) {
        BusinessMode.food => UniversalColors.foodIcon,
        BusinessMode.retail => UniversalColors.retailIcon,
        BusinessMode.services => UniversalColors.servicesIcon,
      },
    ),
  );
}

class _ProductDetailScreen extends StatefulWidget {
  const _ProductDetailScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  State<_ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<_ProductDetailScreen> {
  int _quantity = 1;
  String _selection = 'Original';
  final Set<String> _selectedAddOns = {};
  late final TextEditingController _remark;

  @override
  void initState() {
    super.initState();
    final product = widget.viewModel.selectedProduct;
    final editing = widget.viewModel.editingLine;
    _quantity = editing?.quantity ?? 1;
    _selection =
        editing?.variant?.name ??
        (product?.variants.isNotEmpty == true
            ? product!.variants.first.name
            : 'Standard');
    _selectedAddOns.addAll(editing?.addOns.map((option) => option.name) ?? []);
    _remark = TextEditingController(text: editing?.remark ?? '');
  }

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.viewModel.selectedProduct;
    if (product == null) return const SizedBox.shrink();
    final selectedVariant = product.variants
        .where((option) => option.name == _selection)
        .firstOrNull;
    final selectedAddOns = product.addOns
        .where((option) => _selectedAddOns.contains(option.name))
        .toList();
    final detailTotal =
        (product.priceMinor +
            (selectedVariant?.surchargeMinor ?? 0) +
            selectedAddOns.fold<int>(
              0,
              (sum, option) => sum + option.surchargeMinor,
            )) *
        _quantity;
    return _CenteredFlow(
      maxWidth: 840,
      child: SingleChildScrollView(
        child: _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Breadcrumb(
                label: product.mode == BusinessMode.food
                    ? 'Food menu'
                    : 'Item options',
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final split =
                      constraints.maxWidth >= 420 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.5;
                  final photoSize = split
                      ? (constraints.maxWidth * .32).clamp(120.0, 210.0)
                      : (constraints.maxWidth * .55).clamp(100.0, 190.0);
                  final visual = SizedBox.square(
                    key: const Key('productDetailPhoto'),
                    dimension: photoSize,
                    child: _ProductArtwork(product: product),
                  );
                  final summary = _ProductSummary(product: product);
                  return split
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            visual,
                            const SizedBox(width: 24),
                            Expanded(child: summary),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(child: visual),
                            const SizedBox(height: 20),
                            summary,
                          ],
                        );
                },
              ),
              const SizedBox(height: 22),
              _ProductDetails(
                key: const Key('productDetailControls'),
                editing: widget.viewModel.editingLine != null,
                customizable:
                    product.variants.isNotEmpty || product.addOns.isNotEmpty,
                selection: _selection,
                quantity: _quantity,
                variants: product.variants,
                addOns: product.addOns,
                selectedAddOns: _selectedAddOns,
                remarkController: _remark,
                totalMinor: detailTotal,
                onSelection: (value) => setState(() => _selection = value),
                onToggleAddOn: (option, selected) => setState(() {
                  if (selected) {
                    _selectedAddOns.add(option.name);
                  } else {
                    _selectedAddOns.remove(option.name);
                  }
                }),
                onQuantity: (value) => setState(() => _quantity = value),
                onAdd: () => widget.viewModel.addSelectedProduct(
                  quantity: _quantity,
                  optionLabel: _selection,
                  variant: selectedVariant,
                  addOns: selectedAddOns,
                  remark: _remark.text,
                ),
                onBack: widget.viewModel.goBack,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductSummary extends StatelessWidget {
  const _ProductSummary({required this.product});
  final UniversalProduct product;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('productDetailSummary'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        product.category.toUpperCase(),
        style: const TextStyle(
          color: UniversalColors.orange,
          fontSize: 12,
          fontWeight: FontWeight.w900,
          letterSpacing: .8,
        ),
      ),
      const SizedBox(height: 7),
      Text(
        product.name,
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          fontSize: UniversalLayout.of(context).detailHeadingSize,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        product.description,
        style: const TextStyle(color: UniversalColors.muted, height: 1.45),
      ),
      const SizedBox(height: 15),
      Text(
        formatMoney(product.priceMinor),
        style: UniversalType.price.copyWith(fontSize: 21),
      ),
    ],
  );
}

class _ProductDetails extends StatelessWidget {
  const _ProductDetails({
    super.key,
    required this.customizable,
    this.editing = false,
    required this.selection,
    required this.quantity,
    required this.variants,
    required this.addOns,
    required this.selectedAddOns,
    required this.remarkController,
    required this.totalMinor,
    required this.onSelection,
    required this.onToggleAddOn,
    required this.onQuantity,
    required this.onAdd,
    required this.onBack,
  });

  final bool customizable;
  final bool editing;
  final String selection;
  final int quantity;
  final List<KioskOption> variants;
  final List<KioskOption> addOns;
  final Set<String> selectedAddOns;
  final TextEditingController remarkController;
  final int totalMinor;
  final ValueChanged<String> onSelection;
  final void Function(KioskOption option, bool selected) onToggleAddOn;
  final ValueChanged<int> onQuantity;
  final VoidCallback onAdd;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (customizable) ...[
        if (variants.isNotEmpty) ...[
          const Text('Choose an option', style: UniversalType.sectionHeading),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in variants)
                ChoiceChip(
                  label: Text(
                    option.surchargeMinor == 0
                        ? option.name
                        : '${option.name} (+${formatMoney(option.surchargeMinor)})',
                  ),
                  selected: selection == option.name,
                  onSelected: (_) => onSelection(option.name),
                ),
            ],
          ),
        ],
        if (addOns.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text('Add-ons', style: UniversalType.sectionHeading),
          const SizedBox(height: 7),
          for (final option in addOns)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: selectedAddOns.contains(option.name),
              activeColor: UniversalColors.orange,
              onChanged: (selected) => onToggleAddOn(option, selected ?? false),
              title: Text(option.name, style: const TextStyle(fontSize: 16)),
              subtitle: option.surchargeMinor == 0
                  ? null
                  : Text('+ ${formatMoney(option.surchargeMinor)}'),
            ),
        ],
      ],
      const SizedBox(height: 18),
      TextField(
        style: UniversalType.input,
        controller: remarkController,
        maxLines: 2,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Remarks (optional)',
          hintText: 'e.g. No ice, gift message',
          prefixIcon: Icon(Icons.edit_note_outlined),
        ),
      ),
      const SizedBox(height: 22),
      SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            const Text(
              'Quantity',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            _QuantityStepper(quantity: quantity, onChanged: onQuantity),
          ],
        ),
      ),
      const SizedBox(height: 24),
      LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 350
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SecondaryActionButton(
                    label: 'Back',
                    onPressed: onBack,
                    icon: Icons.arrow_back,
                  ),
                  const SizedBox(height: 10),
                  PrimaryActionButton(
                    label:
                        '${editing ? 'Save changes' : 'Add to order'} · ${formatMoney(totalMinor)}',
                    onPressed: onAdd,
                    expanded: true,
                  ),
                ],
              )
            : Row(
                children: [
                  SecondaryActionButton(
                    label: 'Back',
                    onPressed: onBack,
                    icon: Icons.arrow_back,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryActionButton(
                      label:
                          '${editing ? 'Save changes' : 'Add to order'} · ${formatMoney(totalMinor)}',
                      onPressed: onAdd,
                      expanded: true,
                    ),
                  ),
                ],
              ),
      ),
    ],
  );
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.quantity, required this.onChanged});

  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: UniversalColors.line),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: quantity > 1 ? () => onChanged(quantity - 1) : null,
          icon: const Icon(Icons.remove, size: 18),
        ),
        SizedBox(
          width: 25,
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontFeatures: UniversalType.figures,
            ),
          ),
        ),
        IconButton(
          onPressed: () => onChanged(quantity + 1),
          icon: const Icon(Icons.add, size: 18, color: UniversalColors.orange),
        ),
      ],
    ),
  );
}

String _lineDetails(CartLine line) => [
  if (line.product.mode == BusinessMode.retail &&
      line.product.variants.isEmpty &&
      line.product.description.isNotEmpty)
    line.product.description,
  if (line.variant != null)
    '${line.variant!.name}${line.variant!.surchargeMinor > 0 ? ' (+${formatMoney(line.variant!.surchargeMinor)})' : ''}',
  for (final option in line.addOns)
    'Add-on: ${option.name}${option.surchargeMinor > 0 ? ' (+${formatMoney(option.surchargeMinor)})' : ''}',
  if (line.isService) 'Category: ${line.product.category}',
  if (!line.isService) 'Quantity: ${line.quantity}',
  if (line.remark.isNotEmpty) 'Remarks: ${line.remark}',
].join('\n');

class _OrderSummaryScreen extends StatelessWidget {
  const _OrderSummaryScreen({required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    alignment: Alignment.center,
    maxWidth: 820,
    child: SingleChildScrollView(
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeading(
              title: viewModel.activeMode == BusinessMode.services
                  ? 'Service summary'
                  : 'Order summary',
              subtitle: 'Review your selections before continuing.',
            ),
            const SizedBox(height: 24),
            if (viewModel.tableNumber.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'Dine-in · Table ${viewModel.tableNumber}',
                  style: const TextStyle(
                    color: UniversalColors.orange,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (viewModel.cart.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Your selection is empty. Continue browsing to add an item.',
                ),
              )
            else ...[
              for (final line in viewModel.cart) ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 410;
                    final details = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.product.name,
                          style: UniversalType.sectionHeading.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            fontVariations: const [FontVariation('wght', 650)],
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _lineDetails(line),
                          style: const TextStyle(
                            fontSize: 14,
                            color: UniversalColors.muted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    );
                    final actions = Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatMoney(line.product.priceMinor),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontFeatures: UniversalType.figures,
                          ),
                        ),
                        if (line.quantity > 1)
                          const Text(
                            'each',
                            style: TextStyle(
                              fontSize: 12,
                              color: UniversalColors.muted,
                            ),
                          ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (line.product.id != retailPaperBag.id)
                              IconButton(
                                tooltip: 'Edit ${line.product.name}',
                                onPressed: () => viewModel.editLine(line),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                              ),
                            IconButton(
                              tooltip: 'Remove ${line.product.name}',
                              onPressed: () => viewModel.removeLine(line),
                              icon: const Icon(Icons.delete_outline, size: 18),
                            ),
                          ],
                        ),
                      ],
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 64,
                                height: 64,
                                child: _ProductArtwork(product: line.product),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: details),
                            if (!narrow) ...[
                              const SizedBox(width: 14),
                              actions,
                            ],
                          ],
                        ),
                        if (narrow)
                          Align(
                            alignment: Alignment.centerRight,
                            child: actions,
                          ),
                      ],
                    );
                  },
                ),
                const Divider(height: 26),
              ],
              _PriceBreakdown(viewModel: viewModel),
            ],
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 10,
              children: [
                SecondaryActionButton(
                  label: viewModel.activeMode == BusinessMode.retail
                      ? 'Scan more items'
                      : 'Continue browsing',
                  onPressed: viewModel.continueBrowsing,
                ),
                PrimaryActionButton(
                  label: 'Proceed to payment',
                  icon: Icons.point_of_sale_outlined,
                  onPressed: viewModel.cart.isEmpty
                      ? null
                      : viewModel.startPayment,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _PriceBreakdown extends StatelessWidget {
  const _PriceBreakdown({required this.viewModel});
  final UniversalKioskViewModel viewModel;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      _SummaryDetailRow(
        label: 'Base subtotal',
        value: formatMoney(viewModel.baseSubtotalMinor),
      ),
      if (viewModel.variantTotalMinor > 0)
        _SummaryDetailRow(
          label: 'Variant charges',
          value: formatMoney(viewModel.variantTotalMinor),
        ),
      if (viewModel.addOnTotalMinor > 0)
        _SummaryDetailRow(
          label: 'Add-ons',
          value: formatMoney(viewModel.addOnTotalMinor),
        ),
      _SummaryDetailRow(
        label: 'Item subtotal',
        value: formatMoney(viewModel.amounts.subtotalMinor),
      ),
      _SummaryDetailRow(
        label:
            'Demo tax (${KioskCheckoutCharges.rateLabel(viewModel.amounts.charges.taxBasisPoints)}%)',
        value: formatMoney(viewModel.amounts.taxMinor),
      ),
      _SummaryDetailRow(
        label:
            'Service charge (${KioskCheckoutCharges.rateLabel(viewModel.amounts.charges.serviceBasisPoints)}%)',
        value: formatMoney(viewModel.amounts.serviceMinor),
      ),
      const Divider(height: 22),
      _SummaryDetailRow(
        label: 'Total',
        value: formatMoney(viewModel.totalMinor),
        emphasized: true,
      ),
    ],
  );
}

class _PaymentScreen extends StatefulWidget {
  const _PaymentScreen({required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  State<_PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<_PaymentScreen> {
  DemoPaymentMethod _selected = DemoPaymentMethod.payAtCounter;

  UniversalKioskViewModel get viewModel => widget.viewModel;

  List<DemoPaymentMethod> get _methods =>
      viewModel.activeMode == BusinessMode.services
      ? const [DemoPaymentMethod.payAtCounter]
      : DemoPaymentMethod.values;

  String get _confirmLabel => switch (_selected) {
    DemoPaymentMethod.card => 'Simulate card approval',
    DemoPaymentMethod.qr => 'Simulate QR payment',
    DemoPaymentMethod.payAtCounter =>
      viewModel.hasBooking ? 'Confirm booking' : 'Confirm order',
  };

  Key get _confirmKey => switch (_selected) {
    DemoPaymentMethod.card => const Key('confirmCardPaymentButton'),
    DemoPaymentMethod.qr => const Key('confirmQrPaymentButton'),
    DemoPaymentMethod.payAtCounter => const Key('confirmPayAtCounterButton'),
  };

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    alignment: Alignment.center,
    maxWidth: 820,
    child: SingleChildScrollView(
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeading(
              title: 'Payment method',
              subtitle: 'Choose how you would like to complete this order.',
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final tiles = [
                  for (final method in _methods)
                    _PaymentMethodTile(
                      method: method,
                      selected: _selected == method,
                      onTap: () => setState(() => _selected = method),
                    ),
                ];
                if (constraints.maxWidth >= 680 && tiles.length > 1) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var index = 0; index < tiles.length; index++) ...[
                        if (index > 0) const SizedBox(width: 10),
                        Expanded(child: tiles[index]),
                      ],
                    ],
                  );
                }
                return Column(
                  children: [
                    for (var index = 0; index < tiles.length; index++) ...[
                      if (index > 0) const SizedBox(height: 10),
                      tiles[index],
                    ],
                  ],
                );
              },
            ),
            if (_selected != DemoPaymentMethod.payAtCounter) ...[
              const SizedBox(height: 18),
              _ElectronicPaymentPanel(
                method: _selected,
                totalMinor: viewModel.totalMinor,
                orderNumber: viewModel.orderNumber,
              ),
            ],
            const SizedBox(height: 22),
            _PriceBreakdown(viewModel: viewModel),
            const SizedBox(height: 24),
            Text(
              _selected.isElectronicallyPaid
                  ? 'Demo payment only. No bank, card terminal, QR provider or payment gateway is connected, so no real funds are deducted.'
                  : 'Pay the displayed amount to the cashier. Tax and service charge are calculated locally for this demo.',
              key: const Key('paymentDemoNotice'),
              style: UniversalType.metadata,
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 10,
              children: [
                SecondaryActionButton(
                  label: 'Back to review',
                  onPressed: viewModel.openSummary,
                ),
                PrimaryActionButton(
                  key: _confirmKey,
                  label: _confirmLabel,
                  icon: _selected == DemoPaymentMethod.qr
                      ? Icons.qr_code_2
                      : _selected == DemoPaymentMethod.card
                      ? Icons.credit_card
                      : Icons.check,
                  onPressed: () =>
                      viewModel.completePayment(paymentMethod: _selected),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _PaymentMethodTile extends StatelessWidget {
  const _PaymentMethodTile({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final DemoPaymentMethod method;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (method) {
    DemoPaymentMethod.payAtCounter => Icons.point_of_sale_outlined,
    DemoPaymentMethod.card => Icons.credit_card,
    DemoPaymentMethod.qr => Icons.qr_code_2,
  };

  String get _description => switch (method) {
    DemoPaymentMethod.payAtCounter =>
      'Pay the cashier using your order number.',
    DemoPaymentMethod.card => 'Debit, credit, tap, insert or swipe.',
    DemoPaymentMethod.qr => 'Scan the kiosk QR with your payment app.',
  };

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? UniversalColors.counterSurface : Colors.white,
    shape: RoundedRectangleBorder(
      side: BorderSide(
        color: selected ? UniversalColors.selectedBorder : UniversalColors.line,
        width: selected ? 2 : 1,
      ),
      borderRadius: BorderRadius.circular(14),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: ValueKey('paymentMethod-${method.name}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_icon, color: UniversalColors.orange, size: 25),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    method.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: UniversalColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(_description, style: UniversalType.metadata),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? UniversalColors.orange : UniversalColors.muted,
              size: 21,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ElectronicPaymentPanel extends StatelessWidget {
  const _ElectronicPaymentPanel({
    required this.method,
    required this.totalMinor,
    required this.orderNumber,
  });

  final DemoPaymentMethod method;
  final int totalMinor;
  final int orderNumber;

  @override
  Widget build(BuildContext context) {
    if (method == DemoPaymentMethod.card) {
      return Container(
        key: const Key('cardPaymentPanel'),
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: UniversalColors.orangeSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.contactless_outlined, color: UniversalColors.orange),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Use the card terminal to tap, insert or swipe. For this local demo, use the button below to simulate approval.',
                style: TextStyle(height: 1.45),
              ),
            ),
          ],
        ),
      );
    }
    final payload =
        'MYSZTECH-DEMO|ORDER=$orderNumber|AMOUNT=$totalMinor|CURRENCY=MYR';
    return Container(
      key: const Key('qrPaymentPanel'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: UniversalColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Text('Scan to pay', style: UniversalType.sectionHeading),
          const SizedBox(height: 6),
          Text(
            formatMoney(totalMinor),
            style: UniversalType.price.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 14),
          Semantics(
            label: 'Demo QR payment code',
            image: true,
            child: BarcodeWidget(
              key: const Key('demoPaymentQr'),
              barcode: Barcode.qrCode(),
              data: payload,
              width: 190,
              height: 190,
              padding: const EdgeInsets.all(10),
              backgroundColor: Colors.white,
              drawText: false,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Demo QR only · No real payment request is created.',
            textAlign: TextAlign.center,
            style: UniversalType.metadata,
          ),
        ],
      ),
    );
  }
}

class _SummaryDetailRow extends StatelessWidget {
  const _SummaryDetailRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });
  final String label;
  final String value;
  final bool emphasized;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: emphasized ? UniversalColors.ink : UniversalColors.muted,
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          fit: FlexFit.tight,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: UniversalColors.ink,
              fontWeight: emphasized ? FontWeight.w900 : FontWeight.w600,
              fontSize: emphasized ? 20 : 16,
              fontFeatures: UniversalType.figures,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ServiceBookingScreen extends StatefulWidget {
  const _ServiceBookingScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  State<_ServiceBookingScreen> createState() => _ServiceBookingScreenState();
}

class _ServiceBookingScreenState extends State<_ServiceBookingScreen> {
  final Set<String> _selectedAddOns = {};
  String? _variantName;
  late final TextEditingController _remark;

  @override
  void initState() {
    super.initState();
    final editing = widget.viewModel.editingLine;
    _variantName = editing?.variant?.name;
    _selectedAddOns.addAll(editing?.addOns.map((option) => option.name) ?? []);
    _remark = TextEditingController(text: editing?.remark ?? '');
  }

  @override
  void dispose() {
    _remark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.viewModel.selectedProduct;
    if (service == null) return const SizedBox.shrink();
    final variant = service.variants
        .where((option) => option.name == _variantName)
        .firstOrNull;
    final addOns = service.addOns
        .where((option) => _selectedAddOns.contains(option.name))
        .toList();
    return _CenteredFlow(
      maxWidth: 850,
      child: SingleChildScrollView(
        child: _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Breadcrumb(label: 'Services catalog'),
              const SizedBox(height: 20),
              Row(
                children: [
                  SizedBox(
                    width: 94,
                    height: 94,
                    child: _ProductArtwork(product: service),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.name,
                          style: UniversalType.heading.copyWith(
                            fontSize: UniversalLayout.of(
                              context,
                            ).detailHeadingSize,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          service.description,
                          style: const TextStyle(color: UniversalColors.muted),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          formatMoney(service.priceMinor),
                          style: UniversalType.price,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              if (SalonReference.forProduct(service) != null) ...[
                SecondaryActionButton(
                  key: const Key('viewServiceReferenceButton'),
                  label: 'View style reference',
                  icon: Icons.photo_outlined,
                  onPressed: () => showSalonReference(
                    context,
                    SalonReference.forProduct(service)!,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              const Text(
                'Choose one service per category. No appointment needed.',
                style: UniversalType.metadata,
              ),
              if (widget.viewModel.serviceForCategory(service.category)
                  case final current?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Selected in ${service.category}: ${current.product.name}. Saving this selection replaces only that category.',
                    style: UniversalType.metadata,
                  ),
                ),
              if (service.variants.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text(
                  service.hasHairLengthPricing
                      ? 'Hair length'
                      : 'Service options',
                  style: UniversalType.sectionHeading,
                ),
                const SizedBox(height: 10),
                if (service.hasHairLengthPricing)
                  SalonHairLengthOptions(
                    options: service.variants,
                    basePriceMinor: service.priceMinor,
                    selectedName: _variantName,
                    onSelected: (name) => setState(() => _variantName = name),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in service.variants)
                        ChoiceChip(
                          label: Text(
                            '${option.name} · ${formatMoney(service.priceMinor + option.surchargeMinor)}',
                          ),
                          selected: _variantName == option.name,
                          onSelected: (_) =>
                              setState(() => _variantName = option.name),
                        ),
                    ],
                  ),
              ],
              if (service.addOns.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('Add-ons', style: UniversalType.sectionHeading),
                for (final option in service.addOns)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _selectedAddOns.contains(option.name),
                    activeColor: UniversalColors.orange,
                    onChanged: (selected) => setState(() {
                      if (selected ?? false) {
                        _selectedAddOns.add(option.name);
                      } else {
                        _selectedAddOns.remove(option.name);
                      }
                    }),
                    title: Text(option.name),
                    subtitle: option.surchargeMinor == 0
                        ? null
                        : Text('+ ${formatMoney(option.surchargeMinor)}'),
                  ),
              ],
              const SizedBox(height: 16),
              TextField(
                style: UniversalType.input,
                controller: _remark,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Remarks (optional)',
                  prefixIcon: Icon(Icons.edit_note_outlined),
                ),
              ),
              const SizedBox(height: 30),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 10,
                children: [
                  SecondaryActionButton(
                    label: 'Back',
                    onPressed: widget.viewModel.goBack,
                    icon: Icons.arrow_back,
                  ),
                  const SizedBox(width: 10),
                  PrimaryActionButton(
                    key: const Key('addServiceButton'),
                    label: service.variants.isNotEmpty && variant == null
                        ? 'Choose an option to continue'
                        : widget.viewModel.editingLine != null
                        ? 'Save changes'
                        : 'Add service · ${formatMoney(service.priceMinor + (variant?.surchargeMinor ?? 0) + addOns.fold<int>(0, (sum, option) => sum + option.surchargeMinor))}',
                    onPressed: service.variants.isNotEmpty && variant == null
                        ? null
                        : () => widget.viewModel.addSelectedProduct(
                            variant: variant,
                            addOns: addOns,
                            remark: _remark.text,
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuccessScreen extends StatelessWidget {
  const _SuccessScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    alignment: Alignment.center,
    maxWidth: 640,
    child: SingleChildScrollView(
      child: _Panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(
                color: UniversalColors.greenSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check,
                color: UniversalColors.success,
                size: 47,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              viewModel.hasBooking ? 'Booking received!' : 'Order received!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontSize: UniversalLayout.of(context).headingSize,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Thank you for ordering with us.',
              style: TextStyle(color: UniversalColors.muted),
            ),
            const SizedBox(height: 25),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 20),
              decoration: BoxDecoration(
                color: UniversalColors.orangeSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    viewModel.hasBooking
                        ? 'YOUR BOOKING REFERENCE'
                        : 'YOUR ORDER REFERENCE',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: UniversalColors.muted,
                      letterSpacing: .8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    viewModel.reference ??
                        'ORD-${viewModel.orderNumber.toString().padLeft(4, '0')}',
                    style: const TextStyle(
                      color: UniversalColors.orangeDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 36,
                      fontFeatures: UniversalType.figures,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    viewModel
                                .receiptSnapshot
                                ?.paymentMethod
                                .isElectronicallyPaid ==
                            true
                        ? 'Payment approved · Demo transaction.'
                        : 'Payment pending · Please proceed to the cashier.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: UniversalColors.orangeDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _SummaryDetailRow(
              label:
                  viewModel
                          .receiptSnapshot
                          ?.paymentMethod
                          .isElectronicallyPaid ==
                      true
                  ? 'Amount paid (demo)'
                  : 'Amount due',
              value: formatMoney(viewModel.totalMinor),
              emphasized: true,
            ),
            const SizedBox(height: 12),
            Text(
              viewModel.activeMode == BusinessMode.services
                  ? viewModel.cart
                        .map(
                          (line) =>
                              '${line.product.name}\n${_lineDetails(line)}',
                        )
                        .join('\n\n')
                  : '${viewModel.orderType?.label ?? 'Order'}${viewModel.tableNumber.isEmpty ? '' : ' · Table ${viewModel.tableNumber}'}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: UniversalColors.muted,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            if (viewModel.receiptEnabled) ...[
              SecondaryActionButton(
                label: 'View receipt',
                icon: Icons.receipt_long_outlined,
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierColor: UniversalColors.dialogBarrier,
                  builder: (context) => _ReceiptDialog(viewModel: viewModel),
                ),
              ),
              const SizedBox(height: 10),
            ],
            PrimaryActionButton(
              key: const Key('startNewUniversalOrderButton'),
              label: 'Back to home',
              onPressed: viewModel.startNewOrder,
              expanded: true,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ReceiptDialog extends StatelessWidget {
  const _ReceiptDialog({required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final receipt = viewModel.receiptSnapshot;
    if (receipt == null) return const SizedBox.shrink();
    return KioskReceiptDialog(
      receipt: receipt,
      paperWidth: viewModel.printerSettings.paperWidth,
    );
  }
}

class _AdminWelcomeScreen extends StatelessWidget {
  const _AdminWelcomeScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    maxWidth: 720,
    child: SingleChildScrollView(
      child: _Panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: UniversalColors.orangeSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.settings_suggest_outlined,
                color: UniversalColors.orange,
                size: 34,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              viewModel.isUpgradingLegacySetup
                  ? 'Upgrade existing kiosk'
                  : viewModel.isActivated
                  ? 'Staff Settings'
                  : 'Set up this kiosk',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontSize: UniversalLayout.of(context).detailHeadingSize,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              viewModel.isUpgradingLegacySetup
                  ? 'Your saved business details and catalogue have been kept. Review them and create a six-digit staff PIN to finish upgrading. Nothing changes until you save and activate.'
                  : 'Add your business details and choose the experience your customers will use.',
              textAlign: TextAlign.center,
              style: TextStyle(color: UniversalColors.muted, height: 1.45),
            ),
            const SizedBox(height: 28),
            PrimaryActionButton(
              key: const Key('setupGetStartedButton'),
              label: viewModel.isUpgradingLegacySetup
                  ? 'Review saved setup'
                  : viewModel.isActivated
                  ? 'Edit configuration'
                  : 'Get started',
              onPressed: () => viewModel.openAdminStep(
                viewModel.isUpgradingLegacySetup
                    ? UniversalScreen.adminReview
                    : UniversalScreen.adminBusinessInfo,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _BusinessInformationScreen extends StatefulWidget {
  const _BusinessInformationScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  State<_BusinessInformationScreen> createState() =>
      _BusinessInformationScreenState();
}

class _BusinessInformationScreenState
    extends State<_BusinessInformationScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  StaffFormAutosave? _autoSave;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.viewModel.businessName);
    _email = TextEditingController(text: widget.viewModel.companyEmail);
    _phone = TextEditingController(text: widget.viewModel.phone);
    _address = TextEditingController(text: widget.viewModel.businessLocation);
    if (widget.viewModel.isStaffWorkspace) {
      _autoSave = StaffFormAutosave(widget.viewModel, _applyAutomatically);
    }
  }

  bool _applyAutomatically() {
    if (!(_form.currentState?.validate() ?? false)) return false;
    widget.viewModel.updateBusinessInformation(
      name: _name.text,
      email: _email.text,
      phone: _phone.text,
      address: _address.text,
      stayOnPage: true,
    );
    return !widget.viewModel.hasPendingFormEdits;
  }

  @override
  void dispose() {
    _autoSave?.dispose();
    for (final controller in [_name, _email, _phone, _address]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminFrame(
    title: 'Business information',
    subtitle: 'These details identify your kiosk and appear on the receipt.',
    child: Form(
      key: _form,
      onChanged: () => _autoSave?.changed(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth >= 560
                  ? (constraints.maxWidth - 16) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: width,
                    child: TextFormField(
                      style: UniversalType.input,
                      key: const Key('businessNameField'),
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Business name',
                      ),
                      validator: (value) => (value?.trim().isEmpty ?? true)
                          ? 'Enter a business name.'
                          : null,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: TextFormField(
                      style: UniversalType.input,
                      key: const Key('companyEmailField'),
                      controller: _email,
                      decoration: const InputDecoration(
                        labelText: 'Company email',
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) =>
                          RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          ).hasMatch(value?.trim() ?? '')
                          ? null
                          : 'Enter a valid email address.',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: TextFormField(
                      style: UniversalType.input,
                      controller: _phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone number (optional)',
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: TextFormField(
                      style: UniversalType.input,
                      controller: _address,
                      decoration: const InputDecoration(
                        labelText: 'Business address (optional)',
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (!widget.viewModel.isStaffWorkspace) ...[
            const SizedBox(height: 26),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 10,
              children: [
                SecondaryActionButton(
                  label: widget.viewModel.isStaffWorkspace ? 'Cancel' : 'Back',
                  onPressed: widget.viewModel.goBack,
                ),
                PrimaryActionButton(
                  label: widget.viewModel.isStaffWorkspace
                      ? 'Apply changes'
                      : 'Continue',
                  icon: null,
                  onPressed: () {
                    if (!_form.currentState!.validate()) return;
                    widget.viewModel.updateBusinessInformation(
                      name: _name.text,
                      email: _email.text,
                      phone: _phone.text,
                      address: _address.text,
                    );
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

class _BusinessModeScreen extends StatelessWidget {
  const _BusinessModeScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) => _AdminFrame(
    title: 'Choose a business mode',
    subtitle: 'This decides what customers can do on the kiosk.',
    child: Column(
      children: [
        for (final option in [
          BusinessMode.food,
          BusinessMode.retail,
          BusinessMode.services,
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AdminModeTile(
              key: ValueKey('business-mode-${option.name}'),
              mode: option,
              selected: option == viewModel.configuredMode,
              onTap: viewModel.isModeAvailable(option)
                  ? () => viewModel.setConfiguredMode(option)
                  : null,
            ),
          ),
        if (!viewModel.isStaffWorkspace) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: [
              SecondaryActionButton(
                label: 'Back',
                icon: Icons.arrow_back,
                onPressed: viewModel.goBack,
              ),
              const SizedBox(width: 10),
              PrimaryActionButton(
                label: viewModel.isStaffWorkspace
                    ? 'Apply changes'
                    : 'Continue',
                onPressed: viewModel.isModeAvailable(viewModel.configuredMode)
                    ? viewModel.continueAdminMode
                    : null,
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _AdminModeTile extends StatelessWidget {
  const _AdminModeTile({
    super.key,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final BusinessMode mode;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, description, color, surface) = switch (mode) {
      BusinessMode.food => (
        Icons.restaurant_outlined,
        'Menus, dine-in, takeaway and counter payment.',
        UniversalColors.foodIcon,
        UniversalColors.foodSurface,
      ),
      BusinessMode.retail => (
        Icons.shopping_bag_outlined,
        'Product catalogues and counter checkout.',
        UniversalColors.retailIcon,
        UniversalColors.retailSurface,
      ),
      BusinessMode.services => (
        Icons.content_cut_outlined,
        'Salon services, one selection per category.',
        UniversalColors.servicesIcon,
        UniversalColors.servicesSurface,
      ),
    };
    return Material(
      color: selected ? UniversalColors.adminSelectedSurface : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected
                  ? UniversalColors.adminSelectedBorder
                  : UniversalColors.line,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: surface,
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      onTap == null
                          ? '${mode.label} · Coming soon'
                          : mode.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontFeatures: UniversalType.figures,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      onTap == null
                          ? 'This mode is on hold and cannot be activated yet.'
                          : description,
                      style: const TextStyle(
                        fontSize: 14,
                        color: UniversalColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selected
                    ? UniversalColors.orange
                    : UniversalColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminCatalogScreen extends StatefulWidget {
  const _AdminCatalogScreen({required this.viewModel});
  final UniversalKioskViewModel viewModel;
  @override
  State<_AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends State<_AdminCatalogScreen> {
  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final mode = vm.configuredMode;
    final entries = vm.catalogForMode(mode);
    final categories = vm.categoriesForMode(mode);
    return _AdminFrame(
      title: 'Set up your catalog',
      subtitle: 'Manage the categories and selections shown on the kiosk.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mode == BusinessMode.retail) ...[
            const Text(
              'Assign a unique printed barcode to each physical SKU. Items with no variants scan straight into the basket. Items with variants ask for size/colour first.',
              style: UniversalType.metadata,
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SecondaryActionButton(
                key: const Key('addCategoryButton'),
                label: 'Add category',
                icon: Icons.add,
                onPressed: () => _showCategoryEditor(context, vm),
              ),
              SecondaryActionButton(
                key: const Key('addCatalogItemButton'),
                label: mode == BusinessMode.services
                    ? 'Add service'
                    : 'Add item',
                icon: Icons.add,
                onPressed: categories.isEmpty
                    ? () => _showCategoryEditor(context, vm)
                    : () => _showCatalogEditor(context, vm),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: categories.isEmpty ? 100 : 330,
            child: Scrollbar(
              child: ListView.builder(
                key: const Key('adminCatalogList'),
                primary: false,
                itemCount: categories.isEmpty ? 1 : categories.length,
                itemBuilder: (context, index) {
                  if (categories.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Add a category to start building your catalog.',
                      ),
                    );
                  }
                  final category = categories[index];
                  final items = entries
                      .where((item) => item.category == category)
                      .toList();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      border: Border.all(color: UniversalColors.line),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Container(
                          color: UniversalColors.canvas,
                          padding: const EdgeInsets.only(left: 12, right: 4),
                          child: Row(
                            children: [
                              Icon(_categoryIcon(category, mode), size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  category,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Rename $category',
                                onPressed: () => _showCategoryEditor(
                                  context,
                                  vm,
                                  original: category,
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 16),
                              ),
                              IconButton(
                                tooltip: items.isEmpty
                                    ? 'Remove $category'
                                    : 'Remove items before deleting this category',
                                onPressed: items.isEmpty
                                    ? () => vm.removeCategory(category)
                                    : null,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final item in items)
                          Container(
                            padding: const EdgeInsets.only(left: 12, right: 4),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: UniversalColors.line),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: UniversalColors.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatMoney(item.priceMinor),
                                  style: UniversalType.price.copyWith(
                                    color: UniversalColors.ink,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit ${item.name}',
                                  onPressed: () => _showCatalogEditor(
                                    context,
                                    vm,
                                    item: item,
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove ${item.name}',
                                  onPressed: () =>
                                      _confirmRemoveItem(context, vm, item),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'No items in this category yet.',
                              style: TextStyle(
                                fontSize: 14,
                                color: UniversalColors.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (mode == BusinessMode.services) ...[
            const SizedBox(height: 16),
            const Text(
              'Customers choose one service per category. For hair-length pricing, use Short, Medium and Long variants; each extra price is added to the original price. No appointment schedule is used.',
              style: UniversalType.metadata,
            ),
            const SizedBox(height: 12),
            SecondaryActionButton(
              key: const Key('loadSalonDemoButton'),
              label: 'Load salon demo catalog',
              icon: Icons.content_cut,
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Replace Services catalog?'),
                    content: Text(
                      vm.isStaffWorkspace
                          ? 'Replace the Services categories and entries with the demo catalog? Custom Services entries will be removed and the confirmed change will save automatically. Food & Beverage, Retail and the staff PIN are not changed.'
                          : 'Replace the Services categories and entries in this setup draft with the demo catalog? Custom Services entries will be removed from the draft. Food & Beverage, Retail and the staff PIN are not changed.',
                    ),
                    actions: [
                      SecondaryActionButton(
                        label: 'Cancel',
                        onPressed: () => Navigator.pop(dialogContext, false),
                      ),
                      PrimaryActionButton(
                        label: 'Load demo',
                        onPressed: () => Navigator.pop(dialogContext, true),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) vm.useSalonDemoCatalog();
              },
            ),
          ],
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: [
              SecondaryActionButton(
                label: vm.isStaffWorkspace ? 'All settings' : 'Back',
                onPressed: vm.goBack,
              ),
              PrimaryActionButton(
                label: vm.isStaffWorkspace ? 'Done' : 'Continue',
                onPressed: vm.continueAdminCatalog,
                icon: null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmRemoveItem(
  BuildContext context,
  UniversalKioskViewModel vm,
  UniversalProduct item,
) async {
  final remove = await showDialog<bool>(
    context: context,
    barrierColor: UniversalColors.dialogBarrier,
    builder: (context) => AlertDialog(
      title: const Text('Remove catalog item?'),
      content: Text('Remove ${item.name} from this catalog?'),
      actions: [
        SecondaryActionButton(
          label: 'Cancel',
          onPressed: () => Navigator.pop(context, false),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (remove == true) vm.removeCatalogItem(item);
}

Future<void> _showCategoryEditor(
  BuildContext context,
  UniversalKioskViewModel vm, {
  String? original,
}) async {
  final controller = TextEditingController(text: original ?? '');
  final form = GlobalKey<FormState>();
  await showDialog<void>(
    context: context,
    barrierColor: UniversalColors.dialogBarrier,
    builder: (context) => AlertDialog(
      title: Text(original == null ? 'Add category' : 'Rename category'),
      content: Form(
        key: form,
        child: TextFormField(
          style: UniversalType.input,
          key: const Key('categoryNameField'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Category name'),
          validator: (value) {
            final name = value?.trim() ?? '';
            if (name.isEmpty) return 'Enter a category name.';
            if (name == 'All') return 'Choose another category name.';
            if (vm
                .categoriesForMode(vm.configuredMode)
                .any(
                  (entry) =>
                      entry != original &&
                      entry.toLowerCase() == name.toLowerCase(),
                )) {
              return 'This category already exists.';
            }
            return null;
          },
        ),
      ),
      actions: [
        SecondaryActionButton(
          label: 'Cancel',
          onPressed: () => Navigator.pop(context),
        ),
        PrimaryActionButton(
          icon: null,
          label: 'Save',
          onPressed: () {
            if (!form.currentState!.validate()) return;
            if (original == null) {
              vm.addCategory(controller.text);
            } else {
              vm.renameCategory(original, controller.text);
            }
            Navigator.pop(context);
          },
        ),
      ],
    ),
  );
  // Dialog fields are disposed after their route animation finishes.
}

Future<void> _showCatalogEditor(
  BuildContext context,
  UniversalKioskViewModel vm, {
  UniversalProduct? item,
}) => showDialog<void>(
  context: context,
  barrierColor: UniversalColors.dialogBarrier,
  builder: (context) => _CatalogEditorDialog(viewModel: vm, item: item),
);

class _CatalogEditorDialog extends StatefulWidget {
  const _CatalogEditorDialog({required this.viewModel, this.item});
  final UniversalKioskViewModel viewModel;
  final UniversalProduct? item;
  @override
  State<_CatalogEditorDialog> createState() => _CatalogEditorDialogState();
}

class _CatalogEditorDialogState extends State<_CatalogEditorDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _barcode;
  late final TextEditingController _price;
  late final TextEditingController _variants;
  late final TextEditingController _addOns;
  late String _category;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _name = TextEditingController(text: item?.name ?? '');
    _description = TextEditingController(text: item?.description ?? '');
    _barcode = TextEditingController(text: item?.barcode ?? '');
    _price = TextEditingController(
      text: item == null ? '' : (item.priceMinor / 100).toStringAsFixed(2),
    );
    _variants = TextEditingController(text: _optionText(item?.variants ?? []));
    _addOns = TextEditingController(text: _optionText(item?.addOns ?? []));
    _category =
        item?.category ??
        widget.viewModel
            .categoriesForMode(widget.viewModel.configuredMode)
            .first;
  }

  String _optionText(List<KioskOption> options) => options
      .map(
        (option) =>
            '${option.name} | ${(option.surchargeMinor / 100).toStringAsFixed(2)}',
      )
      .join('\n');

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _barcode,
      _price,
      _variants,
      _addOns,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _money(String value) {
    final clean = value.trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(clean)) return null;
    final parts = clean.split('.');
    return int.parse(parts[0]) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
  }

  List<KioskOption>? _options(String value) {
    if (value.trim().isEmpty) return [];
    final result = <KioskOption>[];
    for (final line in value.trim().split('\n')) {
      final parts = line.split('|');
      final price = parts.length == 2 ? _money(parts.last) : 0;
      if (parts.length > 2 || parts.first.trim().isEmpty || price == null) {
        return null;
      }
      result.add(KioskOption(name: parts.first.trim(), surchargeMinor: price));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.viewModel.configuredMode == BusinessMode.services;
    return AlertDialog(
      title: Text(
        widget.item == null
            ? services
                  ? 'Add service'
                  : 'Add item'
            : 'Edit ${services ? 'service' : 'item'}',
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  style: UniversalType.input,
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a name.'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  style: UniversalType.input,
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final category in widget.viewModel.categoriesForMode(
                      widget.viewModel.configuredMode,
                    ))
                      DropdownMenuItem(value: category, child: Text(category)),
                  ],
                  onChanged: (value) => _category = value!,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  style: UniversalType.input,
                  controller: _description,
                  decoration: const InputDecoration(labelText: 'Description'),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  style: UniversalType.input,
                  controller: _price,
                  decoration: const InputDecoration(
                    labelText: 'Original price (RM)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) => _money(value ?? '') == null
                      ? 'Enter a valid price, e.g. 15.90.'
                      : null,
                ),
                const SizedBox(height: 12),
                if (widget.viewModel.configuredMode == BusinessMode.retail) ...[
                  TextFormField(
                    key: const Key('catalogItemBarcodeField'),
                    controller: _barcode,
                    style: UniversalType.input,
                    autocorrect: false,
                    enableSuggestions: false,
                    maxLength: RetailBarcode.maxLength + 1,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Item barcode (optional)',
                      helperText:
                          'Use one code per physical SKU. Leave variants empty for direct scanning.',
                      helperMaxLines: 3,
                      counterText: '',
                      prefixIcon: Icon(Icons.barcode_reader),
                    ),
                    validator: (value) => widget.viewModel.retailBarcodeError(
                      value,
                      excludingId: widget.item?.id,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  style: UniversalType.input,
                  controller: _variants,
                  decoration: InputDecoration(
                    labelText: services
                        ? 'Hair length / service options'
                        : 'Variants',
                    helperText: 'One per line: name | extra price in RM',
                    hintText: services
                        ? 'Short | 0.00\nMedium | 10.00\nLong | 20.00'
                        : 'Regular | 0.00\nLarge | 4.00',
                  ),
                  minLines: 2,
                  maxLines: 5,
                  validator: (value) => _options(value ?? '') == null
                      ? 'Use name | price on each line.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  style: UniversalType.input,
                  controller: _addOns,
                  decoration: const InputDecoration(
                    labelText: 'Optional add-ons',
                    helperText: 'One per line: name | extra price in RM',
                    hintText: 'Extra cheese | 2.00',
                  ),
                  minLines: 2,
                  maxLines: 5,
                  validator: (value) => _options(value ?? '') == null
                      ? 'Use name | price on each line.'
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        SecondaryActionButton(
          label: 'Cancel',
          onPressed: () => Navigator.pop(context),
        ),
        PrimaryActionButton(
          icon: null,
          label: 'Save',
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final item = widget.item;
            if (item == null) {
              widget.viewModel.addCatalogItem(
                name: _name.text,
                category: _category,
                priceMinor: _money(_price.text)!,
                description: _description.text,
                barcode: widget.viewModel.configuredMode == BusinessMode.retail
                    ? _barcode.text.trim()
                    : null,
                variants: _options(_variants.text)!,
                addOns: _options(_addOns.text)!,
              );
            } else {
              widget.viewModel.updateCatalogItem(
                item.copyWith(
                  name: _name.text.trim(),
                  category: _category,
                  priceMinor: _money(_price.text)!,
                  description: _description.text.trim(),
                  barcode:
                      widget.viewModel.configuredMode == BusinessMode.retail
                      ? _barcode.text.trim()
                      : null,
                  variants: _options(_variants.text)!,
                  addOns: _options(_addOns.text)!,
                ),
              );
            }
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}

class _DisplayReceiptScreen extends StatefulWidget {
  const _DisplayReceiptScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  State<_DisplayReceiptScreen> createState() => _DisplayReceiptScreenState();
}

class _DisplayReceiptScreenState extends State<_DisplayReceiptScreen> {
  final _chargesForm = GlobalKey<FormState>();
  late final TextEditingController _taxRate;
  late final TextEditingController _serviceRate;
  late bool _receiptEnabled;
  late bool _tableEntryEnabled;
  late final TextEditingController _welcomeHeading;
  late final TextEditingController _receiptHeader;
  late final TextEditingController _receiptFooter;
  late final TextEditingController _maxTableNumber;
  StaffFormAutosave? _autoSave;
  String? _displayError;

  @override
  void initState() {
    super.initState();
    _receiptEnabled = widget.viewModel.receiptEnabled;
    _taxRate = TextEditingController(
      text: KioskCheckoutCharges.rateLabel(
        widget.viewModel.checkoutCharges.taxBasisPoints,
      ),
    );
    _serviceRate = TextEditingController(
      text: KioskCheckoutCharges.rateLabel(
        widget.viewModel.checkoutCharges.serviceBasisPoints,
      ),
    );
    _tableEntryEnabled = widget.viewModel.tableEntryEnabled;
    _welcomeHeading = TextEditingController(
      text: widget.viewModel.welcomeHeading,
    );
    _receiptHeader = TextEditingController(
      text: widget.viewModel.receiptHeader,
    );
    _receiptFooter = TextEditingController(
      text: widget.viewModel.receiptFooter,
    );
    _maxTableNumber = TextEditingController(
      text: '${widget.viewModel.maxTableNumber}',
    );
    if (widget.viewModel.isStaffWorkspace) {
      _autoSave = StaffFormAutosave(widget.viewModel, _applyAutomatically);
    }
  }

  bool _applyAutomatically() {
    final chargesValid = _chargesForm.currentState?.validate() ?? false;
    final maximum = int.tryParse(_maxTableNumber.text);
    final tableValid =
        !_tableEntryEnabled ||
        (maximum != null && maximum >= 1 && maximum <= 999);
    final textValid =
        _welcomeHeading.text.trim().isNotEmpty &&
        _receiptFooter.text.trim().isNotEmpty;
    setState(
      () => _displayError = !tableValid
          ? 'Enter a highest table number from 1 to 999.'
          : !textValid
          ? 'Welcome heading and receipt footer cannot be empty.'
          : null,
    );
    if (!chargesValid || !tableValid || !textValid) return false;
    widget.viewModel.updateDisplaySettings(
      checkoutCharges: KioskCheckoutCharges(
        taxBasisPoints: KioskCheckoutCharges.parseRate(_taxRate.text)!,
        serviceBasisPoints: KioskCheckoutCharges.parseRate(_serviceRate.text)!,
      ),
      receiptEnabled: _receiptEnabled,
      welcomeHeading: _welcomeHeading.text,
      receiptHeader: _receiptHeader.text,
      receiptFooter: _receiptFooter.text,
      tableEntryEnabled: _tableEntryEnabled,
      maxTableNumber: maximum != null && maximum >= 1 && maximum <= 999
          ? maximum
          : widget.viewModel.maxTableNumber,
      stayOnPage: true,
    );
    return !widget.viewModel.hasPendingFormEdits;
  }

  @override
  void dispose() {
    _autoSave?.dispose();
    _welcomeHeading.dispose();
    _receiptHeader.dispose();
    _receiptFooter.dispose();
    _maxTableNumber.dispose();
    _taxRate.dispose();
    _serviceRate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminFrame(
    title: 'Display and receipt',
    subtitle: 'Choose how the completed order is shown to your customers.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: UniversalColors.counterBorder),
            color: UniversalColors.counterSurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                color: UniversalColors.orange,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.viewModel.configuredMode == BusinessMode.services
                          ? 'Pay at Counter'
                          : 'Payment methods',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.viewModel.configuredMode == BusinessMode.services
                          ? 'Customers confirm at the kiosk and pay with a cashier.'
                          : 'Card, QR and counter checkout are available as local simulations.',
                      style: const TextStyle(
                        fontSize: 14,
                        color: UniversalColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.check_circle, color: UniversalColors.orange),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (widget.viewModel.isStaffWorkspace) ...[
          const Text(
            'Receipt logo & business',
            style: UniversalType.sectionHeading,
          ),
          const SizedBox(height: 10),
          Container(
            key: const Key('receiptSettingsIdentity'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: UniversalColors.canvas,
              border: Border.all(color: UniversalColors.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    kioskLogoAsset,
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                    semanticLabel: 'MYSZTECH receipt logo',
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.viewModel.businessName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Uses the MYSZTECH demo logo and saved business details.',
                        style: UniversalType.metadata,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SecondaryActionButton(
              key: const Key('receiptSettingsPreviewButton'),
              label: 'View sample receipt',
              icon: Icons.receipt_long_outlined,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => KioskReceiptDialog(
                  receipt: sampleReceipt(
                    businessName: widget.viewModel.businessName,
                    header: _receiptHeader.text,
                    footer: _receiptFooter.text,
                    charges: widget.viewModel.checkoutCharges,
                  ),
                  paperWidth: widget.viewModel.printerSettings.paperWidth,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Receipt display', style: UniversalType.sectionHeading),
          const SizedBox(height: 6),
        ],
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Show receipt',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: const Text(
            'Let customers open their receipt after confirmation.',
          ),
          activeTrackColor: UniversalColors.orange,
          value: _receiptEnabled,
          onChanged: (value) {
            setState(() => _receiptEnabled = value);
            _autoSave?.changed();
          },
        ),
        const SizedBox(height: 12),
        if (widget.viewModel.isStaffWorkspace) ...[
          const Text('Customer display', style: UniversalType.sectionHeading),
          const SizedBox(height: 10),
        ],
        TextField(
          style: UniversalType.input,
          controller: _welcomeHeading,
          onChanged: (_) => _autoSave?.changed(),
          decoration: const InputDecoration(labelText: 'Welcome heading'),
        ),
        const SizedBox(height: 12),
        if (widget.viewModel.isStaffWorkspace) ...[
          const Text('Receipt content', style: UniversalType.sectionHeading),
          const SizedBox(height: 10),
        ],
        TextField(
          style: UniversalType.input,
          controller: _receiptHeader,
          onChanged: (_) => _autoSave?.changed(),
          decoration: const InputDecoration(labelText: 'Receipt header'),
        ),
        const SizedBox(height: 12),
        TextField(
          style: UniversalType.input,
          controller: _receiptFooter,
          onChanged: (_) => _autoSave?.changed(),
          decoration: const InputDecoration(labelText: 'Receipt footer'),
        ),
        if (widget.viewModel.configuredMode == BusinessMode.food) ...[
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ask dine-in customers for a table number'),
            value: _tableEntryEnabled,
            activeTrackColor: UniversalColors.orange,
            onChanged: (value) {
              setState(() => _tableEntryEnabled = value);
              _autoSave?.changed();
            },
          ),
          if (_tableEntryEnabled)
            TextField(
              style: UniversalType.input,
              controller: _maxTableNumber,
              onChanged: (_) => _autoSave?.changed(),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Highest table number (1–999)',
              ),
            ),
        ],
        const SizedBox(height: 25),
        const Text('Demo taxes & charges', style: UniversalType.sectionHeading),
        const SizedBox(height: 8),
        const Text(
          'Optional demo rates, not official tax settings. Both apply independently to the item subtotal (including options and add-ons), rounded to the nearest sen. Use 0% to turn a charge off.',
          style: UniversalType.metadata,
        ),
        const SizedBox(height: 16),
        Form(
          key: _chargesForm,
          onChanged: () => _autoSave?.changed(),
          child: Column(
            children: [
              TextFormField(
                key: const Key('demoTaxRateField'),
                controller: _taxRate,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Demo tax rate',
                  suffixText: '%',
                ),
                validator: (value) =>
                    KioskCheckoutCharges.parseRate(value ?? '') == null
                    ? 'Enter 0–100, with up to 2 decimal places.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('demoServiceRateField'),
                controller: _serviceRate,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Service charge rate',
                  suffixText: '%',
                ),
                validator: (value) =>
                    KioskCheckoutCharges.parseRate(value ?? '') == null
                    ? 'Enter 0–100, with up to 2 decimal places.'
                    : null,
              ),
            ],
          ),
        ),
        if (_displayError != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _displayError!,
              style: const TextStyle(color: UniversalColors.validation),
            ),
          ),
        if (!widget.viewModel.isStaffWorkspace) ...[
          const SizedBox(height: 25),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: [
              SecondaryActionButton(
                label: 'Back',
                icon: Icons.arrow_back,
                onPressed: widget.viewModel.goBack,
              ),
              const SizedBox(width: 10),
              PrimaryActionButton(
                label: widget.viewModel.isStaffWorkspace
                    ? 'Apply changes'
                    : 'Continue',
                onPressed: () {
                  if (!_chargesForm.currentState!.validate()) return;
                  widget.viewModel.updateDisplaySettings(
                    checkoutCharges: KioskCheckoutCharges(
                      taxBasisPoints: KioskCheckoutCharges.parseRate(
                        _taxRate.text,
                      )!,
                      serviceBasisPoints: KioskCheckoutCharges.parseRate(
                        _serviceRate.text,
                      )!,
                    ),
                    receiptEnabled: _receiptEnabled,
                    welcomeHeading: _welcomeHeading.text,
                    receiptHeader: _receiptHeader.text,
                    receiptFooter: _receiptFooter.text,
                    tableEntryEnabled: _tableEntryEnabled,
                    maxTableNumber: int.tryParse(_maxTableNumber.text),
                  );
                },
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _ReviewActivateScreen extends StatefulWidget {
  const _ReviewActivateScreen({required this.viewModel});

  final UniversalKioskViewModel viewModel;

  @override
  State<_ReviewActivateScreen> createState() => _ReviewActivateScreenState();
}

class _ReviewActivateScreenState extends State<_ReviewActivateScreen> {
  final _pin = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final profile = viewModel.profile;
    return _AdminFrame(
      title: 'Review your setup',
      subtitle: 'Check the configuration before activating your kiosk.',
      child: Column(
        children: [
          _ReviewRow(label: 'Business name', value: profile.name),
          _ReviewRow(label: 'Company email', value: profile.email),
          _ReviewRow(label: 'Business address', value: profile.address),
          _ReviewRow(label: 'Business mode', value: profile.mode.label),
          _ReviewRow(
            label: 'Catalog',
            value: '${viewModel.catalogForMode(profile.mode).length} items',
          ),
          _ReviewRow(
            label: 'Categories',
            value: viewModel.categoriesForMode(profile.mode).join(', '),
          ),
          if (profile.mode == BusinessMode.services)
            const _ReviewRow(
              label: 'Service selections',
              value: 'One per category · No appointment required',
            ),
          if (profile.mode == BusinessMode.food)
            _ReviewRow(
              label: 'Table numbers',
              value: profile.tableEntryEnabled
                  ? '1–${profile.maxTableNumber}'
                  : 'Disabled',
            ),
          _ReviewRow(
            label: 'Payment',
            value: profile.mode == BusinessMode.services
                ? 'Pay at Counter'
                : 'Debit / Credit Card, QR, Pay at Counter',
          ),
          if (viewModel.settingsError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                viewModel.settingsError!,
                style: const TextStyle(color: UniversalColors.validation),
              ),
            ),
          _ReviewRow(
            label: 'Receipt',
            value: profile.receiptEnabled ? 'Enabled' : 'Disabled',
          ),
          if (!viewModel.isActivated) ...[
            const SizedBox(height: 24),
            const Text(
              'Create the staff PIN',
              style: UniversalType.sectionHeading,
            ),
            const SizedBox(height: 8),
            const Text(
              'Use six digits. Keep this PIN for protected Staff Settings.',
              style: TextStyle(color: UniversalColors.muted),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('createStaffPinField'),
              controller: _pin,
              style: UniversalType.input,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(labelText: 'Create staff PIN'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('confirmStaffPinField'),
              controller: _confirm,
              style: UniversalType.input,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(labelText: 'Confirm staff PIN'),
            ),
          ],
          const SizedBox(height: 26),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 10,
            children: [
              SecondaryActionButton(
                label: 'Back',
                icon: Icons.arrow_back,
                onPressed: viewModel.goBack,
              ),
              const SizedBox(width: 10),
              PrimaryActionButton(
                key: const Key('activateKioskButton'),
                label: viewModel.isSaving
                    ? 'Saving…'
                    : viewModel.isActivated
                    ? 'Save changes'
                    : 'Save & activate',
                onPressed: viewModel.isSaving
                    ? null
                    : () => viewModel.activateKiosk(
                        pin: _pin.text,
                        confirmPin: _confirm.text,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: UniversalColors.line)),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final caption = Text(
          label,
          style: const TextStyle(color: UniversalColors.muted, fontSize: 14),
        );
        final content = Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        );
        return constraints.maxWidth < 430
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [caption, const SizedBox(height: 6), content],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 160, child: caption),
                  const SizedBox(width: 12),
                  Expanded(child: content),
                ],
              );
      },
    ),
  );
}

class _AdminFrame extends StatelessWidget {
  const _AdminFrame({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => _CenteredFlow(
    maxWidth: 820,
    child: SingleChildScrollView(
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeading(title: title, subtitle: subtitle),
            const SizedBox(height: 26),
            child,
          ],
        ),
      ),
    ),
  );
}

class _CenteredFlow extends StatelessWidget {
  const _CenteredFlow({
    required this.child,
    this.maxWidth = 680,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
    key: const Key('kioskFlowRegion'),
    alignment: alignment,
    child: ConstrainedBox(
      key: const Key('kioskFlowContent'),
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Container(
      padding:
          padding ??
          EdgeInsets.all(
            constraints.maxWidth < 520
                ? 17
                : UniversalLayout.of(context).panelInset,
          ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: UniversalColors.line),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: UniversalColors.shadow,
            blurRadius: 22,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    ),
  );
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.illustrationKey,
    required this.icon,
    required this.title,
    required this.detail,
    required this.height,
    required this.onTap,
  });

  final Key illustrationKey;
  final IconData icon;
  final String title;
  final String detail;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Material(
      color: const Color(0xFFF4EAE0),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE7D9CC)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Container(
                  key: illustrationKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final diameter = (constraints.biggest.shortestSide * .55)
                          .clamp(56.0, 110.0);
                      return Center(
                        child: Container(
                          width: diameter,
                          height: diameter,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            icon,
                            size: diameter * .52,
                            color: UniversalColors.orangeDark,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Container(
                key: ValueKey('orderTypeDetails-$title'),
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(10, 16, 10, 18),
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: UniversalColors.ink,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        fontFeatures: UniversalType.figures,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.35,
                        color: UniversalColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.steps, required this.active});
  final List<String> steps;
  final int active;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const Key('kioskProgress'),
    height: 8 + MediaQuery.textScalerOf(context).scale(24),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                width: 32,
                height: 1,
                color: UniversalColors.line,
              ),
            CircleAvatar(
              radius: 12,
              backgroundColor: active == i
                  ? UniversalColors.orangeDark
                  : UniversalColors.line.withValues(alpha: .5),
              child: i < active
                  ? const Icon(
                      Icons.check,
                      size: 12,
                      color: UniversalColors.muted,
                    )
                  : Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: i == active
                            ? Colors.white
                            : UniversalColors.muted,
                      ),
                    ),
            ),
            const SizedBox(width: 7),
            Text(
              steps[i],
              style: TextStyle(
                fontSize: 14,
                fontWeight: active == i ? FontWeight.w800 : FontWeight.w500,
                color: active == i
                    ? UniversalColors.orangeDark
                    : UniversalColors.muted,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Text(
        'MYSZTECH',
        style: TextStyle(
          fontSize: 12,
          color: UniversalColors.muted,
          fontWeight: FontWeight.w800,
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 7),
        child: Icon(
          Icons.chevron_right,
          size: 14,
          color: UniversalColors.muted,
        ),
      ),
      Flexible(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: UniversalColors.orangeDark,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class _RecoveryScreen extends StatelessWidget {
  const _RecoveryScreen({required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _TopBar(viewModel: viewModel),
      Expanded(
        child: Padding(
          padding: EdgeInsets.all(UniversalLayout.of(context).pageInset),
          child: _CenteredFlow(
            child: SingleChildScrollView(
              child: _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 48,
                      color: UniversalColors.orange,
                    ),
                    const SizedBox(height: 20),
                    const SectionHeading(title: 'Staff recovery required'),
                    const SizedBox(height: 16),
                    Text(
                      viewModel.settingsError ??
                          'The saved setup could not be verified.',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ordering and staff PIN creation are locked. No saved data has been deleted. Ask an authorized operator to restore a valid setup and its staff credentials.',
                      style: TextStyle(color: UniversalColors.muted),
                    ),
                    const SizedBox(height: 24),
                    PrimaryActionButton(
                      key: const Key('retrySetupLoadButton'),
                      label: 'Retry loading',
                      icon: Icons.refresh,
                      onPressed: viewModel.initialize,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      const _Footer(),
    ],
  );
}
