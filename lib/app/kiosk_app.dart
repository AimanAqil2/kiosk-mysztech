import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../data/repositories/universal_catalog_repository.dart';
import '../data/repositories/kiosk_settings_store.dart';
import '../data/repositories/demo_staff_credentials_store.dart';
import '../domain/services/staff_access.dart';
import '../domain/models/universal_kiosk_models.dart';
import '../ui/core/universal_brand.dart';
import '../ui/features/universal_kiosk/universal_kiosk_page.dart';
import '../ui/features/universal_kiosk/universal_kiosk_view_model.dart';
import '../ui/features/universal_kiosk/kiosk_entry.dart';
import '../ui/features/universal_kiosk/staff_pin_prompt.dart';

class KioskApp extends StatefulWidget {
  const KioskApp({
    super.key,
    this.viewModel,
    this.showStartup = true,
    this.splashDuration = const Duration(milliseconds: 1400),
  });

  final UniversalKioskViewModel? viewModel;
  final bool showStartup;
  final Duration splashDuration;

  @override
  State<KioskApp> createState() => _KioskAppState();
}

class _KioskAppState extends State<KioskApp> {
  late final UniversalKioskViewModel _viewModel;
  late final bool _ownsViewModel;
  late Future<void> _ready;
  late bool _splashComplete;
  late bool _showMainPage;
  Timer? _splashTimer;

  @override
  void initState() {
    super.initState();
    _splashComplete = !widget.showStartup;
    _showMainPage = widget.showStartup;
    if (widget.showStartup) {
      _splashTimer = Timer(widget.splashDuration, () {
        if (mounted) setState(() => _splashComplete = true);
      });
    }
    final suppliedViewModel = widget.viewModel;
    if (suppliedViewModel != null) {
      _viewModel = suppliedViewModel;
      _ownsViewModel = false;
      _ready = Future<void>.value();
    } else {
      _viewModel = UniversalKioskViewModel(
        repository: const LocalUniversalCatalogRepository(),
        settingsStore: DeviceKioskSettingsStore(),
        staffAccess: StaffAccess(store: createDeviceStaffCredentialsStore()),
        allowLegacySetupUpgrade:
            kDebugMode &&
            (usesDemoStaffStorage ||
                const bool.fromEnvironment('KIOSK_UPGRADE_LEGACY_SETUP')),
      );
      _ownsViewModel = true;
      _ready = _viewModel.initialize();
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _openKiosk() async {
    if (!_viewModel.canOpenKiosk) return;
    await _viewModel.startNewOrder();
    if (mounted) setState(() => _showMainPage = false);
  }

  Future<void> _configure() async {
    if (_viewModel.isActivated) {
      _viewModel.requestStaffAccess();
    } else {
      await _viewModel.beginAdminSetup();
      if (mounted) setState(() => _showMainPage = false);
    }
  }

  Future<void> _unlockSettings(String pin) async {
    await _viewModel.unlockStaff(pin);
    if (mounted && _viewModel.hasStaffSession) {
      setState(() => _showMainPage = false);
    }
  }

  Future<void> _returnToMainPage() async {
    await _viewModel.startNewOrder();
    if (mounted) setState(() => _showMainPage = true);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MYSZTECH Universal Kiosk',
      debugShowCheckedModeBanner: false,
      theme: UniversalTheme.theme,
      home: AnimatedBuilder(
        animation: _viewModel,
        builder: (context, _) => FutureBuilder<void>(
          future: _ready,
          builder: (context, snapshot) {
            if (!_splashComplete ||
                snapshot.connectionState != ConnectionState.done) {
              return const KioskSplashScreen();
            }
            if (snapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'The kiosk could not finish starting. Please retry.',
                        ),
                        const SizedBox(height: 16),
                        PrimaryActionButton(
                          label: 'Retry loading',
                          onPressed: () {
                            setState(() => _ready = _viewModel.initialize());
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            if (!_showMainPage || _viewModel.recoveryRequired) {
              return UniversalKioskPage(
                viewModel: _viewModel,
                onOpenMainPage: _returnToMainPage,
              );
            }
            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && _viewModel.staffPromptVisible) {
                  _viewModel.cancelStaffAccess();
                }
              },
              child: Stack(
                children: [
                  KioskMainPage(
                    activated: _viewModel.isActivated,
                    modeLabel: _viewModel.configuredMode.label,
                    modeAvailable: _viewModel.isModeAvailable(
                      _viewModel.configuredMode,
                    ),
                    onOpenKiosk: _openKiosk,
                    onConfigure: _configure,
                  ),
                  if (_viewModel.staffPromptVisible) ...[
                    ModalBarrier(
                      color: UniversalColors.dialogBarrier,
                      dismissible: true,
                      onDismiss: _viewModel.cancelStaffAccess,
                    ),
                    Center(
                      child: StaffPinPrompt(
                        onSubmit: _unlockSettings,
                        onCancel: _viewModel.cancelStaffAccess,
                        busy: _viewModel.isUnlocking,
                        error: _viewModel.staffError,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
