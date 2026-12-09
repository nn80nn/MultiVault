import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multivault/core/constants/app_constants.dart';
import 'package:multivault/features/import_export/data/vault_backup.dart';
import 'package:multivault/features/vault/data/database/app_database.dart';
import 'package:multivault/features/vault/data/repositories/vault_repository_impl.dart';
import 'package:multivault/features/vault/domain/entities/password_entry.dart'
    as vault;
import 'package:multivault/services/encryption_service.dart';

void main() {
  test(
    'reads the password-only backup format used by earlier builds',
    () async {
      final encryption = EncryptionService();
      final salt = encryption.generateSecureRandomBytes(
        AppConstants.saltLength,
      );
      const password = 'Test-only backup password';
      final key = await encryption.deriveKey(password, salt);
      final legacyArchive = {
        'version': 1,
        'entries': [
          {
            'id': 'example',
            'title': 'Legacy entry',
            'username': 'tester',
            'encryptedPassword': ' spaced password ',
            'encryptedNotes': 'Legacy notes',
            'categoryId': 'legacy-category',
            'isFavorite': true,
            'customFields': 'Legacy extra field',
            'createdAt': '2025-01-01T00:00:00.000Z',
            'updatedAt': '2025-01-01T00:00:00.000Z',
          },
        ],
      };
      final ciphertext = encryption.encryptText(jsonEncode(legacyArchive), key);
      final bytes = Uint8List.fromList([...salt, ...base64Decode(ciphertext)]);

      final entries = await VaultBackup(
        encryption,
      ).readLegacyPasswords(password, bytes);
      expect(entries.single.encryptedPassword, ' spaced password ');
      expect(entries.single.encryptedNotes, 'Legacy notes');
      expect(entries.single.customFields, 'Legacy extra field');
      expect(entries.single.isFavorite, isTrue);
    },
  );

  test(
    'full backup restores secrets using the destination vault key',
    () async {
      final source = AppDatabase(NativeDatabase.memory());
      final destination = AppDatabase(NativeDatabase.memory());
      addTearDown(source.close);
      addTearDown(destination.close);
      final encryption = EncryptionService();
      final sourceKey = encryption.generateSecureRandomBytes(
        AppConstants.keyLength,
      );
      final destinationKey = encryption.generateSecureRandomBytes(
        AppConstants.keyLength,
      );
      final backup = VaultBackup(encryption);
      const password = 'Test-only backup password';
      final now = DateTime.utc(2025, 1, 1);

      final category = (await source.categoryDao.getAll()).first;
      final destinationDefaultIds = (await destination.categoryDao.getAll())
          .map((row) => row.id)
          .toList();
      String encrypt(String value) => encryption.encryptText(value, sourceKey);

      await source
          .into(source.passwordEntries)
          .insert(
            PasswordEntriesCompanion.insert(
              id: 'password',
              title: 'Test Site',
              username: 'test',
              encryptedPassword: encrypt('Site password'),
              encryptedNotes: Value(encrypt('Site note')),
              encryptedTotpSecret: Value(encrypt('TOTP test secret')),
              customFields: Value(encrypt('Custom field')),
              categoryId: category.id,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await source
          .into(source.passwordHistoryEntries)
          .insert(
            PasswordHistoryEntriesCompanion.insert(
              id: 'history',
              entryId: 'password',
              encryptedOldPassword: encrypt('Previous password'),
              changedAt: now,
            ),
          );
      await source
          .into(source.seedPhrases)
          .insert(
            SeedPhrasesCompanion.insert(
              id: 'seed',
              name: 'Test Seed',
              encryptedPhrase: encrypt('Synthetic seed words'),
              encryptedNotes: Value(encrypt('Seed note')),
              createdAt: now,
              updatedAt: now,
            ),
          );

      final bytes = await backup.export(source, sourceKey, password);
      final tampered = Uint8List.fromList(bytes);
      tampered.last ^= 1;
      await expectLater(
        backup.restore(destination, () => destinationKey, password, tampered),
        throwsException,
      );
      await expectLater(
        backup.restore(
          destination,
          () => destinationKey,
          'Wrong password',
          bytes,
        ),
        throwsException,
      );
      expect(
        await destination.select(destination.passwordEntries).get(),
        isEmpty,
      );
      expect(
        (await destination.categoryDao.getAll()).map((row) => row.id),
        destinationDefaultIds,
      );

      await backup.restore(destination, () => destinationKey, password, bytes);

      String decrypt(String value) =>
          encryption.decryptText(value, destinationKey);
      final entry = await destination
          .select(destination.passwordEntries)
          .getSingle();
      expect(entry.categoryId, category.id);
      expect(decrypt(entry.encryptedPassword), 'Site password');
      expect(decrypt(entry.encryptedNotes!), 'Site note');
      expect(decrypt(entry.encryptedTotpSecret!), 'TOTP test secret');
      expect(decrypt(entry.customFields!), 'Custom field');
      final history = await destination
          .select(destination.passwordHistoryEntries)
          .getSingle();
      expect(history.entryId, entry.id);
      expect(decrypt(history.encryptedOldPassword), 'Previous password');
      final seed = await destination
          .select(destination.seedPhrases)
          .getSingle();
      expect(decrypt(seed.encryptedPhrase), 'Synthetic seed words');
      expect(decrypt(seed.encryptedNotes!), 'Seed note');

      await expectLater(
        backup.restore(destination, () => destinationKey, password, bytes),
        throwsA(isA<VaultBackupNeedsEmptyVault>()),
      );
      expect(
        await destination.select(destination.passwordEntries).getSingle(),
        entry,
      );
    },
  );

  test(
    'editing metadata keeps history unchanged and changing password saves the previous value',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final encryption = EncryptionService();
      final key = encryption.generateSecureRandomBytes(AppConstants.keyLength);
      final repository = VaultRepositoryImpl(
        entryDao: db.passwordEntryDao,
        historyDao: db.passwordHistoryDao,
        encryptionService: encryption,
        getEncryptionKey: () => key,
      );
      final category = (await db.categoryDao.getAll()).first;
      final now = DateTime.utc(2025, 1, 1);
      final input = vault.PasswordEntry(
        id: '',
        title: 'Original',
        username: 'test',
        encryptedPassword: 'First password',
        categoryId: category.id,
        createdAt: now,
        updatedAt: now,
      );
      final saved = await repository.createEntry(input);
      final edited = input.copyWith(id: saved.id, title: 'Updated');
      await repository.updateEntry(edited);
      expect(await db.select(db.passwordHistoryEntries).get(), isEmpty);

      await repository.updateEntry(
        edited.copyWith(encryptedPassword: 'Second password'),
      );
      final history = await db.select(db.passwordHistoryEntries).getSingle();
      expect(
        encryption.decryptText(history.encryptedOldPassword, key),
        'First password',
      );
      final entry = await db.select(db.passwordEntries).getSingle();
      expect(
        encryption.decryptText(entry.encryptedPassword, key),
        'Second password',
      );
    },
  );
}
