import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/di/providers.dart';
import 'features/auth/data/datasources/secure_storage_datasource.dart';
import 'features/vault/data/database/app_database.dart';
import 'services/encryption_service.dart';

class BootstrapResult {
  final SharedPreferences prefs;
  final AppDatabase? database;

  BootstrapResult({required this.prefs, this.database});
}

Future<BootstrapResult> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();

  // SECURITY: Database is NOT opened here anymore
  // It will only be opened after user enters master password
  // This prevents access to encrypted data without authentication
  return BootstrapResult(prefs: prefs, database: null);
}

Future<void> unlockVault(WidgetRef ref, Uint8List vaultKey) async {
  final encryption = ref.read(encryptionServiceProvider);
  AppDatabase? database;
  var unlocked = false;
  try {
    await ref.read(vaultDatabaseClosingProvider);
    if (!ref.context.mounted) return;

    database = await AppDatabase.openEncrypted(
      encryption.getDatabaseKey(vaultKey),
    );
    if (!ref.context.mounted) return;

    ref.read(appDatabaseProvider.notifier).state = database;
    ref.read(encryptionKeyProvider.notifier).state = vaultKey;
    ref.read(lockStatusProvider.notifier).state = LockStatus.unlocked;
    unlocked = true;
  } finally {
    if (!unlocked) {
      encryption.zeroMemory(vaultKey);
      await database?.close();
    }
  }
}

Future<T> runVaultFileDialog<T>(
  WidgetRef ref,
  Future<T> Function() open,
) async {
  final dialog = ref.read(vaultFileDialogProvider.notifier);
  dialog.state = true;
  try {
    return await open();
  } finally {
    dialog.state = false;
  }
}

/// Returns true if the derived key can decrypt the existing database.
/// Call this BEFORE [unlockVault] to prevent a native crash on HMAC failure.
Future<bool> validateDatabaseKey(
  EncryptionService encryptionService,
  Uint8List derivedKey,
) async {
  final dbKey = encryptionService.getDatabaseKey(derivedKey);
  return AppDatabase.validateKey(dbKey);
}

/// Deletes all vault data: database file + secure storage.
Future<void> resetVault(SecureStorageDatasource storage) async {
  await storage.deleteAll();
  await AppDatabase.deleteFiles();
}

List<Override> createOverrides(BootstrapResult result) {
  final overrides = <Override>[
    sharedPreferencesProvider.overrideWithValue(result.prefs),
  ];

  if (result.database != null) {
    overrides.add(appDatabaseProvider.overrideWith((ref) => result.database));
  }

  return overrides;
}
