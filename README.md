# TurtleVault

<p align="center"><img src="screenshots/overview.png" alt="TurtleVault screenshots: unlock, vault list, entry with 2FA code, password generator" width="900"></p>

A secure, privacy-focused password manager built with Flutter. TurtleVault implements production-grade cryptography and security best practices to protect your sensitive data.

## Features

### Core Functionality
- Secure password storage with AES-256-GCM encryption
- Organize passwords with custom categories
- Search and filter passwords by category or keywords
- Favorite passwords for quick access
- Secure notes field for additional information
- Import/Export functionality (JSON, CSV, encrypted formats)

### Security Features
- **Master Password Protection**. The master password protects the vault key
- **AES-256-GCM Encryption**: Authenticated encryption with associated data (AEAD) for both confidentiality and integrity
  - Password fields encrypted
  - Notes encrypted
  - Custom fields encrypted
  - Password history encrypted
- **PBKDF2-HMAC-SHA256**: 100,000 iterations for key derivation, optimized with native cryptography
- **SQLCipher Database**: Encrypted SQLite database for secure local storage
- **Biometric Authentication**: Optional fingerprint/face unlock (Android & iOS)
  - iOS: Keychain with passcode accessibility protection
  - Android: EncryptedSharedPreferences
  - **LIMITATION**: Not hardware-backed biometric protection (see Known Limitations below)
- **Screenshot Protection**: FLAG_SECURE throughout the Android activity prevents screenshots and Recent Apps preview (Android)
- **No Cloud Backups**: android:allowBackup disabled to prevent cloud data leakage
- **Memory Security**: Sensitive data is actively zeroed from memory after use
- **Code Obfuscation**: R8/ProGuard shrinking and obfuscation in production builds
- **Secure Clipboard**: Auto-clear clipboard after 30 seconds (configurable)

### Privacy

TurtleVault stores vault data locally and works without an account. Website
icons and font downloads can make network requests. Covered data and
destinations are described under Network Transparency.

## Join the beta on Google Play

TurtleVault is in closed testing on Google Play, and every tester helps it
reach a public release. Joining takes two minutes:

1. Join the testers group with your Google account:
   **<https://groups.google.com/g/turtlevault-testers>**
2. Open the opt-in page with the **same** account and tap *Become a tester*:
   **<https://play.google.com/apps/testing/dev.nn80nn.turtlevault>**
3. Install TurtleVault from Google Play:
   <https://play.google.com/store/apps/details?id=dev.nn80nn.turtlevault>

