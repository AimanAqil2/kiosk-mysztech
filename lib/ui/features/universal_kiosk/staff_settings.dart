import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/services/device_settings_service.dart';
import '../../../domain/models/kiosk_device_settings.dart';
import '../../../domain/models/universal_kiosk_models.dart';
import '../../core/universal_brand.dart';
import '../../core/kiosk_reach_layout.dart';
import 'universal_kiosk_view_model.dart';
import 'kiosk_receipt.dart';

/// Debounces a valid staff form while keeping invalid input on screen.
class StaffFormAutosave {
  StaffFormAutosave(this.vm, this.apply) {
    vm.registerStaffForm(flush);
  }
  final UniversalKioskViewModel vm;
  final bool Function() apply;
  Timer? _timer;

  void changed() {
    vm.markConfigurationFormDirty();
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 700), () {
      if (vm.isSaving) {
        _schedule();
      } else if (vm.hasPendingFormEdits) {
        apply();
      }
    });
  }

  bool flush() {
    _timer?.cancel();
    return !vm.hasPendingFormEdits || (!vm.isSaving && apply());
  }

  void dispose() {
    _timer?.cancel();
    vm.unregisterStaffForm(flush);
  }
}

Future<bool> _finishStaffEdits(
  BuildContext context,
  UniversalKioskViewModel vm,
) async {
  if (!vm.flushStaffForm()) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Please correct the highlighted settings before leaving.',
        ),
      ),
    );
    return false;
  }
  if (vm.hasUnsavedSettings && !await vm.saveStaffSettings(stayOnPage: true)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vm.settingsError ?? 'Settings could not be saved.'),
        ),
      );
    }
    return false;
  }
  return !vm.hasUnsavedSettings;
}

Future<void> requestStaffHome(
  BuildContext context,
  UniversalKioskViewModel vm,
) async {
  if (vm.isSaving) return;
  if (await _finishStaffEdits(context, vm) && context.mounted) {
    vm.openStaffHome();
  }
}

Future<void> requestStaffExit(
  BuildContext context,
  UniversalKioskViewModel vm,
) async {
  if (vm.isSaving) return;
  if (await _finishStaffEdits(context, vm) && context.mounted) {
    vm.exitAdminSetup();
  }
}

class StaffSettingsWorkspace extends StatefulWidget {
  const StaffSettingsWorkspace({
    super.key,
    required this.viewModel,
    required this.child,
    this.keyboardVisible = false,
  });
  final UniversalKioskViewModel viewModel;
  final Widget child;
  final bool keyboardVisible;

  @override
  State<StaffSettingsWorkspace> createState() => _StaffSettingsWorkspaceState();
}

