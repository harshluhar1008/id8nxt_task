import 'package:permission_handler/permission_handler.dart';

/// The permissions the app cannot work without.
enum AppPermission { camera, location }

enum PermissionResult {
  granted,
  denied,

  /// "Don't ask again" (Android) or denied once (iOS): only Settings can
  /// change it now.
  permanentlyDenied,
}

abstract class PermissionService {
  /// Current state, without asking.
  Future<Map<AppPermission, PermissionResult>> check();

  /// Shows the system dialogs for anything not yet granted.
  Future<Map<AppPermission, PermissionResult>> request();

  /// Opens this app's page in the phone's Settings.
  Future<void> openSettings();
}

class DevicePermissionService implements PermissionService {
  static const _map = {
    AppPermission.camera: Permission.camera,
    AppPermission.location: Permission.locationWhenInUse,
  };

  static PermissionResult _result(PermissionStatus s) {
    if (s.isGranted || s.isLimited) return PermissionResult.granted;
    if (s.isPermanentlyDenied || s.isRestricted) {
      return PermissionResult.permanentlyDenied;
    }
    return PermissionResult.denied;
  }

  @override
  Future<Map<AppPermission, PermissionResult>> check() async => {
    for (final e in _map.entries) e.key: _result(await e.value.status),
  };

  @override
  Future<Map<AppPermission, PermissionResult>> request() async {
    final statuses = await _map.values.toList().request();
    return {for (final e in _map.entries) e.key: _result(statuses[e.value]!)};
  }

  @override
  Future<void> openSettings() => openAppSettings();
}
