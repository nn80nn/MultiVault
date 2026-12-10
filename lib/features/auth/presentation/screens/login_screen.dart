import 'dart:async';

import '../../../../core/theme/vault_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import '../../../../bootstrap.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/login_throttle.dart';
import '../widgets/biometric_button.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  int _failedAttempts = 0;
  Duration _lockRemaining = Duration.zero;
  Timer? _lockTimer;
  bool _isBiometricAvailable = false;
  List<BiometricType> _availableBiometrics = [];

  @override
  void initState() {
    super.initState();
    _checkBiometricAvailability();
    _restoreThrottle();
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _checkBiometricAvailability() async {
    try {
      final biometricService = ref.read(biometricServiceProvider);
      final settingsRepository = ref.read(settingsRepositoryProvider);

      // Check 1: Hardware support
      final isAvailable = await biometricService.isBiometricAvailable();
      final biometrics = await biometricService.getAvailableBiometrics();

      if (!isAvailable || biometrics.isEmpty) {
        if (mounted) {
          setState(() {
            _isBiometricAvailable = false;
            _availableBiometrics = [];
          });
        }
        return;
      }

      // Check 2: Biometrics enabled in app settings
      final settings = await settingsRepository.getSettings();
      if (!settings.biometricsEnabled) {
        if (mounted) {
          setState(() {
            _isBiometricAvailable = false;
            _availableBiometrics = biometrics;
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _isBiometricAvailable = true;
          _availableBiometrics = biometrics;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBiometricAvailable = false;
          _availableBiometrics = [];
        });
      }
    }
  }

  bool get _isLockedOut => _lockRemaining > Duration.zero;

  /// Reads the persisted failure count, so restarting the app does not
  /// reset the counter or end a lockout early.
  Future<void> _restoreThrottle() async {
    final throttle = ref.read(loginThrottleProvider);
    final state = await throttle.load();
    if (!mounted) return;
    setState(() => _failedAttempts = state.failures);
    _startLockCountdown(throttle.remaining(state));
  }

  void _startLockCountdown(Duration remaining) {
    _lockTimer?.cancel();
    setState(() => _lockRemaining = remaining);
    if (remaining <= Duration.zero) return;
    final until = DateTime.now().add(remaining);
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final left = until.difference(DateTime.now());
      if (!mounted) return timer.cancel();
      if (left <= Duration.zero) {
        timer.cancel();
        setState(() => _lockRemaining = Duration.zero);
      } else {
        setState(() => _lockRemaining = left);
      }
    });
  }

  static String _formatWait(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return minutes > 0
        ? '$minutes:${seconds.toString().padLeft(2, '0')}'
        : '${d.inSeconds} s';
  }

  Future<void> _handlePasswordLogin() async {
    if (_isLoading || _isLockedOut || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authRepository = ref.read(authRepositoryProvider);

      // Verify master password - returns derivedKey or null
      final derivedKey = await authRepository.verifyMasterPassword(
        _passwordController.text,
      );

      if (derivedKey == null) {
        final throttle = ref.read(loginThrottleProvider);
        final state = await throttle.recordFailure();
        if (!mounted) return;
        setState(() => _failedAttempts = state.failures);
        final wait = throttle.remaining(state);
        _startLockCountdown(wait);
        context.showSnackBar(
          wait > Duration.zero
              ? 'Too many failed attempts. Try again in ${_formatWait(wait)}.'
              : 'Incorrect password. Attempt ${state.failures} of '
                  '${LoginThrottle.freeAttempts}',
          isError: true,
        );
        return;
      }
      await ref.read(loginThrottleProvider).reset();

      // Validate key BEFORE opening the database to prevent a native crash
      final encryptionService = ref.read(encryptionServiceProvider);
      final isKeyValid =
          await validateDatabaseKey(encryptionService, derivedKey);
      if (!isKeyValid) {
        encryptionService.zeroMemory(derivedKey);
        if (mounted) _showDatabaseResetDialog();
        return;
      }

      await unlockVault(ref, derivedKey);
      if (mounted) _passwordController.clear();
    } catch (_) {
      if (mounted) {
        context.showSnackBar('Could not open the vault.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleBiometricLogin() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final biometricService = ref.read(biometricServiceProvider);
      final authRepository = ref.read(authRepositoryProvider);

      // Authenticate with biometrics
      final isAuthenticated = await biometricService.authenticate(
        reason: 'Authenticate to unlock your vault',
      );

      if (!isAuthenticated) {
        if (mounted) {
          context.showSnackBar(
            'Biometric authentication failed',
            isError: true,
          );
        }
        return;
      }

      // Get stored encryption key
      final storedKey = await authRepository.getBiometricKey();

      if (storedKey == null) {
        if (mounted) {
          context.showSnackBar(
            'No stored key found. Please use master password.',
            isError: true,
          );
        }
        return;
      }

      // Validate key BEFORE opening the database to prevent a native crash
      final encryptionService = ref.read(encryptionServiceProvider);
      final isKeyValid =
          await validateDatabaseKey(encryptionService, storedKey);
      if (!isKeyValid) {
        encryptionService.zeroMemory(storedKey);
        if (mounted) _showDatabaseResetDialog();
        return;
      }

      await unlockVault(ref, storedKey);
      await ref.read(loginThrottleProvider).reset();
    } catch (_) {
      if (mounted) {
        context.showSnackBar(
          'Could not open the vault. Try your master password.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// Shows a dialog when the database cannot be decrypted with the current key.
  /// Offers the user the option to reset the vault (delete all data).
  void _showDatabaseResetDialog() {
    showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.error_outline, size: 48, color: Colors.red),
        title: const Text('Vault Access Error'),
        content: const Text(
          'The vault database cannot be decrypted with the current password. '
          'This can happen when the app was re-installed or data was corrupted.\n\n'
          'You can reset the vault to start fresh, but all stored passwords will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset Vault'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed == true && mounted) {
        await resetVault(ref.read(secureStorageDatasourceProvider));
        if (mounted) {
          ref.read(lockStatusProvider.notifier).state = LockStatus.setupRequired;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colorScheme = context.colorScheme;

    return VaultCover(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title
            Text(
              'Welcome back',
              style: theme.textTheme.headlineMedium?.copyWith(
                letterSpacing: -1,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),

            // Subtitle
            Text(
              'Enter your master password to unlock',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),

            // Failed Attempts Warning
            if (_failedAttempts > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colorScheme.error.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: colorScheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isLockedOut
                            ? 'Too many failed attempts. Try again in '
                                '${_formatWait(_lockRemaining)}.'
                            : 'Failed attempts: $_failedAttempts of '
                                '${LoginThrottle.freeAttempts}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Password Field
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              enabled: !_isLoading && !_isLockedOut,
              decoration: InputDecoration(
                labelText: 'Master Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                ),
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your master password';
                }
                return null;
              },
              onFieldSubmitted: (_) => _handlePasswordLogin(),
            ),
            const SizedBox(height: 24),

            // Unlock Button
            FilledButton(
              onPressed:
                  _isLoading || _isLockedOut ? null : _handlePasswordLogin,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Unlock'),
            ),

            // Biometric Option
            if (_isBiometricAvailable) ...[
              const SizedBox(height: 24),

              // Divider with "or"
              Row(
                children: [
                  Expanded(child: Divider(color: colorScheme.outlineVariant)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'or',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: colorScheme.outlineVariant)),
                ],
              ),
              const SizedBox(height: 24),

              // Biometric Button
              Center(
                child: Column(
                  children: [
                    BiometricButton(
                      availableBiometrics: _availableBiometrics,
                      onPressed: _isLoading ? null : _handleBiometricLogin,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _availableBiometrics.contains(BiometricType.face)
                          ? 'Unlock with Face ID'
                          : _availableBiometrics.contains(
                              BiometricType.fingerprint,
                            )
                          ? 'Unlock with Fingerprint'
                          : 'Unlock with Biometrics',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 32),

            // Forgot Password Info
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'If you forgot your master password, you will need to '
                      'reset the app and lose all stored data.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
