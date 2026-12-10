import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../bootstrap.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../data/parsers/chrome_csv_parser.dart';
import '../../data/parsers/firefox_csv_parser.dart';
import '../../data/parsers/generic_json_parser.dart';
import '../../data/parsers/keepass_xml_parser.dart';
import '../../data/parsers/lastpass_csv_parser.dart';
import '../../data/vault_backup.dart';

enum ImportFormat {
  backup,
  chromeCSV,
  firefoxCSV,
  lastPassCSV,
  keepassXML,
  json,
}

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  ImportFormat _selectedFormat = ImportFormat.backup;
  PlatformFile? _selectedFile;
  bool _isImporting = false;
  bool _isPicking = false;
  final _backupPassword = TextEditingController();

  @override
  void dispose() {
    _backupPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import or Restore'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Info Card
            Card(
              color: colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Restore a TurtleVault backup or import passwords from another app',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onPrimaryContainer,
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
              'Select Format',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ImportFormat>(
              initialValue: _selectedFormat,
              items: [
                for (final format in ImportFormat.values)
                  DropdownMenuItem(
                    value: format,
                    child: Text(_getFormatName(format)),
                  ),
              ],
              onChanged: _isImporting || _isPicking ? null : (format) {
                if (format == null) return;
                _backupPassword.clear();
                setState(() {
                  _selectedFormat = format;
                  _selectedFile = null;
                });
              },
            ),
            const SizedBox(height: 24),

            // File Selector
            Text(
              'Select File',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Card(
              child: _selectedFile == null
                  ? InkWell(
                      onTap: _pickFile,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(
                              Icons.upload_file,
                              size: 64,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Select File',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap to browse files',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.description,
                                size: 48,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _selectedFile!.name,
                                      style: theme.textTheme.titleMedium,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatFileSize(_selectedFile!.size),
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: _isImporting || _isPicking ? null : () {
                                  setState(() => _selectedFile = null);
                                },
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          FilledButton.tonalIcon(
                            onPressed: _isImporting || _isPicking ? null : _pickFile,
                            icon: const Icon(Icons.upload_file),
                            label: const Text('Change File'),
                          ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 24),

            // Import Instructions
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
                          Icons.help_outline,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'How to export from ${_getFormatName(_selectedFormat)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _getInstructions(_selectedFormat),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            if (_selectedFormat == ImportFormat.backup) ...[
              TextField(
                controller: _backupPassword,
                obscureText: true,
                enabled: !_isImporting,
                decoration: const InputDecoration(labelText: 'Backup password'),
              ),
              const SizedBox(height: 16),
            ],

            // Import Button
            FilledButton.icon(
              onPressed: _selectedFile == null || _isImporting || _isPicking ? null : _importFile,
              icon: _isImporting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_download),
              label: Text(_isImporting ? 'Importing...' : 'Import or Restore'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFile() async {
    setState(() => _isPicking = true);
    try {
      // Android's MIME map does not recognize TurtleVault's custom extension.
      final useAnyFile = Platform.isAndroid && _selectedFormat == ImportFormat.backup;
      final result = await runVaultFileDialog(ref, () => FilePicker.platform.pickFiles(
        type: useAnyFile ? FileType.any : FileType.custom,
        allowedExtensions: useAnyFile ? null : _getAllowedExtensions(_selectedFormat),
      ));
      if (mounted && result != null) {
        setState(() => _selectedFile = result.files.single);
      }
    } catch (_) {
      if (mounted) context.showSnackBar('Could not open the file picker.', isError: true);
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _importFile() async {
    final selectedFile = _selectedFile;
    final format = _selectedFormat;
    final password = _backupPassword.text;
    if (selectedFile == null || _isImporting || _isPicking) return;
    if (format == ImportFormat.backup && password.isEmpty) {
      context.showSnackBar('Enter the backup password.', isError: true);
      return;
    }

    setState(() => _isImporting = true);

    try {
      // Validate file size (max 50 MB)
      final filePath = selectedFile.path;
      if (filePath == null) throw const FormatException('File path is unavailable');
      final file = File(filePath);
      if (await file.length() > VaultBackup.maxBytes) {
        if (mounted) {
          context.showSnackBar(
            'File too large. Maximum size is 50 MB',
            isError: true,
          );
        }
        return;
      }

      // Validate file extension
      final extension = selectedFile.name.split('.').last.toLowerCase();
      final allowedExtensions = _getAllowedExtensions(format);
      if (!allowedExtensions.contains(extension)) {
        if (mounted) {
          context.showSnackBar(
            'Invalid file extension. Expected: ${allowedExtensions.join(", ")}',
            isError: true,
          );
        }
        return;
      }

      if (!mounted) return;
      if (format == ImportFormat.backup) {
        final db = ref.read(appDatabaseProvider);
        if (db == null) throw StateError('Vault is locked');
        final backup = VaultBackup(ref.read(encryptionServiceProvider));
        final bytes = await file.readAsBytes();
        if (extension != 'mvbackup') {
          final entries = await backup.readLegacyPasswords(password, bytes);
          if (!mounted) return;
          final imported = await ref.read(vaultRepositoryProvider).importEntries(entries);
          if (!mounted) return;
          _backupPassword.clear();
          context.showSnackBar('Imported $imported passwords from the legacy export');
          Navigator.of(context).pop();
          return;
        }
        await backup.restore(db, () {
          final key = mounted ? ref.read(encryptionKeyProvider) : null;
          if (key == null) throw StateError('Vault is locked');
          return key;
        }, password, bytes);
        if (mounted) {
          _backupPassword.clear();
          context.showSnackBar('Vault restored');
          Navigator.of(context).pop();
        }
        return;
      }

      final content = await file.readAsString();
      if (!mounted) return;

      // Parse based on selected format
      final entries = switch (format) {
        ImportFormat.backup => throw StateError('Backup already handled'),
        ImportFormat.chromeCSV => ChromeCsvParser().parse(content),
        ImportFormat.firefoxCSV => FirefoxCsvParser().parse(content),
        ImportFormat.lastPassCSV => LastpassCsvParser().parse(content),
        ImportFormat.keepassXML => KeepassXmlParser().parse(content),
        ImportFormat.json => GenericJsonParser().parse(content),
      };

      if (entries.isEmpty) {
        if (mounted) {
          context.showSnackBar(
            'No passwords found in file',
            isError: true,
          );
        }
        return;
      }

      // Import entries into vault
      final vaultRepository = ref.read(vaultRepositoryProvider);
      final imported = await vaultRepository.importEntries(entries);

      if (mounted) {
        await showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(Icons.check_circle, size: 64, color: Colors.green),
            title: const Text('Import Successful'),
            content: Text(
              'Imported $imported passwords',
              textAlign: TextAlign.center,
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pop();
                },
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } on VaultBackupNeedsEmptyVault {
      if (mounted) {
        context.showSnackBar('Restore requires an empty vault.', isError: true);
      }
    } catch (_) {
      // Avoid exposing sensitive error details
      if (mounted) {
        context.showSnackBar(
          format == ImportFormat.backup
              ? 'Restore failed. Check the backup file and password.'
              : 'Import failed. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  List<String> _getAllowedExtensions(ImportFormat format) {
    switch (format) {
      case ImportFormat.backup:
        return ['mvbackup', 'enc', 'json'];
      case ImportFormat.chromeCSV:
      case ImportFormat.firefoxCSV:
      case ImportFormat.lastPassCSV:
        return ['csv'];
      case ImportFormat.keepassXML:
        return ['xml'];
      case ImportFormat.json:
        return ['json'];
    }
  }

  String _getFormatName(ImportFormat format) {
    switch (format) {
      case ImportFormat.backup:
        return 'TurtleVault Backup';
      case ImportFormat.chromeCSV:
        return 'Chrome';
      case ImportFormat.firefoxCSV:
        return 'Firefox';
      case ImportFormat.lastPassCSV:
        return 'LastPass';
      case ImportFormat.keepassXML:
        return 'KeePass';
      case ImportFormat.json:
        return 'JSON';
    }
  }

  String _getInstructions(ImportFormat format) {
    switch (format) {
      case ImportFormat.backup:
        return 'A .mvbackup file restores all vault records into an empty vault. Older encrypted .enc and .json exports import password records only.';
      case ImportFormat.chromeCSV:
        return '1. Open Chrome and go to chrome://password-manager/settings\n'
            '2. Click "Export passwords"\n'
            '3. Save the CSV file and import it here';
      case ImportFormat.firefoxCSV:
        return '1. Open Firefox and go to about:logins\n'
            '2. Click the three dots menu and select "Export Logins"\n'
            '3. Save the CSV file and import it here';
      case ImportFormat.lastPassCSV:
        return '1. Log in to LastPass\n'
            '2. Go to Account Options > Advanced > Export\n'
            '3. Save the CSV file and import it here';
      case ImportFormat.keepassXML:
        return '1. Open your KeePass database\n'
            '2. Go to File > Export\n'
            '3. Choose XML format and save';
      case ImportFormat.json:
        return 'Import passwords from a JSON file exported from TurtleVault';
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
