import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/input_validators.dart';
import '../../../password_generator/presentation/screens/generator_screen.dart';
import '../../../totp/domain/usecases/generate_totp.dart';
import '../../domain/entities/password_entry.dart';
import '../../domain/entities/category.dart';

class AddEditEntryScreen extends ConsumerStatefulWidget {
  final String? entryId;

  const AddEditEntryScreen({
    super.key,
    this.entryId,
  });

  @override
  ConsumerState<AddEditEntryScreen> createState() =>
      _AddEditEntryScreenState();
}

class _AddEditEntryScreenState extends ConsumerState<AddEditEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _urlController = TextEditingController();
  final _notesController = TextEditingController();
  final _totpSecretController = TextEditingController();

  bool _isPasswordVisible = false;
  bool _isFavorite = false;
  String? _selectedCategoryId;
  bool _isLoading = false;
  PasswordEntry? _existingEntry;

  @override
  void initState() {
    super.initState();
    _loadEntry();
  }

  Future<void> _loadEntry() async {
    if (widget.entryId != null) {
      setState(() {
        _isLoading = true;
      });

      try {
        final vaultRepository = ref.read(vaultRepositoryProvider);
        final entry = await vaultRepository.getEntryById(widget.entryId!);
        if (!mounted) return;

        if (entry != null) {
          final encryptionService = ref.read(encryptionServiceProvider);
          final key = ref.read(encryptionKeyProvider);

          if (key == null) throw StateError('Vault is locked');
          final decryptedPassword =
              encryptionService.decryptText(entry.encryptedPassword, key);
          final decryptedNotes = entry.encryptedNotes == null
              ? ''
              : encryptionService.decryptText(entry.encryptedNotes!, key);
          final decryptedTotp = entry.encryptedTotpSecret == null
              ? ''
              : encryptionService.decryptText(entry.encryptedTotpSecret!, key);

          setState(() {
            _existingEntry = entry;
            _titleController.text = entry.title;
            _usernameController.text = entry.username;
            _passwordController.text = decryptedPassword;
            _urlController.text = entry.url ?? '';
            _notesController.text = decryptedNotes;
            _totpSecretController.text = decryptedTotp;
            _isFavorite = entry.isFavorite;
            _selectedCategoryId = entry.categoryId;
            _isLoading = false;
          });
        } else {
          setState(() {
            _isLoading = false;
          });
          if (mounted) {
            context.showSnackBar('Entry not found', isError: true);
          }
        }
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
        });
        context.showSnackBar('Could not load this entry', isError: true);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _urlController.dispose();
    _notesController.dispose();
    _totpSecretController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.entryId != null;
    final categoryRepository = ref.watch(categoryRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Entry' : 'Add Entry'),
        actions: [
          if (!_isLoading)
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: isEditing && _existingEntry == null ? null : _saveEntry,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'e.g., Gmail Account',
                        prefixIcon: Icon(Icons.title),
                        border: OutlineInputBorder(),
                      ),
                      validator: InputValidators.validateTitle,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),

                    // Username
                    TextFormField(
                      controller: _usernameController,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        hintText: 'e.g., john.doe@gmail.com',
                        prefixIcon: Icon(Icons.person),
                        border: OutlineInputBorder(),
                      ),
                      validator: InputValidators.validateUsername,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),

                    // Password
                    TextFormField(
                      controller: _passwordController,
                      obscureText: !_isPasswordVisible,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: 'Enter password',
                        prefixIcon: const Icon(Icons.lock),
                        border: const OutlineInputBorder(),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                _isPasswordVisible
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () {
                                setState(() {
                                  _isPasswordVisible = !_isPasswordVisible;
                                });
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.auto_awesome),
                              onPressed: _showPasswordGenerator,
                              tooltip: 'Generate password',
                            ),
                          ],
                        ),
                      ),
                      validator: InputValidators.validatePassword,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),

                    // URL
                    TextFormField(
                      controller: _urlController,
                      decoration: const InputDecoration(
                        labelText: 'URL (optional)',
                        hintText: 'e.g., https://www.gmail.com',
                        prefixIcon: Icon(Icons.link),
                        border: OutlineInputBorder(),
                      ),
                      validator: InputValidators.validateUrl,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.url,
                    ),
                    const SizedBox(height: 16),

                    // TOTP Secret
                    TextFormField(
                      controller: _totpSecretController,
                      decoration: const InputDecoration(
                        labelText: 'TOTP Secret (optional)',
                        hintText: 'Base32 secret or otpauth:// URI',
                        prefixIcon: Icon(Icons.security),
                        border: OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 16),

                    // Notes
                    TextFormField(
                      controller: _notesController,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        hintText: 'Add any additional notes',
                        prefixIcon: Icon(Icons.notes),
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                      maxLines: 4,
                      textInputAction: TextInputAction.done,
                    ),
                    const SizedBox(height: 16),

                    // Category Dropdown
                    StreamBuilder<List<Category>>(
                      stream: categoryRepository.watchAllCategories(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const SizedBox.shrink();
                        }

                        final categories = snapshot.data!;

                        return DropdownButtonFormField<String>(
                          initialValue: _selectedCategoryId,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            prefixIcon: Icon(Icons.category),
                            border: OutlineInputBorder(),
                          ),
                          hint: const Text('Select a category'),
                          validator: (id) => id == null
                              ? 'Choose a category'
                              : null,
                          items: categories.map((category) {
                            return DropdownMenuItem<String>(
                              value: category.id,
                              child: Text(category.name),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedCategoryId = value;
                            });
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Favorite Switch
                    Card(
                      child: SwitchListTile(
                        title: const Text('Favorite'),
                        subtitle: const Text('Mark this entry as favorite'),
                        secondary: Icon(
                          _isFavorite ? Icons.star : Icons.star_border,
                          color: _isFavorite ? context.colorScheme.primary : null,
                        ),
                        value: _isFavorite,
                        onChanged: (value) {
                          setState(() {
                            _isFavorite = value;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: isEditing && _existingEntry == null ? null : _saveEntry,
                        icon: const Icon(Icons.save),
                        label: Text(isEditing ? 'Update Entry' : 'Save Entry'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _showPasswordGenerator() async {
    final generatedPassword = await GeneratorScreen.showAsBottomSheet(context);

    if (mounted && generatedPassword != null && generatedPassword.isNotEmpty) {
      setState(() {
        _passwordController.text = generatedPassword;
      });
    }
  }

  Future<void> _saveEntry() async {
    if (_isLoading || (widget.entryId != null && _existingEntry == null) ||
        !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final vaultRepository = ref.read(vaultRepositoryProvider);

      final categoryId = _selectedCategoryId;
      if (categoryId == null) {
        context.showSnackBar('Choose a category', isError: true);
        setState(() => _isLoading = false);
        return;
      }
      final now = DateTime.now();

      // Parse TOTP secret - support otpauth:// URIs
      String? totpSecret;
      final totpInput = _totpSecretController.text.trim();
      if (totpInput.isNotEmpty) {
        if (totpInput.startsWith('otpauth://')) {
          totpSecret = GenerateTotp.parseOtpauthUri(totpInput);
        } else {
          totpSecret = totpInput;
        }
        if (totpSecret == null || GenerateTotp()(totpSecret) == null) {
          context.showSnackBar('Enter a valid TOTP secret', isError: true);
          setState(() => _isLoading = false);
          return;
        }
      }

      final entry = PasswordEntry(
        id: _existingEntry?.id ?? '',
        title: _titleController.text.trim(),
        username: _usernameController.text.trim(),
        encryptedPassword: _passwordController.text,
        url: _urlController.text.trim().isEmpty ? null : _urlController.text.trim(),
        encryptedNotes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        encryptedTotpSecret: totpSecret,
        categoryId: categoryId,
        customFields: _existingEntry?.customFields,
        faviconUrl: _existingEntry?.faviconUrl,
        isFavorite: _isFavorite,
        createdAt: _existingEntry?.createdAt ?? now,
        updatedAt: now,
      );

      if (widget.entryId != null) {
        await vaultRepository.updateEntry(entry);
      } else {
        await vaultRepository.createEntry(entry);
      }

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.entryId != null
                  ? 'Entry updated successfully'
                  : 'Entry created successfully',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        context.showSnackBar('Could not save this entry', isError: true);
      }
    }
  }
}
