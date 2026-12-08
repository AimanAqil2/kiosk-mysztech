import 'package:kiosk/data/repositories/kiosk_settings_store.dart';
import 'package:kiosk/data/repositories/staff_credentials_store.dart';
import 'package:kiosk/data/repositories/universal_catalog_repository.dart';
import 'package:kiosk/domain/models/universal_kiosk_models.dart';
import 'package:kiosk/domain/services/staff_access.dart';
import 'package:kiosk/ui/features/universal_kiosk/universal_kiosk_view_model.dart';

const testStaffPin = '246810';
final _credentials = Expando<MemoryStaffCredentialsStore>();

UniversalKioskViewModel testViewModel({
  UniversalCatalogRepository repository =
      const LocalUniversalCatalogRepository(),
  KioskSettingsStore? settingsStore,
  StaffCredentialsStore? credentialsStore,
  StaffAccess? staffAccess,
  bool allowLegacySetupUpgrade = false,
  // Preserve coverage of the paused Services implementation. Production uses
  // the view model's default false; availability tests explicitly use false.
  bool servicesEnabled = true,
  DateTime Function()? clock,
}) {
  final settings = settingsStore ?? MemoryKioskSettingsStore();
  final credentials =
      credentialsStore ??
      (_credentials[settings] ??= MemoryStaffCredentialsStore());
  return UniversalKioskViewModel(
    repository: repository,
    settingsStore: settings,
    allowLegacySetupUpgrade: allowLegacySetupUpgrade,
    servicesEnabled: servicesEnabled,
    clock: clock,
    staffAccess:
        staffAccess ?? StaffAccess(store: credentials, iterations: 1000),
  );
}

Future<void> openTestConfiguration(UniversalKioskViewModel vm) async {
  if (vm.isActivated) {
    await vm.startNewOrder();
    vm.requestStaffAccess();
    await vm.unlockStaff(testStaffPin);
  } else {
    await vm.beginAdminSetup();
  }
}

Future<void> configureTestMode(
  UniversalKioskViewModel vm,
  BusinessMode mode,
) async {
  await openTestConfiguration(vm);
  vm.setConfiguredMode(mode);
  await vm.continueAdminMode();
  await vm.activateKiosk(pin: testStaffPin, confirmPin: testStaffPin);
}

Future<void> startTestMode(
  UniversalKioskViewModel vm,
  BusinessMode mode,
) async {
  await configureTestMode(vm, mode);
  await vm.startMode(mode);
}

Future<void> openTestCatalog(UniversalKioskViewModel vm) async {
  await vm.startMode(vm.configuredMode);
  if (vm.configuredMode == BusinessMode.food) {
    await vm.chooseOrderType(OrderType.takeaway);
  }
}
