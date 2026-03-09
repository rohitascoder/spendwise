import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Secure storage instance
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
  );
});

// Local auth instance
final localAuthProvider = Provider<LocalAuthentication>((ref) {
  return LocalAuthentication();
});

// Security settings keys
class SecurityKeys {
  static const appLockEnabled = 'app_lock_enabled';
  static const pinHash = 'pin_hash';
  static const pinLength = 'pin_length';
  static const biometricEnabled = 'biometric_enabled';
}

// App lock state provider
final appLockEnabledProvider = StateNotifierProvider<AppLockNotifier, bool>((ref) {
  return AppLockNotifier(ref);
});

class AppLockNotifier extends StateNotifier<bool> {
  final Ref ref;
  
  AppLockNotifier(this.ref) : super(false) {
    _loadAppLockState();
  }

  Future<void> _loadAppLockState() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(SecurityKeys.appLockEnabled) ?? false;
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SecurityKeys.appLockEnabled, enabled);
  }
}

// PIN length provider (4 or 6 digits)
final pinLengthProvider = StateNotifierProvider<PinLengthNotifier, int>((ref) {
  return PinLengthNotifier(ref);
});

class PinLengthNotifier extends StateNotifier<int> {
  final Ref ref;
  
  PinLengthNotifier(this.ref) : super(4) {
    _loadPinLength();
  }

  Future<void> _loadPinLength() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getInt(SecurityKeys.pinLength) ?? 4;
  }

  Future<void> setPinLength(int length) async {
    state = length;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SecurityKeys.pinLength, length);
  }
}

// PIN hash generation
String _hashPin(String pin) {
  final bytes = utf8.encode(pin);
  final digest = sha256.convert(bytes);
  return digest.toString();
}

// Check if PIN is set
final isPinSetProvider = FutureProvider<bool>((ref) async {
  final secureStorage = ref.watch(secureStorageProvider);
  final pinHash = await secureStorage.read(key: SecurityKeys.pinHash);
  return pinHash != null && pinHash.isNotEmpty;
});

// Verify PIN
final verifyPinProvider = Provider<Future<bool> Function(String)>((ref) {
  return (String pin) async {
    final secureStorage = ref.read(secureStorageProvider);
    final storedHash = await secureStorage.read(key: SecurityKeys.pinHash);
    final inputHash = _hashPin(pin);
    return storedHash == inputHash;
  };
});

// Set PIN
final setPinProvider = Provider<Future<void> Function(String)>((ref) {
  return (String pin) async {
    final secureStorage = ref.read(secureStorageProvider);
    final pinLength = ref.read(pinLengthProvider);
    
    if (pin.length != pinLength) {
      throw Exception('PIN length must be $pinLength digits');
    }
    
    final hash = _hashPin(pin);
    await secureStorage.write(key: SecurityKeys.pinHash, value: hash);
  };
});

// Clear PIN (for forgot PIN)
final clearPinProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    final secureStorage = ref.read(secureStorageProvider);
    await secureStorage.delete(key: SecurityKeys.pinHash);
    
    // Disable app lock when PIN is cleared
    await ref.read(appLockEnabledProvider.notifier).setAppLockEnabled(false);
    await ref.read(biometricEnabledProvider.notifier).setBiometricEnabled(false);
  };
});

// Biometric availability
final isBiometricAvailableProvider = FutureProvider<bool>((ref) async {
  final localAuth = ref.watch(localAuthProvider);
  try {
    final canAuthenticateWithBiometrics = await localAuth.canCheckBiometrics;
    final canAuthenticate = canAuthenticateWithBiometrics || await localAuth.isDeviceSupported();
    return canAuthenticate;
  } catch (e) {
    return false;
  }
});

// Biometric enabled state
final biometricEnabledProvider = StateNotifierProvider<BiometricNotifier, bool>((ref) {
  return BiometricNotifier(ref);
});

class BiometricNotifier extends StateNotifier<bool> {
  final Ref ref;
  
  BiometricNotifier(this.ref) : super(false) {
    _loadBiometricState();
  }

  Future<void> _loadBiometricState() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(SecurityKeys.biometricEnabled) ?? false;
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    state = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SecurityKeys.biometricEnabled, enabled);
  }
}

// Authenticate with biometrics
final authenticateWithBiometricProvider = Provider<Future<bool> Function()>((ref) {
  return () async {
    final localAuth = ref.read(localAuthProvider);
    try {
      return await localAuth.authenticate(
        localizedReason: 'Authenticate to access Spendwise',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (e) {
      return false;
    }
  };
});

// Get available biometric types
final availableBiometricsProvider = FutureProvider<List<BiometricType>>((ref) async {
  final localAuth = ref.watch(localAuthProvider);
  try {
    return await localAuth.getAvailableBiometrics();
  } catch (e) {
    return [];
  }
});
