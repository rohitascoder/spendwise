import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import 'security_providers.dart';
import 'lock_screen.dart';

class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLockEnabled = ref.watch(appLockEnabledProvider);
    final pinLength = ref.watch(pinLengthProvider);
    final biometricEnabled = ref.watch(biometricEnabledProvider);
    final isPinSetAsync = ref.watch(isPinSetProvider);
    final isBiometricAvailableAsync = ref.watch(isBiometricAvailableProvider);
    final availableBiometricsAsync = ref.watch(availableBiometricsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Security'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // App Lock Section
          _buildSectionHeader(context, 'App Lock'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Enable App Lock'),
                  subtitle: const Text('Lock app when opening'),
                  value: appLockEnabled,
                  onChanged: (value) async {
                    if (value) {
                      // Check if PIN is set, if not, prompt to set PIN
                      final isPinSet = await ref.read(isPinSetProvider.future);
                      if (!isPinSet) {
                        if (context.mounted) {
                          _showSetPinDialog(context, ref);
                        }
                        return;
                      }
                    }
                    await ref.read(appLockEnabledProvider.notifier).setAppLockEnabled(value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // PIN Section
          _buildSectionHeader(context, 'PIN'),
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('PIN Length'),
                  subtitle: Text('$pinLength digits'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showPinLengthDialog(context, ref),
                ),
                const Divider(height: 1),
                isPinSetAsync.when(
                  data: (isPinSet) => ListTile(
                    title: Text(isPinSet ? 'Change PIN' : 'Set PIN'),
                    subtitle: Text(isPinSet ? 'Update your PIN' : 'Create a new PIN'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _showSetPinDialog(context, ref),
                  ),
                  loading: () => const ListTile(
                    title: Text('Loading...'),
                  ),
                  error: (_, __) => const ListTile(
                    title: Text('Error loading PIN status'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Biometric Section
          _buildSectionHeader(context, 'Biometric'),
          Card(
            child: Column(
              children: [
                isBiometricAvailableAsync.when(
                  data: (isAvailable) {
                    if (!isAvailable) {
                      return const ListTile(
                        title: Text('Biometric not available'),
                        subtitle: Text('Your device does not support biometrics'),
                        leading: Icon(Icons.fingerprint, color: Colors.grey),
                      );
                    }
                    return SwitchListTile(
                      title: const Text('Use Biometric'),
                      subtitle: availableBiometricsAsync.when(
                        data: (biometrics) {
                          if (biometrics.contains(BiometricType.face)) {
                            return const Text('Use Face ID to unlock');
                          } else if (biometrics.contains(BiometricType.fingerprint)) {
                            return const Text('Use Fingerprint to unlock');
                          }
                          return const Text('Use biometrics to unlock');
                        },
                        loading: () => const Text('Checking available biometrics...'),
                        error: (_, __) => const Text('Use biometrics to unlock'),
                      ),
                      value: biometricEnabled,
                      onChanged: (value) async {
                        if (value) {
                          // Verify biometric works first
                          final authenticate = ref.read(authenticateWithBiometricProvider);
                          final success = await authenticate();
                          if (!success) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Biometric authentication failed'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                            return;
                          }
                        }
                        await ref.read(biometricEnabledProvider.notifier).setBiometricEnabled(value);
                      },
                    );
                  },
                  loading: () => const ListTile(
                    title: Text('Checking biometric availability...'),
                  ),
                  error: (_, __) => const ListTile(
                    title: Text('Error checking biometric'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Test Lock Section
          _buildSectionHeader(context, 'Test'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Test Lock Screen'),
              subtitle: const Text('Preview the lock screen'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const LockScreen(isTest: true),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  void _showPinLengthDialog(BuildContext context, WidgetRef ref) {
    final currentLength = ref.read(pinLengthProvider);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select PIN Length'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<int>(
              title: const Text('4 digits'),
              value: 4,
              groupValue: currentLength,
              onChanged: (value) async {
                if (value != null) {
                  await ref.read(pinLengthProvider.notifier).setPinLength(value);
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
            ),
            RadioListTile<int>(
              title: const Text('6 digits'),
              value: 6,
              groupValue: currentLength,
              onChanged: (value) async {
                if (value != null) {
                  await ref.read(pinLengthProvider.notifier).setPinLength(value);
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showSetPinDialog(BuildContext context, WidgetRef ref) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const SetPinScreen(),
      ),
    );
  }
}

class SetPinScreen extends ConsumerStatefulWidget {
  const SetPinScreen({super.key});

  @override
  ConsumerState<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends ConsumerState<SetPinScreen> {
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  int _step = 0; // 0 = enter PIN, 1 = confirm PIN
  bool _obscurePin = true;
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pinLength = ref.watch(pinLengthProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_step == 0 ? 'Set PIN' : 'Confirm PIN'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _step == 0 ? 'Enter your PIN' : 'Confirm your PIN',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Use $pinLength digits',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey,
                  ),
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
            
            // PIN input field
            TextField(
              controller: _step == 0 ? _pinController : _confirmPinController,
              obscureText: _obscurePin,
              keyboardType: TextInputType.number,
              maxLength: pinLength,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                letterSpacing: 16,
              ),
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
                  _handlePinComplete(value);
                }
              },
            ),
            const SizedBox(height: 24),
            
            // Numpad
            Expanded(
              child: _buildNumpad(pinLength),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinDots(int length) {
    final currentPin = _step == 0 ? _pinController.text : _confirmPinController.text;
    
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
          onTap: () => _handleNumpadTap(value),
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
    final controller = _step == 0 ? _pinController : _confirmPinController;
    final pinLength = ref.read(pinLengthProvider);
    
    if (value == 'delete') {
      if (controller.text.isNotEmpty) {
        controller.text = controller.text.substring(0, controller.text.length - 1);
        setState(() {});
      }
    } else {
      if (controller.text.length < pinLength) {
        controller.text += value;
        setState(() {});
        
        if (controller.text.length == pinLength) {
          _handlePinComplete(controller.text);
        }
      }
    }
  }

  Future<void> _handlePinComplete(String pin) async {
    if (_step == 0) {
      // First PIN entry, move to confirmation
      setState(() {
        _step = 1;
        _errorMessage = null;
      });
    } else {
      // Confirm PIN
      final enteredPin = _pinController.text;
      if (pin != enteredPin) {
        setState(() {
          _errorMessage = 'PINs do not match';
          _confirmPinController.clear();
        });
        return;
      }
      
      // Set the PIN
      final setPin = ref.read(setPinProvider);
      await setPin(pin);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PIN set successfully'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    }
  }
}
