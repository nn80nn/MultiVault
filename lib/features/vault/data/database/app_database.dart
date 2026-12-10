import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' as raw_sqlite3;
import 'package:uuid/uuid.dart';

import '../../../../core/constants/db_constants.dart';
import 'daos/category_dao.dart';
import 'daos/password_entry_dao.dart';
import 'daos/password_history_dao.dart';
import 'daos/seed_phrase_dao.dart';
import 'tables/categories_table.dart';
import 'tables/password_entries_table.dart';
import 'tables/password_history_table.dart';
import 'tables/seed_phrases_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [PasswordEntries, Categories, PasswordHistoryEntries, SeedPhrases],
  daos: [PasswordEntryDao, CategoryDao, PasswordHistoryDao, SeedPhraseDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _seedDefaultCategories();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.createTable(seedPhrases);
          }
          if (from < 3) {
            await m.addColumn(
                passwordEntries, passwordEntries.encryptedTotpSecret);
          }
        },
      );

  Future<void> _seedDefaultCategories() async {
    const uuid = Uuid();
    final now = DateTime.now().toUtc();
    final defaults = [
      ('General', 'folder', 0xFF6750A4, 0),
      ('Social', 'people', 0xFF2196F3, 1),
      ('Banking', 'account_balance', 0xFF4CAF50, 2),
      ('Email', 'email', 0xFFFF9800, 3),
      ('Shopping', 'shopping_cart', 0xFFE91E63, 4),
      ('Work', 'work', 0xFF607D8B, 5),
      ('Entertainment', 'movie', 0xFF9C27B0, 6),
    ];

    for (final (name, icon, color, order) in defaults) {
      await into(categories).insert(CategoriesCompanion.insert(
        id: uuid.v4(),
        name: name,
        iconName: Value(icon),
        colorValue: color,
        sortOrder: Value(order),
        createdAt: now,
        updatedAt: now,
      ));
    }
  }

  static Future<AppDatabase> openEncrypted(String encryptionKey) async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, DbConstants.dbFileName));

    final database = AppDatabase(
      NativeDatabase.createInBackground(
        file,
        isolateSetup: () async {
          open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
        },
        setup: (db) {
          if (Platform.isAndroid && db.select('PRAGMA cipher_version').isEmpty) {
            throw StateError('SQLCipher is unavailable');
          }
          db.execute("PRAGMA key = '$encryptionKey'");
          db.execute('PRAGMA journal_mode = WAL');
          db.execute('PRAGMA foreign_keys = ON');
        },
      ),
    );
    try {
      // Drift opens lazily. Read the schema before reporting a successful unlock.
      await database.customSelect('SELECT count(*) FROM sqlite_master').getSingle();
      return database;
    } catch (_) {
      await database.close();
      rethrow;
    }
  }

  /// Validates whether [encryptionKey] can decrypt the existing database file.
  /// Returns true if the key is correct or if no database exists yet.
  /// Must be called BEFORE [openEncrypted] to avoid a native crash on HMAC failure.
  static Future<bool> validateKey(String encryptionKey) async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, DbConstants.dbFileName));

    if (!file.existsSync()) return true; // No DB yet — key will work on creation

    // Load SQLCipher in this isolate for the test connection
    if (Platform.isAndroid) {
      open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
    }

    final db = raw_sqlite3.sqlite3.open(file.path);
    // Without SQLCipher every key looks wrong. Throw instead of returning
    // false, so the caller never offers to wipe a vault that is fine.
    if (Platform.isAndroid && db.select('PRAGMA cipher_version').isEmpty) {
      db.dispose();
      throw StateError('SQLCipher is unavailable');
    }
    try {
      db.execute("PRAGMA key = '$encryptionKey'");
      // Reading sqlite_master forces page 1 decryption — fails instantly if key is wrong
      db.select('SELECT count(*) FROM sqlite_master');
      return true;
    } catch (_) {
      return false;
    } finally {
      db.dispose();
    }
  }

  /// Deletes the database file and its WAL/SHM companions.
  static Future<void> deleteFiles() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final base = p.join(dbFolder.path, DbConstants.dbFileName);
    for (final path in [base, '$base-wal', '$base-shm']) {
      final f = File(path);
      if (f.existsSync()) await f.delete();
    }
  }
}
