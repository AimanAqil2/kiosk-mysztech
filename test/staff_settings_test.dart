import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiosk/app/kiosk_app.dart';
import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/domain/models/kiosk_device_settings.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/ui/core/universal_brand.dart';

import 'support/kiosk_harness.dart';

const _capture = bool.fromEnvironment('CAPTURE_KIOSK');

class _ControlledStore extends MemoryKioskSettingsStore {
  bool failWrite = false;
  Completer<void>? gate;

  @override
  Future<void> write(String value) async {
    if (failWrite) throw StateError('Storage unavailable');
    final wait = gate;
    if (wait != null) {
      gate = null;
      await wait.future;
    }
    await super.write(value);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _waitForAutosave(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 750));
  await tester.pump(const Duration(milliseconds: 750));
  await tester.pumpAndSettle();
}

Future<void> _captureSettings(WidgetTester tester, String name) async {
  if (!_capture) return;
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(const Key('mysztechLogo')));
    await precacheImage(const AssetImage(kioskLogoAsset), context);
    await precacheImage(
      const AssetImage('assets/images/universal-kiosk-hero.png'),
      context,
    );
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final root = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('settingsReviewRoot')),
    );
    final image = await root.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('.dart_tool/kiosk-review');
    await directory.create(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
    await font.load();
    final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
    final iconFont = File(
      '${artifacts.path}/material_fonts/MaterialIcons-Regular.otf',
    );
    if (await iconFont.exists()) {
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(ByteData.sublistView(await iconFont.readAsBytes())),
        );
      await icons.load();
    }
  });

  testWidgets('reference sections open and identify unavailable integrations', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(768, 1366));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    for (final section in [
      (UniversalScreen.staffCustomerDisplay, 'Secondary display'),
      (UniversalScreen.staffOrderDisplay, 'Order displays'),
      (UniversalScreen.staffPermissions, 'Roles and permissions'),
      (UniversalScreen.staffReceiptQueue, 'Print queue'),
      (UniversalScreen.staffSystemConfig, 'Cloud synchronization'),
    ]) {
      await _tap(tester, find.byKey(Key('staffSection-${section.$1.name}')));
      expect(vm.screen, section.$1);
      expect(find.text(section.$2), findsOneWidget);
      await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    }
  });

  testWidgets('invalid form cannot leave or overwrite saved settings', (
    tester,
  ) async {
    final store = MemoryKioskSettingsStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    final original = store.value;
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('staffSection-adminBusinessInfo')));
    await tester.enterText(find.byKey(const Key('businessNameField')), '');
    expect(vm.hasPendingFormEdits, isTrue);
    expect(vm.hasUnsavedSettings, isTrue);
    await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    expect(find.text('Enter a business name.'), findsOneWidget);
    expect(vm.screen, UniversalScreen.adminBusinessInfo);
    expect(vm.hasPendingFormEdits, isTrue);
    expect(store.value, original);
  });

  testWidgets('settings overview saves valid edits and blocks invalid edits', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = MemoryKioskSettingsStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('staffSettingsSideNav')), findsNothing);
    expect(find.byKey(const Key('staffSettingsCompactNav')), findsNothing);
    await _tap(tester, find.byKey(const Key('staffSection-adminBusinessInfo')));
    await tester.enterText(
      find.byKey(const Key('businessNameField')),
      'Settings overview shop',
    );
    await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    await _tap(tester, find.byKey(const Key('staffSection-staffPrinter')));
    expect(vm.screen, UniversalScreen.staffPrinter);
    final restarted = testViewModel(settingsStore: store);
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.businessName, 'Settings overview shop');
    await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    await _tap(tester, find.byKey(const Key('staffSection-adminBusinessInfo')));
    await tester.enterText(find.byKey(const Key('businessNameField')), '');
    await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    expect(vm.screen, UniversalScreen.adminBusinessInfo);
    expect(find.text('Enter a business name.'), findsOneWidget);
  });

  testWidgets(
    'return automatically saves a valid form and closes staff session',
    (tester) async {
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      await openTestConfiguration(vm);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _tap(
        tester,
        find.byKey(const Key('staffSection-adminBusinessInfo')),
      );
      await tester.enterText(
        find.byKey(const Key('businessNameField')),
        'Automatically saved shop',
      );
      await _tap(tester, find.byKey(const Key('returnToKioskButton')));
      expect(vm.businessName, 'Automatically saved shop');
      expect(vm.hasStaffSession, isFalse);
      expect(vm.hasPendingFormEdits, isFalse);
    },
  );

  for (final sample in [
    (size: const Size(320, 568), scale: 1.0),
    (size: const Size(768, 1366), scale: 1.0),
    (size: const Size(1280, 800), scale: 1.0),
    (size: const Size(390, 844), scale: 2.0),
  ]) {
    testWidgets('staff can choose sections in any order at $sample', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(sample.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = sample.scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final vm = testViewModel();
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.services);
      await openTestConfiguration(vm);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('settingsReviewRoot'),
          child: KioskApp(viewModel: vm, showStartup: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('staffSettingsHome')), findsOneWidget);
      expect(find.byKey(const Key('staffSection-staffDevice')), findsNothing);
      expect(
        find.byKey(const Key('staffSection-staffConnection')),
        findsNothing,
      );
      expect(find.byKey(const Key('setupGetStartedButton')), findsNothing);
      expect(find.text('Continue'), findsNothing);
      if (sample.scale == 1) {
        await _captureSettings(
          tester,
          'staff-hub-${sample.size.width.toInt()}',
        );
      }
      for (final screen in [
        UniversalScreen.staffPrinter,
        UniversalScreen.adminBusinessInfo,
        UniversalScreen.adminBusinessMode,
        UniversalScreen.adminCatalog,
        UniversalScreen.adminDisplay,
      ]) {
        await _tap(tester, find.byKey(Key('staffSection-${screen.name}')));
        expect(vm.screen, screen);
        expect(find.text('Continue'), findsNothing);
        expect(tester.takeException(), isNull, reason: screen.name);
        if (sample.size.width == 768 && sample.scale == 1) {
          await _captureSettings(tester, 'staff-${screen.name}-768');
        }
        await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
        expect(vm.screen, UniversalScreen.staffSettings);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'business edits autosave without navigating away or staff logout',
    (tester) async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      await openTestConfiguration(vm);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _tap(
        tester,
        find.byKey(const Key('staffSection-adminBusinessInfo')),
      );
      await tester.enterText(
        find.byKey(const Key('businessNameField')),
        'Updated demo business',
      );
      await _waitForAutosave(tester);
      expect(vm.screen, UniversalScreen.adminBusinessInfo);
      expect(find.text('Apply changes'), findsNothing);
      expect(find.byKey(const Key('saveStaffSettingsButton')), findsNothing);
      expect(vm.hasUnsavedSettings, isFalse);
      expect(vm.hasStaffSession, isTrue);
      final restarted = testViewModel(settingsStore: store);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.businessName, 'Updated demo business');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('printer fields validate, preview locally and save preferences', (
    tester,
  ) async {
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('staffSection-staffPrinter')));
    expect(find.byKey(const Key('printerSettingsSummary')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('printerTransportField')));
    await _tap(tester, find.text('Network printer (TCP)').last);
    await _waitForAutosave(tester);
    expect(vm.screen, UniversalScreen.staffPrinter);
    expect(
      find.text('Enter a hostname or IP address, without a URL.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('printerHostField')),
      '192.168.1.40',
    );
    await _tap(tester, find.byKey(const Key('printerPaperField')));
    await _tap(tester, find.text('58 mm').last);
    await _waitForAutosave(tester);
    await _tap(tester, find.text('View sample receipt'));
    expect(find.byKey(const Key('receiptPaper')), findsOneWidget);
    expect(find.text('Sample receipt'), findsNothing);
    expect(find.textContaining('Preview only'), findsNothing);
    await _tap(tester, find.text('Close receipt'));
    await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    expect(vm.screen, UniversalScreen.staffSettings);
    expect(vm.printerSettings.paperWidth, 58);
    expect(vm.printerSettings.transport, PrinterTransport.network);
    expect(vm.hasUnsavedSettings, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('receipt settings show business and logo with a sample receipt', (
    tester,
  ) async {
    final vm = testViewModel();
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('staffSection-adminDisplay')));
    expect(find.byKey(const Key('receiptSettingsIdentity')), findsOneWidget);
    expect(find.text('Receipt content'), findsOneWidget);
    expect(find.text('Customer display'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('receiptSettingsPreviewButton')));
    expect(find.byKey(const Key('receiptPaper')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('closeReceiptButton')));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'connection and diagnostics stay hidden while saved preferences remain intact',
    (tester) async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      await openTestConfiguration(vm);
      vm.updateConnectionSettings(
        const KioskConnectionSettings(
          deviceName: 'Entrance kiosk',
          backendUrl: 'https://example.com',
        ),
      );
      expect(await vm.saveStaffSettings(), isTrue);
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      expect(find.text('Connections'), findsNothing);
      expect(find.text('Device & diagnostics'), findsNothing);
      expect(find.byKey(const Key('staffNav-staffConnection')), findsNothing);
      expect(find.byKey(const Key('staffNav-staffDevice')), findsNothing);
      final restarted = testViewModel(settingsStore: store);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.connectionSettings.deviceName, 'Entrance kiosk');
      expect(restarted.connectionSettings.backendUrl, 'https://example.com');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'return saves outstanding changes without resetting credentials',
    (tester) async {
      final store = MemoryKioskSettingsStore();
      final vm = testViewModel(settingsStore: store);
      addTearDown(vm.dispose);
      await configureTestMode(vm, BusinessMode.food);
      await openTestConfiguration(vm);
      vm.updatePrinterSettings(const KioskPrinterSettings(paperWidth: 58));
      await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const Key('returnToKioskButton')));
      expect(vm.hasStaffSession, isFalse);
      expect(vm.printerSettings.paperWidth, 58);
      expect(find.byKey(const Key('getStartedButton')), findsOneWidget);
      final restarted = testViewModel(settingsStore: store);
      addTearDown(restarted.dispose);
      await restarted.initialize();
      expect(restarted.printerSettings.paperWidth, 58);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('save and return persists edits and ends staff access', (
    tester,
  ) async {
    final store = MemoryKioskSettingsStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    vm.updatePrinterSettings(const KioskPrinterSettings(paperWidth: 58));
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('returnToKioskButton')));
    expect(vm.hasStaffSession, isFalse);
    expect(vm.printerSettings.paperWidth, 58);
    final restarted = testViewModel(settingsStore: store);
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.printerSettings.paperWidth, 58);
    expect(restarted.hasStaffSession, isFalse);
  });

  testWidgets('failed autosave keeps staff on screen and allows retry', (
    tester,
  ) async {
    final store = _ControlledStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    final previous = store.value;
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('staffSection-adminBusinessInfo')));
    store.failWrite = true;
    await tester.enterText(
      find.byKey(const Key('businessNameField')),
      'Retry shop',
    );
    await _waitForAutosave(tester);
    expect(vm.hasUnsavedSettings, isTrue);
    expect(store.value, previous);
    expect(find.text('Retry saving'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('returnToKioskButton')));
    expect(vm.hasStaffSession, isTrue);
    expect(store.value, previous);
    store.failWrite = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Retry saving'));
    expect(vm.hasUnsavedSettings, isFalse);
    final restarted = testViewModel(settingsStore: store);
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.businessName, 'Retry shop');
  });

  testWidgets('edits during an in-flight save are saved afterwards', (
    tester,
  ) async {
    final store = _ControlledStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('staffSection-adminBusinessInfo')));
    final gate = Completer<void>();
    store.gate = gate;
    await tester.enterText(
      find.byKey(const Key('businessNameField')),
      'First edit',
    );
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pump(const Duration(milliseconds: 750));
    expect(vm.isSaving, isTrue);
    await tester.enterText(
      find.byKey(const Key('businessNameField')),
      'Latest edit',
    );
    gate.complete();
    await tester.pump();
    await _waitForAutosave(tester);
    expect(vm.hasUnsavedSettings, isFalse);
    final restarted = testViewModel(settingsStore: store);
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.businessName, 'Latest edit');
  });

  testWidgets('mode and catalog changes autosave without an apply step', (
    tester,
  ) async {
    final store = MemoryKioskSettingsStore();
    final vm = testViewModel(settingsStore: store);
    addTearDown(vm.dispose);
    await configureTestMode(vm, BusinessMode.food);
    await openTestConfiguration(vm);
    await tester.pumpWidget(KioskApp(viewModel: vm, showStartup: false));
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const Key('staffSection-adminBusinessMode')));
    await _tap(tester, find.byKey(const ValueKey('business-mode-retail')));
    await _waitForAutosave(tester);
    await _tap(tester, find.byKey(const Key('allStaffSettingsButton')));
    await _tap(tester, find.byKey(const Key('staffSection-adminCatalog')));
    vm.addCatalogItem(name: 'Saved item', category: 'Test', priceMinor: 1000);
    await _waitForAutosave(tester);
    expect(vm.hasUnsavedSettings, isFalse);
    final restarted = testViewModel(settingsStore: store);
    addTearDown(restarted.dispose);
    await restarted.initialize();
    expect(restarted.configuredMode, BusinessMode.retail);
    expect(
      restarted
          .catalogForMode(BusinessMode.retail)
          .any((item) => item.name == 'Saved item'),
      isTrue,
    );
  });
}
