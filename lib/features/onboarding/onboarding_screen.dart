import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/permissions/permission_handler_service.dart';
import '../../core/sms_parser/sms_import_service.dart';
import '../../core/database/providers.dart';
import '../../shared/widgets/main_shell.dart';

// Onboarding complete flag key
const String _onboardingCompleteKey = 'onboarding_complete';

/// Check if onboarding is complete
Future<bool> isOnboardingComplete() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_onboardingCompleteKey) ?? false;
}

/// Mark onboarding as complete
Future<void> completeOnboarding() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_onboardingCompleteKey, true);
}

/// Onboarding step enum
enum OnboardingStep { welcome, permission, importing }

/// Onboarding screen state
class OnboardingState {
  final OnboardingStep currentStep;
  final bool isLoading;
  final bool isImporting;
  final ImportResult? importResult;
  final String? error;

  const OnboardingState({
    this.currentStep = OnboardingStep.welcome,
    this.isLoading = false,
    this.isImporting = false,
    this.importResult,
    this.error,
  });

  OnboardingState copyWith({
    OnboardingStep? currentStep,
    bool? isLoading,
    bool? isImporting,
    ImportResult? importResult,
    String? error,
  }) {
    return OnboardingState(
      currentStep: currentStep ?? this.currentStep,
      isLoading: isLoading ?? this.isLoading,
      isImporting: isImporting ?? this.isImporting,
      importResult: importResult ?? this.importResult,
      error: error,
    );
  }
}

/// Onboarding notifier
class OnboardingNotifier extends StateNotifier<OnboardingState> {
  final Ref _ref;

  OnboardingNotifier(this._ref) : super(const OnboardingState());

  void nextStep() {
    switch (state.currentStep) {
      case OnboardingStep.welcome:
        state = state.copyWith(currentStep: OnboardingStep.permission);
        break;
      case OnboardingStep.permission:
        state = state.copyWith(currentStep: OnboardingStep.importing);
        break;
      case OnboardingStep.importing:
        // Already done - handled by completeImport
        break;
    }
  }

  void previousStep() {
    switch (state.currentStep) {
      case OnboardingStep.welcome:
        // Already at first step
        break;
      case OnboardingStep.permission:
        state = state.copyWith(currentStep: OnboardingStep.welcome);
        break;
      case OnboardingStep.importing:
        state = state.copyWith(currentStep: OnboardingStep.permission);
        break;
    }
  }

  Future<void> requestPermissions() async {
    state = state.copyWith(isLoading: true, error: null);
    
    try {
      final permissionService = _ref.read(permissionHandlerServiceProvider);
      await permissionService.requestSmsPermissions();
      
      // Check if permissions are granted
      final status = await permissionService.checkPermissions();
      if (status.smsGranted) {
        // Proceed to import step
        state = state.copyWith(
          isLoading: false,
          currentStep: OnboardingStep.importing,
        );
        // Start importing
        await importSms();
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'SMS permission is required to import transactions',
        );
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to request permissions: $e',
      );
    }
  }

  Future<void> importSms() async {
    state = state.copyWith(isImporting: true, error: null);
    
    try {
      final db = _ref.read(databaseProvider);
      final importService = _ref.read(smsImportServiceProvider);
      
      final result = await importService.importSms(db);
      
      state = state.copyWith(
        isImporting: false,
        importResult: result,
      );
      
      // Complete onboarding
      await completeOnboarding();
    } catch (e) {
      state = state.copyWith(
        isImporting: false,
        error: 'Failed to import SMS: $e',
      );
    }
  }

  void skipImport() async {
    await completeOnboarding();
  }
}

/// Provider for onboarding state
final onboardingProvider =
    StateNotifierProvider<OnboardingNotifier, OnboardingState>((ref) {
  return OnboardingNotifier(ref);
});

/// Main onboarding screen widget
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingProvider);

    return Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _buildStep(context, ref, state),
        ),
      ),
    );
  }

  Widget _buildStep(BuildContext context, WidgetRef ref, OnboardingState state) {
    switch (state.currentStep) {
      case OnboardingStep.welcome:
        return _WelcomeStep(key: const ValueKey('welcome'));
      case OnboardingStep.permission:
        return _PermissionStep(key: const ValueKey('permission'));
      case OnboardingStep.importing:
        return _ImportingStep(key: const ValueKey('importing'));
    }
  }
}

