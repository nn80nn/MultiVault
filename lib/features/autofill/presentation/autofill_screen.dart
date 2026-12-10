import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../services/autofill_service.dart';
import '../../password_generator/domain/entities/generator_config.dart';
import '../../password_generator/domain/usecases/generate_password.dart';
import '../../vault/data/database/app_database.dart' as database;
import '../../vault/domain/entities/category.dart';
import '../../vault/domain/entities/password_entry.dart';

class AutofillScreen extends ConsumerStatefulWidget {
  const AutofillScreen({super.key, required this.request});

  final AutofillRequest request;

  @override
  ConsumerState<AutofillScreen> createState() => _AutofillScreenState();
}

class _AutofillScreenState extends ConsumerState<AutofillScreen> {
  final _session = AutofillSessionService();
  late final _username = TextEditingController(text: widget.request.username);
  late final _entries = _matchingEntries();
  bool _includeSymbols = true;
  bool _busy = false;
  bool _passwordSaved = false;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<List<database.PasswordEntry>> _matchingEntries() async {
    final db = ref.read(appDatabaseProvider);
    if (db == null) throw StateError('Vault is locked');
    final entries = await db.passwordEntryDao.getAllActive();
    return entries
        .where((entry) => widget.request.matchesWebsite(entry.url))
        .toList();
  }

  Future<void> _act(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        context.showSnackBar(
          _passwordSaved
              ? 'Password saved. Open TurtleVault if the form could not be filled.'
              : 'TurtleVault could not complete this Autofill request.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fill(database.PasswordEntry entry) async {
    final key = ref.read(encryptionKeyProvider);
    if (key == null || !widget.request.matchesWebsite(entry.url)) {
      throw StateError('Autofill entry unavailable');
    }
    final password = ref
        .read(encryptionServiceProvider)
        .decryptText(entry.encryptedPassword, key);
    await _session.fill(entry.username, password);
  }

  Future<void> _save() async {
    final request = widget.request;
    final db = ref.read(appDatabaseProvider);
    final repository = ref.read(vaultRepositoryProvider);
    final categories = ref.read(categoryRepositoryProvider);
    final encryption = ref.read(encryptionServiceProvider);
    final username = _username.text.trim();
    if (db == null || username.length > 255) {
      throw StateError('Invalid account details');
    }

    final generating = request.mode == AutofillMode.generate;
    final password = generating
        ? GeneratePassword()(
            GeneratorConfig(
              length: request.generatedPasswordLength,
              symbols: _includeSymbols,
            ),
          )
        : await _session.passwordToSave();
    if (!mounted || password == null || password.isEmpty) return;

    await db.transaction(() async {
      final key = ref.read(encryptionKeyProvider);
      if (key == null) throw StateError('Vault is locked');

      if (!generating) {
        final existing = await _matchingEntries();
        for (final entry in existing.where(
          (entry) => entry.username == username,
        )) {
          if (encryption.decryptText(entry.encryptedPassword, key) ==
              password) {
            return;
          }
        }
      }

      final allCategories = await db.categoryDao.getAll();
      final now = DateTime.now().toUtc();
      final String categoryId;
      if (allCategories.isEmpty) {
        final category = await categories.createCategory(
          Category(
            id: '',
            name: 'General',
            iconName: 'folder',
            colorValue: 0xFF6750A4,
            sortOrder: 0,
            createdAt: now,
            updatedAt: now,
          ),
        );
        categoryId = category.id;
      } else {
        categoryId = allCategories
            .firstWhere(
              (category) => category.name == 'General',
              orElse: () => allCategories.first,
            )
            .id;
      }

      if (!mounted) throw StateError('Autofill request ended');
      await repository.createEntry(
        PasswordEntry(
          id: '',
          title: request.label,
          username: username,
          encryptedPassword: password,
          url: request.origin.toString(),
          categoryId: categoryId,
          createdAt: now,
          updatedAt: now,
        ),
      );
    });

    if (!mounted) return;
    setState(() => _passwordSaved = true);
    if (generating) {
      // Preserve a username already entered into the registration form.
      await _session.fill('', password);
    } else {
      await _session.saved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final generating = request.mode == AutofillMode.generate;
    return Scaffold(
      appBar: AppBar(
        title: const Text('TurtleVault Autofill'),
        leading: IconButton(
          tooltip: 'Cancel',
          onPressed: _busy ? null : () => _act(_session.cancel),
          icon: const Icon(Icons.close),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            request.label,
            style: context.textTheme.headlineSmall,
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
          const SizedBox(height: 20),
          if (request.mode == AutofillMode.fill)
            FutureBuilder<List<database.PasswordEntry>>(
              future: _entries,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Could not read the vault.');
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                final entries = snapshot.data!;
                if (entries.isEmpty) {
                  return const Text(
                    'No saved logins match this app or website.',
                  );
                }
                return Column(
                  children: [
                    for (final entry in entries)
                      ListTile(
                        leading: const Icon(Icons.key_outlined),
                        title: Text(entry.title),
                        subtitle: entry.username.isEmpty
                            ? null
                            : Text(entry.username),
                        trailing: const Icon(Icons.chevron_right),
                        enabled: !_busy,
                        onTap: () => _act(() => _fill(entry)),
                      ),
                  ],
                );
              },
            )
          else ...[
            TextField(
              controller: _username,
              enabled: !_busy && !_passwordSaved,
              maxLength: 255,
              decoration: InputDecoration(
                labelText: 'Username (optional)',
                helperText: generating
                    ? 'Saved with the password in TurtleVault'
                    : null,
              ),
            ),
            if (generating)
              SwitchListTile(
                title: const Text('Include symbols'),
                contentPadding: EdgeInsets.zero,
                value: _includeSymbols,
                onChanged: _busy || _passwordSaved
                    ? null
                    : (value) => setState(() => _includeSymbols = value),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _passwordSaved ? null : () => _act(_save),
              child: Text(
                generating ? 'Generate, save and fill' : 'Save login',
              ),
            ),
          ],
          if (_busy) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }
}
