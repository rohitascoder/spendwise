import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/settings/lock_screen.dart';
import 'features/settings/security_providers.dart';
import 'shared/theme/app_theme.dart';
import 'shared/widgets/main_shell.dart';

// Theme mode provider
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.system) {
    _loadThemeMode();
  }

  static const _themeModeKey = 'theme_mode';

  Future<void> _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final themeModeIndex = prefs.getInt(_themeModeKey);
    if (themeModeIndex != null && themeModeIndex < ThemeMode.values.length) {
      state = ThemeMode.values[themeModeIndex];
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_themeModeKey, mode.index);
  }

  Future<void> toggleTheme() async {
    final newMode = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    await setThemeMode(newMode);
  }
}

class SpendwiseApp extends ConsumerStatefulWidget {
  const SpendwiseApp({super.key});

  @override
  ConsumerState<SpendwiseApp> createState() => _SpendwiseAppState();
}

class _SpendwiseAppState extends ConsumerState<SpendwiseApp> with WidgetsBindingObserver {
  DateTime? _pausedTime;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
        // App is in background - record the time
        _pausedTime = DateTime.now();
        break;
      case AppLifecycleState.resumed:
        // App is in foreground - check if we need to show lock screen
        if (_pausedTime != null) {
          final difference = DateTime.now().difference(_pausedTime!);
          // If app was in background for more than 5 seconds, show lock screen
          if (difference.inSeconds > 5) {
            _checkAndShowLockScreen();
          }
        }
        _pausedTime = null;
        break;
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.detached:
        break;
      case AppLifecycleState.hidden:
        break;
    }
  }

  Future<void> _checkAndShowLockScreen() async {
    final appLockEnabled = ref.read(appLockEnabledProvider);
    if (!appLockEnabled) return;
    
    // Check if already locked
    final isLocked = ref.read(isAppLockedProvider);
    if (isLocked) return;
    
    // Mark as locked and show lock screen
    ref.read(isAppLockedProvider.notifier).state = true;
    
    if (mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (context) => const LockScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Spendwise',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: const MainShell(),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize SharedPreferences
  await SharedPreferences.getInstance();
  
  runApp(
    const ProviderScope(
      child: SpendwiseApp(),
    ),
  );
}