class _StaffSettingsWorkspaceState extends State<StaffSettingsWorkspace> {
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_scheduleSave);
    _scheduleSave();
  }

  @override
  void didUpdateWidget(covariant StaffSettingsWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_scheduleSave);
      widget.viewModel.addListener(_scheduleSave);
    }
  }

  void _scheduleSave() {
    final vm = widget.viewModel;
    _saveTimer?.cancel();
    if (!vm.isStaffWorkspace ||
        vm.isSaving ||
        vm.hasPendingFormEdits ||
        !vm.hasUnsavedSettings ||
        vm.settingsError != null) {
      return;
    }
    _saveTimer = Timer(const Duration(milliseconds: 700), () async {
      if (mounted &&
          !vm.isSaving &&
          !vm.hasPendingFormEdits &&
          vm.hasUnsavedSettings) {
        await vm.saveStaffSettings(stayOnPage: true);
      }
    });
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    widget.viewModel.removeListener(_scheduleSave);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: UniversalColors.line)),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact =
                      constraints.maxWidth < 650 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3;
                  final title = Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          kioskLogoAsset,
                          key: const Key('mysztechLogo'),
                          width: 44,
                          height: 44,
                          semanticLabel: 'MYSZTECH Kiosk',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Staff Settings',
                              style: UniversalType.heading.copyWith(
                                fontSize: 26,
                                height: 1.2,
                              ),
                            ),
                            if (MediaQuery.textScalerOf(context).scale(1) <=
                                1.3) ...[
                              const SizedBox(height: 4),
                              const Text(
                                'Protected device configuration',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: UniversalColors.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                  final exit = ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: SecondaryActionButton(
                      key: const Key('returnToKioskButton'),
                      label: 'Return to kiosk',
                      icon: Icons.exit_to_app_outlined,
                      onPressed: vm.isSaving
                          ? null
                          : () => requestStaffExit(context, vm),
                    ),
                  );
                  return compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [title, const SizedBox(height: 14), exit],
                        )
                      : Row(
                          children: [
                            Expanded(child: title),
                            const SizedBox(width: 24),
                            exit,
                          ],
                        );
                },
              ),
            ),
          ),
        ),
        Expanded(
          child: KioskReachStage(
            keyboardVisible: widget.keyboardVisible,
            eyebrow: 'DEVICE CONFIGURATION',
            title: 'Ready for the next customer.',
            description:
                'Choose any setting below. Your saved setup stays protected.',
            image: Image.asset(
              'assets/images/universal-kiosk-hero.png',
              fit: BoxFit.cover,
            ),
            child: Column(
              children: [
                if (vm.screen != UniversalScreen.staffSettings)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('allStaffSettingsButton'),
                        onPressed: vm.isSaving
                            ? null
                            : () => requestStaffHome(context, vm),
                        icon: const Icon(Icons.arrow_back, size: 20),
                        label: const Text('All settings'),
                      ),
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!widget.keyboardVisible &&
            (vm.screen == UniversalScreen.staffSettings ||
                vm.hasUnsavedSettings ||
                vm.isSaving ||
                vm.settingsError != null))
          Container(
            key: const Key('staffSettingsDock'),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: UniversalColors.line)),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text(
                  vm.settingsError != null
                      ? vm.settingsError!
                      : vm.isSaving
                      ? 'Saving…'
                      : vm.hasPendingFormEdits
                      ? 'Finish entering valid settings to save'
                      : vm.hasUnsavedSettings
                      ? 'Saving changes…'
                      : 'All changes saved',
                ),
                if (vm.settingsError != null && !vm.hasPendingFormEdits)
                  TextButton(
                    onPressed: vm.isSaving
                        ? null
                        : () => vm.saveStaffSettings(stayOnPage: true),
                    child: const Text('Retry saving'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class StaffSettingsHome extends StatelessWidget {
  const StaffSettingsHome({super.key, required this.viewModel});
  final UniversalKioskViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final sections = [
      (
        UniversalScreen.adminBusinessInfo,
        Icons.storefront_outlined,
        'Business details',
        vm.businessName,
      ),
      (
        UniversalScreen.adminBusinessMode,
        Icons.dashboard_customize_outlined,
        'Business mode',
        vm.isModeAvailable(vm.configuredMode)
            ? vm.configuredMode.label
            : '${vm.configuredMode.label} · Coming soon',
      ),
      (
        UniversalScreen.adminCatalog,
        Icons.inventory_2_outlined,
        'Catalog & service options',
        'Products, services, categories and hair-length prices',
      ),
      (
        UniversalScreen.adminDisplay,
        Icons.receipt_long_outlined,
        'Checkout & receipt',
        'Welcome text, counter checkout and receipt content',
      ),
      (
        UniversalScreen.staffPrinter,
        Icons.print_outlined,
        'Printer settings',
        '${vm.printerSettings.paperWidth} mm paper · ${vm.printerSettings.copies == 1 ? '1 copy' : '${vm.printerSettings.copies} copies'}',
      ),
      (
        UniversalScreen.staffCustomerDisplay,
        Icons.desktop_windows_outlined,
        'Customer display',
        'Welcome text and secondary display',
      ),
      (
        UniversalScreen.staffOrderDisplay,
        Icons.monitor_outlined,
        'Order display',
        'Kitchen and order display connections',
      ),
      (
        UniversalScreen.staffPermissions,
        Icons.lock_outline,
        'Permission',
        'Staff access and permissions',
      ),
      (
        UniversalScreen.staffReceiptQueue,
        Icons.print_outlined,
        'Print receipt queue',
        'Receipt print jobs and status',
      ),
      (
        UniversalScreen.staffSystemConfig,
        Icons.settings_outlined,
        'System config',
        'App information and synchronization',
      ),
    ];
    return SingleChildScrollView(
      key: const Key('staffSettingsHome'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'What would you like to manage?',
            style: UniversalType.heading.copyWith(fontSize: 32, height: 1.15),
          ),
          const SizedBox(height: 10),
          const Text(
            'Open any section. Valid changes are saved automatically on this device.',
            style: TextStyle(
              fontSize: 16,
              height: 1.5,
              color: UniversalColors.muted,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: UniversalColors.orangeSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'Choose a section to manage your kiosk.',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          if (vm.settingsError != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                vm.settingsError!,
                style: const TextStyle(color: UniversalColors.validation),
              ),
            ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 960
                  ? 3
                  : constraints.maxWidth >= 580
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - 16 * (columns - 1)) / columns;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final section in sections)
                    SizedBox(
                      width: width,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          key: Key('staffSection-${section.$1.name}'),
                          onTap: vm.isSaving
                              ? null
                              : () => vm.openAdminStep(section.$1),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 180),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              border: Border.all(color: UniversalColors.line),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  section.$2,
                                  size: 26,
                                  color: UniversalColors.orange,
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        section.$3,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                      color: UniversalColors.muted,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  section.$4,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.4,
                                    color: UniversalColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Local design demo · Physical printing and backend synchronization are not connected.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: UniversalColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class ReferenceStaffSettingsScreen extends StatelessWidget {
  const ReferenceStaffSettingsScreen({
    super.key,
    required this.viewModel,
    required this.screen,
  });
  final UniversalKioskViewModel viewModel;
  final UniversalScreen screen;

  @override
  Widget build(BuildContext context) {
    final (title, description, items) = switch (screen) {
      UniversalScreen.staffCustomerDisplay => (
        'Customer display',
        'Customer-facing welcome text and display options.',
        <(IconData, String, String)>[
          (
            Icons.text_fields,
            'Welcome text',
            'Edit the kiosk welcome heading in Checkout & receipt.',
          ),
          (
            Icons.desktop_windows_outlined,
            'Secondary display',
            'Not connected. Secondary-display integration is not available in this demo.',
          ),
        ],
      ),
      UniversalScreen.staffOrderDisplay => (
        'Order display',
        'Manage displays for kitchen and order preparation.',
        <(IconData, String, String)>[
          (
            Icons.monitor_outlined,
            'Order displays',
            'Not connected. Pairing, departments and availability require an order-display integration.',
          ),
        ],
      ),
      UniversalScreen.staffPermissions => (
        'Permission',
        'Manage access to protected staff settings.',
        <(IconData, String, String)>[
          (Icons.lock_outline, 'Staff settings', 'Protected by the staff PIN.'),
          (
            Icons.admin_panel_settings_outlined,
            'Roles and permissions',
            'Individual staff roles are not available in this demo.',
          ),
        ],
      ),
      UniversalScreen.staffReceiptQueue => (
        'Print receipt queue',
        'Review receipt printing activity.',
        <(IconData, String, String)>[
          (
            Icons.print_outlined,
            'Print queue',
            'Unavailable. Physical receipt printing and print-job monitoring are not connected.',
          ),
        ],
      ),
      _ => (
        'System config',
        'Application and synchronization information.',
        <(IconData, String, String)>[
          (Icons.info_outline, 'App', 'MYSZTECH Kiosk · local demo build'),
          (
            Icons.cloud_off_outlined,
            'Cloud synchronization',
            'Not connected. Sync status and force sync require backend integration.',
          ),
          (
            Icons.storage_outlined,
            'Local data',
            'Kiosk settings are saved on this device. Database viewer and cleanup are not available.',
          ),
        ],
      ),
    };
    return StaffSettingsPanel(
      title: title,
      description: description,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: UniversalColors.orangeSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item.$1, color: UniversalColors.orange),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$2,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          item.$3,
                          style: const TextStyle(
                            height: 1.4,
                            color: UniversalColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (screen == UniversalScreen.staffCustomerDisplay)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    viewModel.openAdminStep(UniversalScreen.adminDisplay),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit welcome text'),
              ),
            ),
        ],
      ),
    );
  }
}

class StaffSettingsPanel extends StatelessWidget {
  const StaffSettingsPanel({
    super.key,
    required this.title,
    required this.description,
    required this.child,
  });
  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Align(
      alignment: Alignment.topCenter,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 860),
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 520 ? 20 : 28,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: UniversalColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: UniversalType.heading.copyWith(fontSize: 30, height: 1.2),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: UniversalColors.muted,
              ),
            ),
            const SizedBox(height: 24),
            child,
          ],
        ),
      ),
    ),
  );
}

