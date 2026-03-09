import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'security_providers.dart';

// Provider to track if app is locked
final isAppLockedProvider = StateProvider<bool>((ref) => false);

class LockScreen extends ConsumerStatefulWidget {
  final bool isTest;
  
  const LockScreen({super.key, this.isTest = false});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _pinController = TextEditingController();
  bool _obscurePin = true;
  String? _errorMessage;
  int _attempts = 0;
  static const int maxAttempts = 5;

  @override
  void initState() {
    super.initState();
    // Try biometric on launch
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryBiometric();
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final biometricEnabled = ref.read(biometricEnabledProvider);
    if (!biometricEnabled) return;
    
    final isBiometricAvailable = await ref.read(isBiometricAvailableProvider.future);
    if (!isBiometricAvailable) return;
    
    final authenticate = ref.read(authenticateWithBiometricProvider);
    final success = await authenticate();
    
    if (success && mounted) {
      _unlockApp();
    }
  }

  void _unlockApp() {
    ref.read(isAppLockedProvider.notifier).state = false;
    if (widget.isTest) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinLength = ref.watch(pinLengthProvider);
    final biometricEnabled = ref.watch(biometricEnabledProvider);

    return PopScope(
      canPop: widget.isTest,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                // Lock icon
                Icon(
                  Icons.lock_outline,
                  size: 80,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 24),
                Text(
                  widget.isTest ? 'Test Lock Screen' : 'Enter PIN to Unlock',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 32),
                
                // PIN dots indicator
                _buildPinDots(pinLength),
                const SizedBox(height: 24),
                
                // Error message
                if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                
                // Attempts remaining
                if (_attempts > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      'Attempts remaining: ${maxAttempts - _attempts}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                
                // PIN input field
                TextField(
                  controller: _pinController,
                  obscureText: _obscurePin,
                  keyboardType: TextInputType.number,
                  maxLength: pinLength,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    letterSpacing: 16,
                  ),
                  enabled: _attempts < maxAttempts,
                  decoration: InputDecoration(
                    counterText: '',
                    border: const OutlineInputBorder(),
                    labelText: 'PIN',
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePin ? Icons.visibility : Icons.visibility_off),
                      onPressed: () {
                        setState(() {
                          _obscurePin = !_obscurePin;
                        });
                      },
                    ),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _errorMessage = null;
                    });
                    
                    if (value.length == pinLength) {
                      _verifyPin(value);
                    }
                  },
                ),
                const SizedBox(height: 24),
                
                // Biometric button
                if (biometricEnabled)
                  TextButton.icon(
                    onPressed: _tryBiometric,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Use Biometric'),
                  ),
                
                const Spacer(),
                
                // Forgot PIN
                TextButton(
                  onPressed: () => _showForgotPinDialog(context),
                  child: const Text('Forgot PIN?'),
                ),
                const SizedBox(height: 16),
                
                // Numpad
                _buildNumpad(pinLength),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPinDots(int length) {
    final currentPin = _pinController.text;
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        length,
        (index) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: index < currentPin.length
                ? Theme.of(context).colorScheme.primary
                : Colors.grey.shade300,
            border: Border.all(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNumpad(int pinLength) {
    return Column(
      children: [
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNumpadButton('1'),
              _buildNumpadButton('2'),
              _buildNumpadButton('3'),
            ],
          ),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNumpadButton('4'),
              _buildNumpadButton('5'),
              _buildNumpadButton('6'),
            ],
          ),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildNumpadButton('7'),
              _buildNumpadButton('8'),
              _buildNumpadButton('9'),
            ],
          ),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              const SizedBox(width: 80),
              _buildNumpadButton('0'),
              _buildNumpadButton('delete', isIcon: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNumpadButton(String value, {bool isIcon = false}) {
    return SizedBox(
      width: 80,
      height: 80,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: _attempts >= maxAttempts ? null : () => _handleNumpadTap(value),
          child: Center(
            child: isIcon
                ? const Icon(Icons.backspace_outlined, size: 28)
                : Text(
                    value,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _handleNumpadTap(String value) {
    final pinLength = ref.read(pinLengthProvider);
    
    if (value == 'delete') {
      if (_pinController.text.isNotEmpty) {
        _pinController.text = _pinController.text.substring(0, _pinController.text.length - 1);
        setState(() {});
      }
    } else {
      if (_pinController.text.length < pinLength) {
        _pinController.text += value;
        setState(() {});
        
        if (_pinController.text.length == pinLength) {
          _verifyPin(_pinController.text);
        }
      }
    }
  }

  Future<void> _verifyPin(String pin) async {
    final verifyPin = ref.read(verifyPinProvider);
    final success = await verifyPin(pin);
    
    if (success) {
      _unlockApp();
    } else {
      setState(() {
        _attempts++;
        _errorMessage = 'Incorrect PIN';
        _pinController.clear();
        
        if (_attempts >= maxAttempts) {
          _errorMessage = 'Too many attempts. Please reset your PIN.';
        }
      });
      
      // Haptic feedback for error
      HapticFeedback.heavyImpact();
    }
  }

  void _showForgotPinDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forgot PIN?'),
        content: const Text(
          'Resetting your PIN will clear all app data including transactions, accounts, and budgets. This action cannot be undone.\n\nAre you sure you want to continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _showResetConfirmation(context);
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Reset PIN'),
          ),
        ],
      ),
    );
  }

  void _showResetConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Reset'),
        content: const Text(
          'Type "RESET" to confirm that you want to clear all data and reset your PIN.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _resetApp();
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('RESET'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetApp() async {
    // Clear PIN
    final clearPin = ref.read(clearPinProvider);
    await clearPin();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN reset. Please restart the app.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      
      if (widget.isTest) {
        Navigator.of(context).pop();
      }
    }
  }
}
