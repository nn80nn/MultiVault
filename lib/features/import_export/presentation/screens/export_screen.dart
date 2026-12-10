import 'package:multivault/core/theme/shell_controls.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../bootstrap.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../vault/domain/entities/password_entry.dart' show PasswordEntry;
import '../../data/exporters/csv_exporter.dart';
import '../../data/vault_backup.dart';

enum ExportFormat {
  encryptedJson,
  csv,
  json,
}

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  ExportFormat _selectedFormat = ExportFormat.encryptedJson;
  bool get _isBackup => _selectedFormat == ExportFormat.encryptedJson;
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  bool _isExporting = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  @override
  void initState() {
    super.initState();
    _passwordController.addListener(_passwordChanged);
    _confirmPasswordController.addListener(_passwordChanged);
  }

  void _passwordChanged() => setState(() {});


  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Export Passwords'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Warning Card
            Card(
              color: colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Exported files contain sensitive data. Store them securely and delete after use.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Format Selector
            Text(
              'Export Format',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ShellSelector<ExportFormat>(
              segments: const [
                ButtonSegment(
                  value: ExportFormat.encryptedJson,
                  label: Text('Encrypted'),
                  icon: Icon(Icons.lock),
                ),
                ButtonSegment(
                  value: ExportFormat.csv,
                  label: Text('CSV'),
                  icon: Icon(Icons.table_chart),
                ),
                ButtonSegment(
                  value: ExportFormat.json,
                  label: Text('JSON'),
                  icon: Icon(Icons.code),
                ),
              ],
              selected: {_selectedFormat},
              onSelectionChanged: _isExporting ? null : (Set<ExportFormat> newSelection) {
                setState(() {
                  _selectedFormat = newSelection.first;
                });
              },
            ),
            const SizedBox(height: 24),

            if (_isBackup) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Encryption Password',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _passwordController,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(() => _obscurePassword = !_obscurePassword);
                            },
                          ),
                        ),
                        obscureText: _obscurePassword,
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _confirmPasswordController,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirmPassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(
                                () => _obscureConfirmPassword = !_obscureConfirmPassword,
                              );
                            },
                          ),
                        ),
                        obscureText: _obscureConfirmPassword,
                      ),
                      if (_passwordController.text.isNotEmpty &&
                          _confirmPasswordController.text.isNotEmpty &&
                          _passwordController.text != _confirmPasswordController.text)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Passwords do not match',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Export Info
            Card(
              color: colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'About ${_getFormatName(_selectedFormat)} Export',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _getFormatDescription(_selectedFormat),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Export Button
            FilledButton.icon(
              onPressed: _canExport() ? _exportPasswords : null,
              icon: _isExporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_download),
              label: Text(_isExporting ? 'Exporting...' : 'Save Export'),
            ),
          ],
        ),
      ),
    );
  }

  bool _canExport() {
    if (_isExporting) return false;
    if (_isBackup) {
      final password = _passwordController.text;
      return password.isNotEmpty &&
          password.length >= 8 &&
          password == _confirmPasswordController.text;
    }
    return true;
  }

  Future<void> _exportPasswords() async {
    if (!_canExport()) return;
    final format = _selectedFormat;
    final password = _passwordController.text;
    setState(() => _isExporting = true);

    try {
      final encryption = ref.read(encryptionServiceProvider);
      final key = ref.read(encryptionKeyProvider);
      final db = ref.read(appDatabaseProvider);
      if (key == null || db == null) throw StateError('Vault is locked');

      final Uint8List bytes;
      if (format == ExportFormat.encryptedJson) {
        bytes = await VaultBackup(encryption).export(db, key, password);
      } else {
        if (!await _confirmPlaintextExport() || !mounted) return;

        final rows = await ref.read(vaultRepositoryProvider).getAllEntriesForExport();
        final entries = <PasswordEntry>[
          for (final row in rows)
            row.copyWith(
              encryptedPassword: encryption.decryptText(row.encryptedPassword, key),
              encryptedNotes: row.encryptedNotes == null
                  ? null
                  : encryption.decryptText(row.encryptedNotes!, key),
            ),
        ];
        if (entries.isEmpty) {
          if (mounted) context.showSnackBar('No passwords to export');
          return;
        }
        final content = format == ExportFormat.csv
            ? CsvExporter().export(entries)
            : jsonEncode({
                'version': 1,
                'entries': entries.map((entry) => {
                  'title': entry.title,
                  'username': entry.username,
                  'password': entry.encryptedPassword,
                  'url': entry.url,
                  'notes': entry.encryptedNotes,
                  'isFavorite': entry.isFavorite,
                  'createdAt': entry.createdAt.toIso8601String(),
                  'updatedAt': entry.updatedAt.toIso8601String(),
                }).toList(),
              });
        bytes = Uint8List.fromList(utf8.encode(content));
      }

      if (!mounted) return;
      final extension = _getFileExtension(format);
      final writesViaPicker = Platform.isAndroid || Platform.isIOS;
      final path = await runVaultFileDialog(ref, () => FilePicker.platform.saveFile(
        dialogTitle: 'Save TurtleVault export',
        fileName: 'turtlevault.$extension',
        bytes: writesViaPicker ? bytes : null,
      ));
      if (path == null || !mounted) return;
      if (!writesViaPicker) await File(path).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      _passwordController.clear();
      _confirmPasswordController.clear();
      context.showSnackBar('Export saved');
    } catch (_) {
      if (mounted) context.showSnackBar('Export failed.', isError: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<bool> _confirmPlaintextExport() async {
    return await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save an unencrypted file?'),
        content: const Text('Anyone who can open this file can read the exported passwords.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save unencrypted'),
          ),
        ],
      ),
    ) ?? false;
  }

  String _getFormatName(ExportFormat format) {
    switch (format) {
      case ExportFormat.encryptedJson:
        return 'Encrypted Backup';
      case ExportFormat.csv:
        return 'CSV';
      case ExportFormat.json:
        return 'JSON';
    }
  }

  String _getFileExtension(ExportFormat format) {
    switch (format) {
      case ExportFormat.encryptedJson:
        return 'mvbackup';
      case ExportFormat.csv:
        return 'csv';
      case ExportFormat.json:
        return 'json';
    }
  }

  String _getFormatDescription(ExportFormat format) {
    switch (format) {
      case ExportFormat.encryptedJson:
        return 'Includes passwords, history, categories, TOTP and seed phrases. Restore it in an empty TurtleVault vault using the backup password.';
      case ExportFormat.csv:
        return 'Exports passwords as an unencrypted CSV file for other password managers.';
      case ExportFormat.json:
        return 'Exports passwords as an unencrypted JSON file.';
    }
  }
}
