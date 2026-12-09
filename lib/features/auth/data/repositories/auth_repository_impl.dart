import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/constants/app_constants.dart';
import '../../../../services/encryption_service.dart';
import '../../domain/entities/master_password_config.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/secure_storage_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  final SecureStorageDatasource _secureStorage;
  final EncryptionService _encryptionService;

  AuthRepositoryImpl({
    required SecureStorageDatasource secureStorage,
    required EncryptionService encryptionService,
  })  : _secureStorage = secureStorage,
        _encryptionService = encryptionService;

  static const _legacyIterations = 100000;

  bool _updatingCredentials = false;

  @override
  Future<bool> isMasterPasswordConfigured() async {
    return await _secureStorage.getVaultCredentials() != null ||
        await _secureStorage.getMasterConfigured() == 'true';
  }

  @override
  Future<void> setupMasterPassword(String masterPassword) async {
    if (_updatingCredentials) throw StateError('Credentials are being updated');
    _updatingCredentials = true;
    Uint8List? vaultKey;
    try {
      if (await isMasterPasswordConfigured()) {
        throw StateError('Vault is already configured');
      }
      vaultKey = _encryptionService.generateSecureRandomBytes(AppConstants.keyLength);
      await _saveCredentials(masterPassword, vaultKey);
    } finally {
      if (vaultKey != null) _encryptionService.zeroMemory(vaultKey);
      _updatingCredentials = false;
    }
  }

  @override
  Future<Uint8List?> verifyMasterPassword(String masterPassword) async {
    final credentials = await _readCredentials();
    if (credentials == null) return null;

    final salt = base64Decode(credentials.salt);
    final passwordKey = await _encryptionService.deriveKey(
      masterPassword,
      salt,
      iterations: credentials.iterations,
    );
    try {
      if (_encryptionService.getVerificationHash(passwordKey) !=
          credentials.verificationHash) {
        return null;
      }

      final wrappedKey = credentials.wrappedKey;
      if (wrappedKey == null) {
        // Legacy vaults used the password-derived key for the database and fields.
        return Uint8List.fromList(passwordKey);
      }
      final vaultKey = base64Decode(
        _encryptionService.decryptText(wrappedKey, passwordKey),
      );
      if (vaultKey.length != AppConstants.keyLength) {
        _encryptionService.zeroMemory(vaultKey);
        throw const FormatException('Invalid vault key');
      }
      return vaultKey;
    } finally {
      _encryptionService.zeroMemory(salt);
      _encryptionService.zeroMemory(passwordKey);
    }
  }

  @override
  Future<void> changeMasterPassword(
    String currentPassword,
    String newPassword,
  ) async {
    if (_updatingCredentials) throw StateError('Credentials are being updated');
    _updatingCredentials = true;
    Uint8List? vaultKey;
    try {
      vaultKey = await verifyMasterPassword(currentPassword);
      if (vaultKey == null) throw const IncorrectMasterPassword();

      // The vault key stays the same. A single credential write commits the
      // change without rewriting SQLCipher, individual secrets, or biometric state.
      await _saveCredentials(newPassword, vaultKey);
      try {
        await _secureStorage.deleteLegacyCredentials();
      } catch (_) {
        // The committed record takes precedence even if legacy cleanup fails.
      }
    } finally {
      if (vaultKey != null) _encryptionService.zeroMemory(vaultKey);
      _updatingCredentials = false;
    }
  }

  Future<void> _saveCredentials(String password, Uint8List vaultKey) async {
    final salt = _encryptionService.generateSecureRandomBytes(
      AppConstants.saltLength,
    );
    Uint8List? passwordKey;
    try {
      passwordKey = await _encryptionService.deriveKey(password, salt);
      await _secureStorage.setVaultCredentials(jsonEncode({
        'version': 1,
        'salt': base64Encode(salt),
        'iterations': AppConstants.pbkdf2Iterations,
        'verificationHash': _encryptionService.getVerificationHash(passwordKey),
        'wrappedKey': _encryptionService.encryptText(
          base64Encode(vaultKey), passwordKey,
        ),
      }));
    } finally {
      _encryptionService.zeroMemory(salt);
      if (passwordKey != null) _encryptionService.zeroMemory(passwordKey);
    }
  }

  Future<({String salt, String verificationHash, String? wrappedKey, int iterations})?>
      _readCredentials() async {
    final stored = await _secureStorage.getVaultCredentials();
    if (stored != null) {
      final record = jsonDecode(stored);
      if (record is! Map<String, dynamic> || record['version'] != 1) {
        throw const FormatException('Unsupported vault credentials');
      }
      final iterations = record['iterations'];
      if (iterations is! int || iterations < 1 || iterations > 2000000) {
        throw const FormatException('Invalid vault credentials');
      }
      return (
        iterations: iterations,
        salt: record['salt'] as String,
        verificationHash: record['verificationHash'] as String,
        wrappedKey: record['wrappedKey'] as String,
      );
    }

    final salt = await _secureStorage.getSalt();
    final verificationHash = await _secureStorage.getVerifyHash();
    if (salt == null || verificationHash == null) return null;
    final storedIterations = await _secureStorage.getIterations();
    return (
      salt: salt,
      verificationHash: verificationHash,
      wrappedKey: null,
      iterations: int.tryParse(storedIterations ?? '') ?? _legacyIterations,
    );
  }

  /// SECURITY FIX: Store encryption key with mandatory biometric authentication
  ///
  /// CRITICAL: Caller MUST authenticate biometric BEFORE calling this method!
  /// This method does NOT verify authentication - it assumes caller already did.
  ///
  /// The key is stored in secure storage but without hardware-backed biometric
  /// protection due to flutter_secure_storage limitations. Application-level
  /// biometric verification is REQUIRED before this call.
  @override
  Future<void> enableBiometricKey(Uint8List encryptionKey) async {
    // SECURITY: Key is stored Base64-encoded in secure storage
    // iOS: Keychain with 'passcode' accessibility
    // Android: EncryptedSharedPreferences
    //
    // WARNING: This is NOT hardware-backed biometric protection!
    // Caller must verify biometric authentication before calling this method.
    await _secureStorage.setBioKey(base64Encode(encryptionKey));
  }

  @override
  Future<void> disableBiometricKey() async {
    await _secureStorage.deleteBioKey();
  }

  /// SECURITY FIX: Retrieve biometric-protected encryption key
  ///
  /// CRITICAL: Caller MUST authenticate biometric BEFORE calling this method!
  /// This method does NOT verify authentication - it assumes caller already did.
  ///
  /// LIMITATION: Due to flutter_secure_storage API constraints, the key is stored
  /// encrypted but NOT protected by hardware biometric validation. An attacker with
  /// device access could potentially extract the key without biometric auth.
  ///
  /// For true hardware-backed biometric security, platform channels with
  /// iOS kSecAccessControlBiometryCurrentSet or Android BiometricPrompt.CryptoObject
  /// would be required.
  @override
  Future<Uint8List?> getBiometricKey() async {
    // SECURITY: This method assumes caller already authenticated biometric!
    // Do NOT call this without BiometricService.authenticate() first.
    final keyBase64 = await _secureStorage.getBioKey();
    if (keyBase64 == null) return null;
    return base64Decode(keyBase64);
  }

  @override
  Future<MasterPasswordConfig?> getMasterPasswordConfig() async {
    final configured = await isMasterPasswordConfigured();
    if (!configured) return null;

    final credentials = await _readCredentials();
    if (credentials == null) return null;
    return MasterPasswordConfig(
      passwordHash: credentials.verificationHash,
      salt: credentials.salt,
      iterations: credentials.iterations,
      keyLength: AppConstants.keyLength,
      createdAt: DateTime.now().toUtc(),
    );
  }
}
