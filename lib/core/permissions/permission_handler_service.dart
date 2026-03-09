import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// Permission status wrapper for the app
class AppPermissionStatus {
  final PermissionStatus readSms;
  final PermissionStatus receiveSms;
  final PermissionStatus camera;

  const AppPermissionStatus({
    required this.readSms,
    required this.receiveSms,
    required this.camera,
  });

  bool get allGranted =>
      readSms.isGranted && receiveSms.isGranted && camera.isGranted;

  bool get smsGranted => readSms.isGranted && receiveSms.isGranted;

  AppPermissionStatus copyWith({
    PermissionStatus? readSms,
    PermissionStatus? receiveSms,
    PermissionStatus? camera,
  }) {
    return AppPermissionStatus(
      readSms: readSms ?? this.readSms,
      receiveSms: receiveSms ?? this.receiveSms,
      camera: camera ?? this.camera,
    );
  }
}

/// Permission handler service for managing app permissions
class PermissionHandlerService {
  /// Check all required permissions status
  Future<AppPermissionStatus> checkPermissions() async {
    final readSms = await Permission.sms.status;
    final receiveSms = await Permission.smsReceive.status;
    final camera = await Permission.camera.status;

    return AppPermissionStatus(
      readSms: readSms,
      receiveSms: receiveSms,
      camera: camera,
    );
  }

  /// Request READ_SMS permission
  Future<PermissionStatus> requestReadSmsPermission() async {
    final status = await Permission.sms.request();
    return status;
  }

  /// Request RECEIVE_SMS permission
  Future<PermissionStatus> requestReceiveSmsPermission() async {
    final status = await Permission.smsReceive.request();
    return status;
  }

  /// Request CAMERA permission
  Future<PermissionStatus> requestCameraPermission() async {
    final status = await Permission.camera.request();
    return status;
  }

  /// Request all SMS-related permissions (READ_SMS and RECEIVE_SMS)
  Future<AppPermissionStatus> requestSmsPermissions() async {
    final readSms = await Permission.sms.request();
    final receiveSms = await Permission.smsReceive.request();
    final camera = await Permission.camera.status;

    return AppPermissionStatus(
      readSms: readSms,
      receiveSms: receiveSms,
      camera: camera,
    );
  }

  /// Request all required permissions
  Future<AppPermissionStatus> requestAllPermissions() async {
    final results = await [
      Permission.sms,
      Permission.smsReceive,
      Permission.camera,
    ].request();

    return AppPermissionStatus(
      readSms: results[Permission.sms] ?? PermissionStatus.denied,
      receiveSms: results[Permission.smsReceive] ?? PermissionStatus.denied,
      camera: results[Permission.camera] ?? PermissionStatus.denied,
    );
  }

  /// Check if SMS permission is permanently denied
  Future<bool> isSmsPermissionPermanentlyDenied() async {
    final status = await Permission.sms.status;
    return status.isPermanentlyDenied;
  }

  /// Check if camera permission is permanently denied
  Future<bool> isCameraPermissionPermanentlyDenied() async {
    final status = await Permission.camera.status;
    return status.isPermanentlyDenied;
  }

  /// Open app settings
  Future<bool> openSettings() async {
    return await openAppSettings();
  }
}

/// Riverpod provider for PermissionHandlerService
final permissionHandlerServiceProvider =
    Provider<PermissionHandlerService>((ref) {
  return PermissionHandlerService();
});

/// State notifier for permission status
class PermissionNotifier extends StateNotifier<AppPermissionStatus> {
  final PermissionHandlerService _service;

  PermissionNotifier(this._service)
      : super(const AppPermissionStatus(
          readSms: PermissionStatus.denied,
          receiveSms: PermissionStatus.denied,
          camera: PermissionStatus.denied,
        )) {
    checkPermissions();
  }

  Future<void> checkPermissions() async {
    state = await _service.checkPermissions();
  }

  Future<void> requestSmsPermissions() async {
    state = await _service.requestSmsPermissions();
  }

  Future<void> requestCameraPermission() async {
    final camera = await _service.requestCameraPermission();
    state = state.copyWith(camera: camera);
  }

  Future<void> requestAllPermissions() async {
    state = await _service.requestAllPermissions();
  }

  Future<void> openSettings() async {
    await _service.openSettings();
  }
}

/// Riverpod provider for permission state management
final permissionProvider =
    StateNotifierProvider<PermissionNotifier, AppPermissionStatus>((ref) {
  final service = ref.watch(permissionHandlerServiceProvider);
  return PermissionNotifier(service);
});
