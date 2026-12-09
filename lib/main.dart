import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'bootstrap.dart';
import 'core/di/providers.dart';
import 'features/auth/data/datasources/secure_storage_datasource.dart';
import 'services/autofill_service.dart';

Future<void> main() => _runVault();

@pragma('vm:entry-point')
Future<void> autofillMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = AutofillSessionService();
  try {
    await _runVault(await session.request());
  } catch (_) {
    await session.cancel();
  }
}

Future<void> _runVault([AutofillRequest? autofill]) async {
  WidgetsFlutterBinding.ensureInitialized();

  final result = await bootstrap();

  // Check if master password was previously configured
  // to route to login screen instead of always showing setup
  final secureStorage = SecureStorageDatasource();
  final configured = await secureStorage.getVaultCredentials() != null ||
      await secureStorage.getMasterConfigured() == 'true';
  final initialStatus =
      configured ? LockStatus.locked : LockStatus.setupRequired;

  runApp(
    ProviderScope(
      overrides: [
        ...createOverrides(result),
        if (autofill != null) autofillRequestProvider.overrideWithValue(autofill),
        lockStatusProvider.overrideWith((ref) => initialStatus),
      ],
      child: const MultivaultApp(),
    ),
  );
}