Future<void> _openSystemSettings(BuildContext context, String section) async {
  final opened = await const DeviceSettingsService().open(section);
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'This system settings page is unavailable on this device.',
        ),
      ),
    );
  }
}

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key, required this.viewModel});
  final UniversalKioskViewModel viewModel;
  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  final _form = GlobalKey<FormState>();
  late PrinterTransport _transport;
  late int _paper;
  late int _copies;
  late final TextEditingController _label;
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final StaffFormAutosave _autoSave;
  @override
  void initState() {
    super.initState();
    final settings = widget.viewModel.printerSettings;
    _transport = settings.transport;
    _paper = settings.paperWidth;
    _copies = settings.copies;
    _label = TextEditingController(text: settings.deviceLabel);
    _host = TextEditingController(text: settings.host);
    _port = TextEditingController(text: '${settings.port}');
    _autoSave = StaffFormAutosave(widget.viewModel, _applyAutomatically);
  }

  bool _applyAutomatically() {
    if (!(_form.currentState?.validate() ?? false)) return false;
    return widget.viewModel.updatePrinterSettings(
      KioskPrinterSettings(
        transport: _transport,
        deviceLabel: _label.text.trim(),
        host: _host.text.trim(),
        port: int.tryParse(_port.text) ?? 9100,
        paperWidth: _paper,
        copies: _copies,
      ),
      stayOnPage: true,
    );
  }

  @override
  void dispose() {
    _autoSave.dispose();
    _label.dispose();
    _host.dispose();
    _port.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StaffSettingsPanel(
    title: 'Printer settings',
    description:
        'Save printer preferences for this kiosk. This demo previews receipts; it does not send physical print jobs.',
    child: Form(
      key: _form,
      onChanged: _autoSave.changed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('printerSettingsSummary'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: UniversalColors.canvas,
              border: Border.all(color: UniversalColors.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.print_outlined, color: UniversalColors.orange),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Printer preferences',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Saved on this device. Physical printer connection has not been tested.',
                        style: UniversalType.metadata,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<PrinterTransport>(
            key: const Key('printerTransportField'),
            initialValue: _transport,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Printer connection'),
            items: const [
              DropdownMenuItem(
                value: PrinterTransport.none,
                child: Text('Preview only (no printer)'),
              ),
              DropdownMenuItem(
                value: PrinterTransport.usb,
                child: Text('USB printer'),
              ),
              DropdownMenuItem(
                value: PrinterTransport.bluetooth,
                child: Text('Bluetooth printer'),
              ),
              DropdownMenuItem(
                value: PrinterTransport.network,
                child: Text('Network printer (TCP)'),
              ),
            ],
            onChanged: (value) => setState(() => _transport = value!),
          ),
          const SizedBox(height: 18),
          TextFormField(
            key: const Key('printerLabelField'),
            controller: _label,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Printer name (optional)',
            ),
          ),
          if (_transport == PrinterTransport.network) ...[
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('printerHostField'),
              controller: _host,
              decoration: const InputDecoration(
                labelText: 'Printer IP address or hostname',
              ),
              validator: (value) =>
                  RegExp(
                    r'^[a-zA-Z0-9][a-zA-Z0-9.\-]*$',
                  ).hasMatch(value?.trim() ?? '')
                  ? null
                  : 'Enter a hostname or IP address, without a URL.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('printerPortField'),
              controller: _port,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'TCP port'),
              validator: (value) {
                final port = int.tryParse(value ?? '');
                return port != null && port >= 1 && port <= 65535
                    ? null
                    : 'Enter a port from 1 to 65535.';
              },
            ),
          ],
          const SizedBox(height: 18),
          DropdownButtonFormField<int>(
            key: const Key('printerPaperField'),
            initialValue: _paper,
            decoration: const InputDecoration(labelText: 'Paper width'),
            items: [
              for (final value in [58, 80])
                DropdownMenuItem(value: value, child: Text('$value mm')),
            ],
            onChanged: (value) => setState(() => _paper = value!),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<int>(
            key: const Key('printerCopiesField'),
            initialValue: _copies,
            decoration: const InputDecoration(
              labelText: 'Copies (saved preference)',
            ),
            items: [
              for (final value in [1, 2, 3])
                DropdownMenuItem(value: value, child: Text('$value')),
            ],
            onChanged: (value) => setState(() => _copies = value!),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SecondaryActionButton(
                label: 'View sample receipt',
                icon: Icons.receipt_long_outlined,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => KioskReceiptDialog(
                    receipt: sampleReceipt(
                      businessName: widget.viewModel.businessName,
                      header: widget.viewModel.receiptHeader,
                      footer: widget.viewModel.receiptFooter,
                      charges: widget.viewModel.checkoutCharges,
                    ),
                    paperWidth: _paper,
                  ),
                ),
              ),
              SecondaryActionButton(
                label: 'Android print settings',
                icon: Icons.open_in_new,
                onPressed: () => _openSystemSettings(context, 'printing'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class ConnectionSettingsScreen extends StatefulWidget {
  const ConnectionSettingsScreen({super.key, required this.viewModel});
  final UniversalKioskViewModel viewModel;
  @override
  State<ConnectionSettingsScreen> createState() =>
      _ConnectionSettingsScreenState();
}

class _ConnectionSettingsScreenState extends State<ConnectionSettingsScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _outlet;
  late final TextEditingController _url;
  late final StaffFormAutosave _autoSave;
  @override
  void initState() {
    super.initState();
    final settings = widget.viewModel.connectionSettings;
    _name = TextEditingController(text: settings.deviceName);
    _outlet = TextEditingController(text: settings.outletCode);
    _url = TextEditingController(text: settings.backendUrl);
    _autoSave = StaffFormAutosave(widget.viewModel, _applyAutomatically);
  }

  bool _applyAutomatically() {
    if (!(_form.currentState?.validate() ?? false)) return false;
    return widget.viewModel.updateConnectionSettings(
      KioskConnectionSettings(
        deviceName: _name.text.trim(),
        outletCode: _outlet.text.trim(),
        backendUrl: _url.text.trim(),
      ),
      stayOnPage: true,
    );
  }

  @override
  void dispose() {
    _autoSave.dispose();
    _name.dispose();
    _outlet.dispose();
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StaffSettingsPanel(
    title: 'Connections',
    description:
        'Manage device identity and open Android network settings. Backend values are saved only; the app remains an offline demo.',
    child: Form(
      key: _form,
      onChanged: _autoSave.changed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Backend status: Not connected',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SecondaryActionButton(
                label: 'Wi-Fi settings',
                icon: Icons.wifi,
                onPressed: () => _openSystemSettings(context, 'wifi'),
              ),
              SecondaryActionButton(
                label: 'Bluetooth settings',
                icon: Icons.bluetooth,
                onPressed: () => _openSystemSettings(context, 'bluetooth'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          TextFormField(
            key: const Key('deviceNameField'),
            controller: _name,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Device name'),
            validator: (value) => value?.trim().isNotEmpty == true
                ? null
                : 'Enter a device name.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('outletCodeField'),
            controller: _outlet,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Outlet code (optional)',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('backendUrlField'),
            controller: _url,
            keyboardType: TextInputType.url,
            maxLength: 2048,
            decoration: const InputDecoration(
              labelText: 'Future backend URL (optional)',
              helperText:
                  'HTTPS only. Do not include passwords, tokens or query parameters.',
              helperMaxLines: 3,
            ),
            validator: (_) =>
                KioskConnectionSettings(
                  deviceName: _name.text.trim(),
                  outletCode: _outlet.text.trim(),
                  backendUrl: _url.text.trim(),
                ).isValid
                ? null
                : 'Enter an HTTPS base URL without credentials or query parameters.',
          ),
        ],
      ),
    ),
  );
}

class DeviceDiagnosticsScreen extends StatelessWidget {
  const DeviceDiagnosticsScreen({super.key, required this.viewModel});
  final UniversalKioskViewModel viewModel;
  @override
  Widget build(BuildContext context) => StaffSettingsPanel(
    title: 'Device & diagnostics',
    description:
        'This screen reports the demo capabilities honestly. No connection or physical printer test has been performed.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in [
          ('Device', viewModel.connectionSettings.deviceName),
          (
            'Outlet',
            viewModel.connectionSettings.outletCode.isEmpty
                ? 'Not specified'
                : viewModel.connectionSettings.outletCode,
          ),
          ('Mode', viewModel.configuredMode.label),
          ('Data source', 'Local demo catalog'),
          (
            'Payment',
            viewModel.configuredMode == BusinessMode.services
                ? 'Pay at Counter · simulated checkout'
                : 'Card, QR and counter · simulated checkout',
          ),
          ('Backend', 'Not connected'),
          ('Physical printer', 'Not connected or tested'),
          ('Staff access', 'Shared staff PIN · current session unlocked'),
          ('Language', 'English'),
          ('Time zone', 'Asia/Kuala_Lumpur (Malaysia demo)'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.$1,
                  style: const TextStyle(
                    fontSize: 14,
                    color: UniversalColors.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  row.$2,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Divider(height: 18),
              ],
            ),
          ),
        const Text(
          'No reset or clear-data action is provided. Keep the staff PIN with the authorized operator. Restarting or returning to the kiosk ends this staff session.',
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: UniversalColors.muted,
          ),
        ),
      ],
    ),
  );
}