/// Welcome step - Step 1
class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // App illustration/icon
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(60),
            ),
            child: Icon(
              Icons.account_balance_wallet,
              size: 64,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 32),
          
          // Welcome title
          Text(
            'Welcome to Spendwise',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          
          // Description
          Text(
            'Track your expenses, manage budgets, and understand your spending habits - all in one place.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          
          // Features list
          _FeatureItem(
            icon: Icons.sms,
            title: 'Auto-import Transactions',
            description: 'Import bank SMS alerts automatically',
          ),
          const SizedBox(height: 12),
          _FeatureItem(
            icon: Icons.pie_chart,
            title: 'Smart Budgets',
            description: 'Set and track category-wise budgets',
          ),
          const SizedBox(height: 12),
          _FeatureItem(
            icon: Icons.security,
            title: 'Private & Secure',
            description: 'Your data stays on your device',
          ),
          
          const Spacer(),
          
          // Get started button
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                // Access the provider through the InheritedWidget
                final container = ProviderScope.containerOf(context);
                container.read(onboardingProvider.notifier).nextStep();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Get Started'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Feature item widget
class _FeatureItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _FeatureItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: theme.colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: theme.colorScheme.secondary,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Permission step - Step 2
class _PermissionStep extends ConsumerWidget {
  const _PermissionStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(onboardingProvider);

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // SMS icon
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: theme.colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(60),
            ),
            child: Icon(
              Icons.sms,
              size: 64,
              color: theme.colorScheme.tertiary,
            ),
          ),
          const SizedBox(height: 32),
          
          // Title
          Text(
            'Allow SMS Access',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          
          // Description
          Text(
            'To automatically import your bank transactions, we need permission to read SMS messages from your device.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          
          // Privacy note
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lock,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Your data never leaves your device. We only read transaction SMS from banks.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Error message
          if (state.error != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    color: theme.colorScheme.error,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.error!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          
          const Spacer(),
          
          // Buttons
          Row(
            children: [
              // Skip button
              Expanded(
                child: OutlinedButton(
                  onPressed: state.isLoading
                      ? null
                      : () async {
                          await completeOnboarding();
                          if (context.mounted) {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const MainShell(),
                              ),
                            );
                          }
                        },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Skip'),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Grant permission button
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: state.isLoading
                      ? null
                      : () {
                          ref.read(onboardingProvider.notifier).requestPermissions();
                        },
                  child: state.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Grant Permission'),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Importing step - Step 3
class _ImportingStep extends ConsumerWidget {
  const _ImportingStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final state = ref.watch(onboardingProvider);

    // If import is complete, show result
    if (state.importResult != null && !state.isImporting) {
      return _ImportResultView(result: state.importResult!);
    }

    // Show importing progress
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Loading indicator
          const SizedBox(
            width: 80,
            height: 80,
            child: CircularProgressIndicator(),
          ),
          const SizedBox(height: 32),
          
          // Title
          Text(
            'Importing your transactions...',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          
          // Description
          Text(
            'We\'re scanning your SMS for bank transactions. This may take a moment.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          
          // Error message
          if (state.error != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                state.error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          
          const SizedBox(height: 48),
          
          // Skip button
          TextButton(
            onPressed: () async {
              await completeOnboarding();
              if (context.mounted) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => const MainShell(),
                  ),
                );
              }
            },
            child: const Text('Skip & Continue to App'),
          ),
        ],
      ),
    );
  }
}

/// Import result view
class _ImportResultView extends StatelessWidget {
  final ImportResult result;

  const _ImportResultView({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Success icon
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.green.shade100,
              borderRadius: BorderRadius.circular(40),
            ),
            child: Icon(
              Icons.check,
              size: 48,
              color: Colors.green.shade700,
            ),
          ),
          const SizedBox(height: 24),
          
          // Title
          Text(
            'Import Complete!',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          
          // Result summary
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _ResultRow(
                  icon: Icons.receipt_long,
                  label: 'Total SMS found',
                  value: '${result.total}',
                ),
                const Divider(height: 24),
                _ResultRow(
                  icon: Icons.add_circle,
                  label: 'Imported',
                  value: '${result.imported}',
                  valueColor: Colors.green,
                ),
                const Divider(height: 24),
                _ResultRow(
                  icon: Icons.copy_all,
                  label: 'Duplicates skipped',
                  value: '${result.duplicatesSkipped}',
                  valueColor: Colors.orange,
                ),
                if (result.failed > 0) ...[
                  const Divider(height: 24),
                  _ResultRow(
                    icon: Icons.error,
                    label: 'Failed',
                    value: '${result.failed}',
                    valueColor: theme.colorScheme.error,
                  ),
                ],
              ],
            ),
          ),
          
          const Spacer(),
          
          // Continue button
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => const MainShell(),
                  ),
                );
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Continue to App'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Result row widget
class _ResultRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _ResultRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
