import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:multivault/core/constants/app_constants.dart';
import 'package:multivault/features/auth/data/datasources/secure_storage_datasource.dart';
import 'package:multivault/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:multivault/features/auth/domain/repositories/auth_repository.dart';
import 'package:multivault/services/encryption_service.dart';

class _MockStorage extends Mock implements SecureStorageDatasource {}

void main() {
  const originalPassword = 'Original-password!1';
  const newPassword = 'Replacement-password!2';

  late _MockStorage storage;
  late EncryptionService encryption;
  late AuthRepositoryImpl auth;
  late String? persistedRecord;

  setUp(() {
    storage = _MockStorage();
    encryption = EncryptionService();
    auth = AuthRepositoryImpl(
      secureStorage: storage,
      encryptionService: encryption,
    );
    persistedRecord = null;
    when(storage.getVaultCredentials).thenAnswer((_) async => persistedRecord);
    when(storage.getMasterConfigured).thenAnswer((_) async => null);
    when(() => storage.setVaultCredentials(any())).thenAnswer((
      invocation,
    ) async {
      persistedRecord = invocation.positionalArguments.single as String;
    });
    when(storage.deleteLegacyCredentials).thenAnswer((_) async {});
  });

  test(
    'password change preserves the random vault key across repository restart',
    () async {
      await auth.setupMasterPassword(originalPassword);
      final originalKey = (await auth.verifyMasterPassword(originalPassword))!;

      await auth.changeMasterPassword(originalPassword, newPassword);

      final restarted = AuthRepositoryImpl(
        secureStorage: storage,
        encryptionService: encryption,
      );
      expect(await restarted.isMasterPasswordConfigured(), isTrue);
      expect(await restarted.verifyMasterPassword(originalPassword), isNull);
      expect(await restarted.verifyMasterPassword(newPassword), originalKey);
      await expectLater(
        restarted.setupMasterPassword(originalPassword),
        throwsStateError,
      );
    },
  );

  test(
    'a legacy vault keeps its database key if writing credentials fails',
    () async {
      final salt = encryption.generateSecureRandomBytes(
        AppConstants.saltLength,
      );
      final oldKey = await encryption.deriveKey(originalPassword, salt);
      when(storage.getMasterConfigured).thenAnswer((_) async => 'true');
      when(storage.getSalt).thenAnswer((_) async => base64Encode(salt));
      when(storage.getIterations).thenAnswer((_) async => '100000');
      when(
        storage.getVerifyHash,
      ).thenAnswer((_) async => encryption.getVerificationHash(oldKey));
      when(
        () => storage.setVaultCredentials(any()),
      ).thenThrow(StateError('Storage write failed'));

      await expectLater(
        auth.changeMasterPassword(originalPassword, newPassword),
        throwsStateError,
      );
      expect(await auth.verifyMasterPassword(originalPassword), oldKey);
      verifyNever(storage.deleteLegacyCredentials);

      when(() => storage.setVaultCredentials(any())).thenAnswer((
        invocation,
      ) async {
        persistedRecord = invocation.positionalArguments.single as String;
      });
      await auth.changeMasterPassword(originalPassword, newPassword);
      expect(await auth.verifyMasterPassword(newPassword), oldKey);
      expect(await auth.verifyMasterPassword(originalPassword), isNull);
      await expectLater(
        auth.changeMasterPassword(originalPassword, 'Another-password!3'),
        throwsA(isA<IncorrectMasterPassword>()),
      );
    },
  );
}
