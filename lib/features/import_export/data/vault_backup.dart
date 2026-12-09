import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show listEquals;

import '../../../core/constants/app_constants.dart';
import '../../../services/encryption_service.dart';
import '../../vault/data/database/app_database.dart';
import '../../vault/domain/entities/password_entry.dart' as vault;

class VaultBackup {
  VaultBackup(this._encryption);

  static const maxBytes = 50 * 1024 * 1024;
  static const _iterations = 100000;
  static const _header = [0x4d, 0x56, 0x42, 0x02];
  final EncryptionService _encryption;

  Future<Uint8List> export(
    AppDatabase db,
    Uint8List vaultKey,
    String password,
  ) async {
    final snapshot = await db.transaction(() async {
      String decrypt(String value) => _encryption.decryptText(value, vaultKey);
      return {
        'categories': (await db.select(db.categories).get())
            .map((row) => row.toJson())
            .toList(),
        'entries': (await db.select(db.passwordEntries).get()).map((row) {
          return _convertEntry(row, decrypt).toJson();
        }).toList(),
        'history': (await db.select(db.passwordHistoryEntries).get()).map((
          row,
        ) {
          return row
              .copyWith(encryptedOldPassword: decrypt(row.encryptedOldPassword))
              .toJson();
        }).toList(),
        'seedPhrases': (await db.select(db.seedPhrases).get()).map((row) {
          return _convertSeed(row, decrypt).toJson();
        }).toList(),
      };
    });

    final salt = _encryption.generateSecureRandomBytes(AppConstants.saltLength);
    final backupKey = await _encryption.deriveKey(
      password,
      salt,
      iterations: _iterations,
    );
    try {
      final ciphertext = base64Decode(
        _encryption.encryptText(jsonEncode(snapshot), backupKey),
      );
      final size = _header.length + salt.length + ciphertext.length;
      if (size > maxBytes) {
        throw const FormatException('Vault backup too large');
      }
      return Uint8List(size)
        ..setAll(0, _header)
        ..setAll(_header.length, salt)
        ..setAll(_header.length + salt.length, ciphertext);
    } finally {
      _encryption.zeroMemory(backupKey);
    }
  }

  Future<void> restore(
    AppDatabase db,
    Uint8List Function() getVaultKey,
    String password,
    Uint8List bytes,
  ) async {
    final ciphertextOffset = _header.length + AppConstants.saltLength;
    if (bytes.length > maxBytes ||
        bytes.length <= ciphertextOffset + 28 ||
        !listEquals(_header, Uint8List.sublistView(bytes, 0, _header.length))) {
      throw const FormatException('Unsupported or damaged vault backup');
    }

    final snapshot = await _decryptSnapshot(password, bytes, _header.length);

    final vaultKey = getVaultKey();

    List<T> readRows<T>(String name, T Function(Map<String, dynamic>) read) {
      return (snapshot[name] as List)
          .cast<Map<String, dynamic>>()
          .map(read)
          .toList();
    }

    String encrypt(String value) => _encryption.encryptText(value, vaultKey);
    final categories = readRows('categories', Category.fromJson);
    final entries = readRows('entries', (json) {
      return _convertEntry(PasswordEntry.fromJson(json), encrypt);
    });
    final history = readRows('history', (json) {
      final row = PasswordHistoryEntry.fromJson(json);
      return row.copyWith(
        encryptedOldPassword: encrypt(row.encryptedOldPassword),
      );
    });
    final phrases = readRows('seedPhrases', (json) {
      return _convertSeed(SeedPhrase.fromJson(json), encrypt);
    });

    await db.transaction(() async {
      if ((await (db.select(db.passwordEntries)..limit(1)).get()).isNotEmpty ||
          (await (db.select(db.seedPhrases)..limit(1)).get()).isNotEmpty ||
          (await (db.select(
            db.passwordHistoryEntries,
          )..limit(1)).get()).isNotEmpty) {
        throw const VaultBackupNeedsEmptyVault();
      }
      await db.delete(db.categories).go();
      await db.batch((batch) {
        batch.insertAll(db.categories, categories);
        batch.insertAll(db.passwordEntries, entries);
        batch.insertAll(db.passwordHistoryEntries, history);
        batch.insertAll(db.seedPhrases, phrases);
      });
    });
  }

  /// Reads the password-only encrypted export produced before the full backup.
  Future<List<vault.PasswordEntry>> readLegacyPasswords(
    String password,
    Uint8List bytes,
  ) async {
    final snapshot = await _decryptSnapshot(password, bytes, 0);
    if (snapshot['version'] != 1) {
      throw const FormatException('Unsupported legacy vault export');
    }
    return (snapshot['entries'] as List).cast<Map<String, dynamic>>().map((
      row,
    ) {
      return vault.PasswordEntry(
        id: row['id'] as String,
        title: row['title'] as String,
        username: row['username'] as String,
        encryptedPassword: row['encryptedPassword'] as String,
        url: row['url'] as String?,
        encryptedNotes: row['encryptedNotes'] as String?,
        categoryId: row['categoryId'] as String,
        isFavorite: row['isFavorite'] as bool,
        faviconUrl: row['faviconUrl'] as String?,
        customFields: row['customFields'] as String?,
        createdAt: DateTime.parse(row['createdAt'] as String),
        updatedAt: DateTime.parse(row['updatedAt'] as String),
      );
    }).toList();
  }

  Future<Map<String, dynamic>> _decryptSnapshot(
    String password,
    Uint8List bytes,
    int saltOffset,
  ) async {
    final ciphertextOffset = saltOffset + AppConstants.saltLength;
    if (bytes.length > maxBytes || bytes.length <= ciphertextOffset + 28) {
      throw const FormatException('Invalid vault backup size');
    }

    final salt = Uint8List.sublistView(bytes, saltOffset, ciphertextOffset);
    final backupKey = await _encryption.deriveKey(
      password,
      salt,
      iterations: _iterations,
    );
    try {
      final ciphertext = Uint8List.sublistView(bytes, ciphertextOffset);
      final decrypted = _encryption.decryptText(
        base64Encode(ciphertext),
        backupKey,
      );
      return jsonDecode(decrypted) as Map<String, dynamic>;
    } finally {
      _encryption.zeroMemory(backupKey);
    }
  }

  PasswordEntry _convertEntry(
    PasswordEntry row,
    String Function(String) convert,
  ) {
    return row.copyWith(
      encryptedPassword: convert(row.encryptedPassword),
      encryptedNotes: Value(
        row.encryptedNotes == null ? null : convert(row.encryptedNotes!),
      ),
      customFields: Value(
        row.customFields == null ? null : convert(row.customFields!),
      ),
      encryptedTotpSecret: Value(
        row.encryptedTotpSecret == null
            ? null
            : convert(row.encryptedTotpSecret!),
      ),
    );
  }

  SeedPhrase _convertSeed(SeedPhrase row, String Function(String) convert) {
    return row.copyWith(
      encryptedPhrase: convert(row.encryptedPhrase),
      encryptedNotes: Value(
        row.encryptedNotes == null ? null : convert(row.encryptedNotes!),
      ),
    );
  }
}

class VaultBackupNeedsEmptyVault implements Exception {
  const VaultBackupNeedsEmptyVault();
}
