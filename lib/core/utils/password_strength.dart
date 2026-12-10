import 'dart:math';

import 'common_passwords.dart';

enum PasswordStrength { weak, fair, strong, veryStrong }

class PasswordStrengthCalculator {
  PasswordStrengthCalculator._();

  static double calculateEntropy(String password) {
    if (password.isEmpty) return 0;

    int charsetSize = 0;
    if (password.contains(RegExp(r'[a-z]'))) charsetSize += 26;
    if (password.contains(RegExp(r'[A-Z]'))) charsetSize += 26;
    if (password.contains(RegExp(r'[0-9]'))) charsetSize += 10;
    if (password.contains(RegExp(r'[!@#$%^&*()_+\-=\[\]{}|;:,.<>?/~`]'))) {
      charsetSize += 33;
    }

    if (charsetSize == 0) charsetSize = 1;
    return password.length * (log(charsetSize) / log(2));
  }

  static const _sequences = [
    'abcdefghijklmnopqrstuvwxyz',
    '01234567890',
    'qwertyuiop',
    'asdfghjkl',
    'zxcvbnm',
    'йцукенгшщзхъ',
  ];

  static const _leet = {
    '@': 'a', '4': 'a', '8': 'b', '3': 'e', '1': 'i', '!': 'i', '0': 'o',
    '\$': 's', '5': 's', '7': 't', '2': 'z',
  };

  /// True when the password is a well-known password with cosmetic changes:
  /// capitals, l33t substitutions, or digits and symbols stuck to the ends
  /// (`Password123!`, `p@ssw0rd`, `Qwerty2024`), a keyboard or alphabet
  /// run, or one character repeated.
  static bool isCommonPattern(String password) {
    final lower = password.toLowerCase();
    if (lower.isEmpty) return false;

    // Strip what people add around a word: leading/trailing digits and
    // symbols ("!!password2024#").
    final core = lower.replaceAll(RegExp(r'^[^a-zа-яё]+|[^a-zа-яё]+$'), '');
    final unleeted = core
        .split('')
        .map((c) => _leet[c] ?? c)
        .join()
        .replaceAll(RegExp(r'^[^a-zа-яё]+|[^a-zа-яё]+$'), '');

    for (final candidate in {lower, core, unleeted}) {
      if (candidate.isNotEmpty && commonPasswordWords.contains(candidate)) {
        return true;
      }
    }

    final compact = lower.replaceAll(RegExp(r'[^a-zа-яё0-9]'), '');
    if (compact.length >= 3 && RegExp(r'^(.)\1+$').hasMatch(compact)) {
      return true;
    }
    // Only digits, or a run taken from the alphabet or a keyboard row.
    if (RegExp(r'^[0-9]+$').hasMatch(compact) && compact.length < 16) {
      return true;
    }
    for (final run in _sequences) {
      if (compact.length >= 4 &&
          (run.contains(compact) ||
              run.split('').reversed.join().contains(compact))) {
        return true;
      }
    }
    return false;
  }

  static PasswordStrength evaluate(String password) {
    if (isCommonPattern(password)) return PasswordStrength.weak;
    final entropy = calculateEntropy(password);
    if (entropy < 28) return PasswordStrength.weak;
    if (entropy < 50) return PasswordStrength.fair;
    if (entropy < 70) return PasswordStrength.strong;
    return PasswordStrength.veryStrong;
  }

  static bool meetsRequirements(String password) {
    if (password.length < 12) return false;
    if (!password.contains(RegExp(r'[a-z]'))) return false;
    if (!password.contains(RegExp(r'[A-Z]'))) return false;
    if (!password.contains(RegExp(r'[0-9]'))) return false;
    if (!password.contains(RegExp(r'[!@#$%^&*()_+\-=\[\]{}|;:,.<>?/~`]'))) {
      return false;
    }
    return true;
  }

  static Map<String, bool> getRequirementStatus(String password) {
    return {
      'minLength': password.length >= 12,
      'hasLowercase': password.contains(RegExp(r'[a-z]')),
      'hasUppercase': password.contains(RegExp(r'[A-Z]')),
      'hasDigit': password.contains(RegExp(r'[0-9]')),
      'hasSymbol':
          password.contains(RegExp(r'[!@#$%^&*()_+\-=\[\]{}|;:,.<>?/~`]')),
    };
  }
}
