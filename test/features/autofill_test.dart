import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multivault/core/di/providers.dart';
import 'package:multivault/features/autofill/presentation/autofill_screen.dart';
import 'package:multivault/features/vault/data/database/app_database.dart';
import 'package:multivault/services/autofill_service.dart';
import 'package:multivault/services/encryption_service.dart';

void main() {
  test('matches only the exact HTTPS host or signed Android app', () {
    AutofillRequest request(String origin) => AutofillRequest(
      mode: AutofillMode.fill,
      origin: Uri.parse(origin),
      label: 'Test',
      username: '',
      maxPasswordLength: 0,
    );

    final web = request('https://accounts.example.test');
    expect(web.matchesWebsite('accounts.example.test/login'), isTrue);
    expect(
      web.matchesWebsite('https://ACCOUNTS.example.test:443/login'),
      isTrue,
    );
    expect(web.matchesWebsite('https://example.test'), isFalse);
    expect(
      web.matchesWebsite('https://accounts.example.test.evil.test'),
      isFalse,
    );
    expect(
      web.matchesWebsite('https://evil.test@accounts.example.test'),
      isFalse,
    );
    expect(web.matchesWebsite('https://accounts.example.test:8443'), isFalse);
    expect(web.matchesWebsite('http://accounts.example.test'), isFalse);

    final app = request('androidapp://com.example.app/original-signer');
    expect(
      app.matchesWebsite('androidapp://com.example.app/original-signer'),
      isTrue,
    );
    expect(
      app.matchesWebsite('androidapp://com.example.app/other-signer'),
      isFalse,
    );
    expect(app.matchesWebsite('https://com.example.app'), isFalse);
  });

  testWidgets(
    'generates and saves the password before returning it to Android',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await tester.runAsync(db.categoryDao.getAll);
      final encryption = EncryptionService();
      final key = encryption.generateSecureRandomBytes(32);
      final request = AutofillRequest(
        mode: AutofillMode.generate,
        origin: Uri.parse('https://accounts.example.test'),
        label: 'accounts.example.test',
        username: 'test-account',
        maxPasswordLength: 16,
      );

      const channel = MethodChannel('com.multivault/autofill_session');
      final messenger = tester.binding.defaultBinaryMessenger;
      String? returnedPassword;
      String? returnedUsername;
      PasswordEntry? savedAtFill;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'fill') return null;
        final arguments = (call.arguments as Map).cast<String, Object?>();
        returnedPassword = arguments['password'] as String?;
        returnedUsername = arguments['username'] as String?;
        savedAtFill = (await db.passwordEntryDao.getAllActive()).single;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) => db),
            encryptionKeyProvider.overrideWith((ref) => key),
          ],
          child: MaterialApp(home: AutofillScreen(request: request)),
        ),
      );
      await tester.tap(find.text('Generate, save and fill'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(returnedUsername, '');
      expect(returnedPassword, hasLength(16));
      expect(savedAtFill?.url, request.origin.toString());
      expect(savedAtFill?.username, 'test-account');
      expect(savedAtFill?.encryptedPassword, isNot(returnedPassword));
      expect(
        encryption.decryptText(savedAtFill!.encryptedPassword, key),
        returnedPassword,
      );
    },
  );
}