Please keep the app installed for at least 14 days: Google Play requires a
continuous test period before the public release. Bugs and ideas go to
[GitHub Issues](https://github.com/nn80nn/MultiVault/issues).

<details>
<summary>По-русски</summary>

TurtleVault проходит закрытое тестирование в Google Play. Чтобы присоединиться:
вступите в [группу тестировщиков](https://groups.google.com/g/turtlevault-testers),
затем под тем же Google-аккаунтом откройте
[страницу тестирования](https://play.google.com/apps/testing/dev.nn80nn.turtlevault),
нажмите «Стать тестировщиком» и установите приложение из Google Play.
Пожалуйста, не удаляйте его хотя бы 14 дней. Ошибки и идеи —
в [Issues](https://github.com/nn80nn/MultiVault/issues).
</details>

## Download

- **Google Play:** closed beta, see above
- **APK:** [GitHub Releases](https://github.com/nn80nn/MultiVault/releases/latest), with a SHA-256 checksum next to each file
- **Privacy policy:** <https://nn80nn.github.io/MultiVault/privacy-policy.html>

The Google Play build and the GitHub APK are signed with different keys
(Google re-signs Play builds with its app signing key), so one cannot be
installed over the other. Pick one source and stay with it.

| Unlock | Vault | Entry with 2FA | Generator | Health | Seed phrases |
|---|---|---|---|---|---|
| ![](screenshots/1-unlock.png) | ![](screenshots/2-vault.png) | ![](screenshots/3-entry-2fa.png) | ![](screenshots/4-generator.png) | ![](screenshots/5-health.png) | ![](screenshots/6-seed-phrases.png) |

## Installation

### Prerequisites
- Flutter SDK 3.5.0 or higher
- Android Studio / Xcode for platform-specific builds
- Android device running API 24+ or iOS device running iOS 12+

### Setup

1. Clone the repository:
```bash
git clone https://github.com/nn80nn/MultiVault.git
cd MultiVault
```

2. Install dependencies:
```bash
flutter pub get
```

3. Run the app:
```bash
# For debug mode
flutter run

# For release mode (Android)
flutter run --release

# For release mode (iOS)
flutter run --release --flavor production
```

## Usage

### First Time Setup

1. Launch the app
2. Create a strong master password (minimum 8 characters recommended)
3. Confirm your master password
4. Your encrypted vault is now created

**Important**: Your master password cannot be recovered. If you forget it, your vault data will be permanently inaccessible.

### Adding Passwords

1. Tap the '+' button on the vault screen
2. Fill in the password details:
   - Title (required)
   - Username (required)
   - Password (required)
   - URL (optional)
   - Notes (optional, encrypted)
   - Custom Fields (optional, encrypted) - Add key-value pairs for additional data
   - Category (optional)
3. Tap 'Save'

All sensitive fields (password, notes, custom fields) are encrypted with AES-256-GCM before storage.

### Android Autofill

Choose TurtleVault in **Settings → Android Autofill**. In an eligible sign-in
form, tap **Fill with TurtleVault**, unlock the vault and select a matching
login. Supported keyboards can show the same suggestion inline on Android 11
or later.

For a new-password field, choose **Generate password · TurtleVault** and then
**Generate, save and fill**. The password is saved first, with the username
shown in TurtleVault. The form's new-password and recognized confirmation
fields are filled automatically.

Native apps are matched by package and signing certificate. To add the first
login for a native app, use Android's save prompt after signing in on Android
9 or later, then confirm **Save login** in TurtleVault. Website matching uses
the exact HTTPS hostname supplied by a supported release-signed browser
(Chrome, Firefox, Edge, Brave or Samsung Internet). The browser must use
Android Autofill and provide the form's origin. Web matching requires
Android 9 or later.

### Import and export

Use **Settings → Export / Backup** to save an encrypted `.mvbackup` file.
It contains passwords, password history, categories, TOTP secrets and seed phrases.
Keep the backup password available for recovery.

To restore the backup on another device, create an empty TurtleVault vault,
then select **Settings → Import or Restore → TurtleVault Backup**. Choose the file
and enter its backup password. Restoration replaces the default categories. Older encrypted exports with the `.enc` or `.json`
extension can be imported as password records.

CSV and JSON exports contain readable passwords. TurtleVault asks for confirmation
before saving either format. Browser CSV and KeePass XML files can be imported
through **Import or Restore**.

## Architecture

### Project Structure

```
lib/
├── core/
│   ├── constants/          # App-wide constants
│   ├── di/                 # Dependency injection providers
│   ├── extensions/         # Dart extensions
│   ├── navigation/         # Router configuration
│   └── theme/              # Material Design theme
├── features/
│   ├── auth/               # Authentication & master password
│   ├── import_export/      # Import/export functionality
│   ├── settings/           # Settings & preferences
│   └── vault/              # Password vault (core feature)
│       ├── data/
│       │   ├── database/   # Drift database models
│       │   └── repositories/
│       ├── domain/
│       │   ├── entities/
│       │   └── repositories/
│       └── presentation/
│           ├── screens/
│           └── widgets/
└── services/               # Cross-cutting services
    ├── biometric_service.dart
    ├── clipboard_service.dart
    ├── encryption_service.dart
```

### Security Architecture

#### Master password and vault key

PBKDF2-HMAC-SHA256 derives a password key with a random salt. AES-256-GCM
encrypts the vault key with that password key. The vault key opens SQLCipher
on Android and encrypts sensitive fields.

Changing the master password writes a single new credential record. It
keeps the vault key and existing encrypted records usable. Existing vaults
created before this format can still unlock. Their current key is wrapped
when the master password is changed.

#### Encryption Flow

```
Plaintext Password
    ↓
AES-256-GCM Encryption
    ├─→ 12-byte random nonce
    ├─→ Ciphertext
    └─→ 16-byte authentication tag
    ↓
Base64([nonce || ciphertext+tag])
    ↓
Stored in encrypted database
```

#### Key security properties

- Changing the master password updates the protected credential record.
- Restoring a backup writes records and categories in a database transaction.
- AES-GCM verifies authenticity before returning decrypted data.
- The app wipes mutable key buffers when possible. Dart strings containing
  sensitive text are managed by the runtime.

### Network Transparency

- Website icons in the vault list are fetched from Google's favicon service.
  The request includes the hostname from the saved site URL.
- The theme uses Inter through Google Fonts and may fetch missing font files.
- The code includes a Have I Been Pwned client that sends the first five hex
  characters of a password hash. The current vault screens do not invoke it.

## Development

### Code Style

- Follow Dart style guide
- Use meaningful variable names
- Add security comments for sensitive operations
- Document all public APIs

### Security Considerations

When contributing, ensure:

1. **Never log sensitive data**: No `print()`, `debugPrint()`, or `log()` calls with passwords, keys, or personal data
2. **Always zero memory**: Use `try-finally` with `zeroMemory()` for sensitive operations
3. **Use transactions**: Wrap multi-step database operations in transactions
4. **Validate inputs**: Check file sizes, formats, and user inputs at boundaries
5. **Sanitize errors**: Don't leak implementation details in user-facing error messages

### Building Release Versions

#### Android

Use Flutter 3.38.9, JDK 17, Android SDK 36 and NDK 28.2.13676358.
The application ID is `dev.nn80nn.turtlevault`. Create `android/key.properties` with `storeFile`,
`storePassword`, `keyAlias` and `keyPassword` for the upload key. Keep the
keystore and signing properties private.

```bash
flutter pub get
flutter build appbundle --release
```

#### GitHub Releases

Add these repository secrets in **Settings → Secrets and variables → Actions**.
Use the same signing key for every update distributed through GitHub Releases.

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded keystore file |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Signing key alias |
| `ANDROID_KEY_PASSWORD` | Signing key password |

Update `version` in `pubspec.yaml` and increment the build number after `+`
for each release. After pushing the version commit, push its matching tag,
for example `v1.0.0` for `1.0.0+1`:

```bash
git tag v1.0.0
git push origin v1.0.0
```

The [Android release workflow](.github/workflows/android-release.yml) runs
tests, verifies the APK signature, and publishes the APK and its SHA-256
checksum in GitHub Releases. To retry, rerun the workflow or dispatch it
against the existing version tag. Published releases are left intact.

#### iOS

```bash
# Build IPA
flutter build ipa --release
```

### Testing

```bash
# Run unit tests
flutter test

# Run integration tests
flutter test integration_test/
```

## Security limitations

- Android biometric unlock uses the app's biometric prompt before reading
  its key from encrypted storage. The key is not bound to biometric
  authentication by an Android Keystore CryptoObject.
- Third-party keyboards can retain clipboard text after TurtleVault clears it.

## Dependencies

### Core
- `flutter_riverpod` - State management
- `go_router` - Navigation
- `shared_preferences` - Simple key-value storage

### Security
- `cryptography` & `cryptography_flutter` - Native PBKDF2 implementation
- `encrypt` - AES-GCM encryption wrapper
- `crypto` - SHA-256 hashing
- `flutter_secure_storage` - Platform secure storage
- `local_auth` - Biometric authentication
- Custom platform channel (`MainActivity.kt`) - Screenshot protection via FLAG_SECURE (Android)

### Database
- `drift` - Type-safe SQLite wrapper
- `sqlite3_flutter_libs` - SQLite with SQLCipher support
- `sqlcipher_flutter_libs` - SQLCipher encryption

### UI/UX
- `flutter_slidable` - Swipe actions
- `file_picker` - File selection
- `intl` - Internationalization

## License

MIT License

Copyright (c) 2024 TurtleVault

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Disclaimer

TurtleVault is provided as-is for personal use. While we implement industry-standard security practices, no password manager is 100% secure. Always:

- Use a strong, unique master password
- Keep your device secure with a lock screen
- Regularly back up your vault (using the encrypted export feature)
- Keep the app updated to receive security patches

**Remember**: The security of your vault depends on your master password. Choose wisely and never share it.
