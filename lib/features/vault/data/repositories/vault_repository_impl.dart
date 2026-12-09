import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../services/encryption_service.dart';
import '../../domain/entities/password_entry.dart' as entity;
import '../../domain/repositories/vault_repository.dart';
import '../database/app_database.dart';
import '../database/daos/password_entry_dao.dart';
import '../database/daos/password_history_dao.dart';

class VaultRepositoryImpl implements VaultRepository {
  final PasswordEntryDao _entryDao;
  final PasswordHistoryDao _historyDao;
  final EncryptionService _encryptionService;
  final Uint8List Function() _getEncryptionKey;
  static const _uuid = Uuid();

  VaultRepositoryImpl({
    required PasswordEntryDao entryDao,
    required PasswordHistoryDao historyDao,
    required EncryptionService encryptionService,
    required Uint8List Function() getEncryptionKey,
  })  : _entryDao = entryDao,
        _historyDao = historyDao,
        _encryptionService = encryptionService,
        _getEncryptionKey = getEncryptionKey;

  entity.PasswordEntry _fromDb(PasswordEntry row) {
    // SECURITY FIX: customFields should be encrypted just like password and notes
    // Try to decrypt customFields if present, fallback to null if decryption fails (old data)
    String? decryptedCustomFields;
    if (row.customFields != null && row.customFields!.isNotEmpty) {
      try {
        final key = _getEncryptionKey();
        decryptedCustomFields = _encryptionService.decryptText(row.customFields!, key);
      } catch (e) {
        // Old unencrypted data or corrupted - return null for security
        // Better to lose old custom fields than expose them
        decryptedCustomFields = null;
      }
    }

    return entity.PasswordEntry(
      id: row.id,
      title: row.title,
      username: row.username,
      encryptedPassword: row.encryptedPassword,
      url: row.url,
      encryptedNotes: row.encryptedNotes,
      categoryId: row.categoryId,
      isFavorite: row.isFavorite,
      faviconUrl: row.faviconUrl,
      customFields: decryptedCustomFields,
      encryptedTotpSecret: row.encryptedTotpSecret,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }

  @override
  Stream<List<entity.PasswordEntry>> watchAllEntries() {
    return _entryDao.watchAllActive().map(
          (rows) => rows.map(_fromDb).toList(),
        );
  }

  @override
  Future<entity.PasswordEntry?> getEntryById(String id) async {
    final row = await _entryDao.getById(id);
    return row != null ? _fromDb(row) : null;
  }

  @override
  Future<List<entity.PasswordEntry>> searchEntries(String query) async {
    final rows = await _entryDao.searchEntries(query);
    return rows.map(_fromDb).toList();
  }

  @override
  Future<List<entity.PasswordEntry>> getEntriesByCategory(
      String categoryId) async {
    final rows = await _entryDao.getByCategory(categoryId);
    return rows.map(_fromDb).toList();
  }

  @override
  Future<List<entity.PasswordEntry>> getFavoriteEntries() async {
    final rows = await _entryDao.getFavorites();
    return rows.map(_fromDb).toList();
  }

  @override
  Future<entity.PasswordEntry> createEntry(entity.PasswordEntry entry) async {
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final key = _getEncryptionKey();

    final encryptedPassword =
        _encryptionService.encryptText(entry.encryptedPassword, key);
    final encryptedNotes = entry.encryptedNotes != null
        ? _encryptionService.encryptText(entry.encryptedNotes!, key)
        : null;

    // SECURITY FIX: Encrypt customFields just like password and notes
    final encryptedCustomFields = entry.customFields != null && entry.customFields!.isNotEmpty
        ? _encryptionService.encryptText(entry.customFields!, key)
        : null;

    final encryptedTotp = entry.encryptedTotpSecret != null && entry.encryptedTotpSecret!.isNotEmpty
        ? _encryptionService.encryptText(entry.encryptedTotpSecret!, key)
        : null;

    final companion = PasswordEntriesCompanion.insert(
      id: id,
      title: entry.title,
      username: entry.username,
      encryptedPassword: encryptedPassword,
      url: Value(entry.url),
      encryptedNotes: Value(encryptedNotes),
      categoryId: entry.categoryId,
      isFavorite: Value(entry.isFavorite),
      faviconUrl: Value(entry.faviconUrl),
      customFields: Value(encryptedCustomFields),
      encryptedTotpSecret: Value(encryptedTotp),
      createdAt: now,
      updatedAt: now,
    );

    await _entryDao.insertEntry(companion);

    return entry.copyWith(
      id: id,
      encryptedPassword: encryptedPassword,
      encryptedNotes: encryptedNotes,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<void> updateEntry(entity.PasswordEntry entry) async {
    final now = DateTime.now().toUtc();
    final key = _getEncryptionKey();

    final encryptedPassword =
        _encryptionService.encryptText(entry.encryptedPassword, key);
    final encryptedNotes = entry.encryptedNotes != null
        ? _encryptionService.encryptText(entry.encryptedNotes!, key)
        : null;

    // SECURITY FIX: Encrypt customFields just like password and notes
    final encryptedCustomFields = entry.customFields != null && entry.customFields!.isNotEmpty
        ? _encryptionService.encryptText(entry.customFields!, key)
        : null;

    final encryptedTotp = entry.encryptedTotpSecret != null && entry.encryptedTotpSecret!.isNotEmpty
        ? _encryptionService.encryptText(entry.encryptedTotpSecret!, key)
        : null;

    final companion = PasswordEntriesCompanion(
      id: Value(entry.id),
      title: Value(entry.title),
      username: Value(entry.username),
      encryptedPassword: Value(encryptedPassword),
      url: Value(entry.url),
      encryptedNotes: Value(encryptedNotes),
      categoryId: Value(entry.categoryId),
      isFavorite: Value(entry.isFavorite),
      faviconUrl: Value(entry.faviconUrl),
      customFields: Value(encryptedCustomFields),
      encryptedTotpSecret: Value(encryptedTotp),
      updatedAt: Value(now),
    );

    await _entryDao.db.transaction(() async {
      final existing = await _entryDao.getById(entry.id);
      if (existing == null) throw StateError('Entry not found');
      final currentKey = _getEncryptionKey();
      final previousPassword = _encryptionService.decryptText(
        existing.encryptedPassword,
        currentKey,
      );
      if (previousPassword != entry.encryptedPassword) {
        await _historyDao.insertHistory(
          PasswordHistoryEntriesCompanion.insert(
            id: _uuid.v4(),
            entryId: entry.id,
            encryptedOldPassword: existing.encryptedPassword,
            changedAt: now,
          ),
        );
      }
      await _entryDao.updateEntry(companion);
    });
  }

  @override
  Future<void> softDeleteEntry(String id) async {
    await _entryDao.softDelete(id);
  }

  @override
  Future<void> hardDeleteEntry(String id) async {
    await _entryDao.db.transaction(() async {
      await _historyDao.deleteHistoryForEntry(id);
      await _entryDao.hardDelete(id);
    });
  }

  @override
  Future<int> importEntries(List<entity.PasswordEntry> entries) async {
    final now = DateTime.now().toUtc();
    final categories = await _entryDao.db.categoryDao.getAll();
    final key = _getEncryptionKey();
    if (categories.isEmpty) throw StateError('Create a category before importing');
    final categoryIds = categories.map((category) => category.id).toSet();
    final defaultCategory = categories.firstWhere(
      (category) => category.name == 'General',
      orElse: () => categories.first,
    );
    final companions = entries.map((entry) {
      // SECURITY FIX: Encrypt customFields during import
      final encryptedCustomFields = entry.customFields != null && entry.customFields!.isNotEmpty
          ? _encryptionService.encryptText(entry.customFields!, key)
          : null;

      return PasswordEntriesCompanion.insert(
        id: _uuid.v4(),
        title: entry.title,
        username: entry.username,
        encryptedPassword:
            _encryptionService.encryptText(entry.encryptedPassword, key),
        url: Value(entry.url),
        encryptedNotes: entry.encryptedNotes != null
            ? Value(_encryptionService.encryptText(entry.encryptedNotes!, key))
            : const Value.absent(),
        categoryId: categoryIds.contains(entry.categoryId)
            ? entry.categoryId
            : defaultCategory.id,
        isFavorite: Value(entry.isFavorite),
        customFields: Value(encryptedCustomFields),
        createdAt: now,
        updatedAt: now,
      );
    }).toList();

    await _entryDao.insertBulk(companions);
    return companions.length;
  }

  @override
  Future<List<entity.PasswordEntry>> getAllEntriesForExport({
    bool includeDeleted = false,
  }) async {
    final rows = await _entryDao.getAll(includeDeleted: includeDeleted);
    return rows.map(_fromDb).toList();
  }

  @override
  Future<Map<String, int>> getEntryCounts() {
    return _entryDao.getEntryCounts();
  }
}
