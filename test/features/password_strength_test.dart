import 'package:flutter_test/flutter_test.dart';
import 'package:multivault/core/utils/password_strength.dart';

void main() {
  group('common passwords are weak', () {
    for (final password in [
      'password123',
      'Password123!',
      'P@ssw0rd',
      'p@ssword2024',
      'Qwerty2024',
      'qwertyuiop',
      'letmein!!',
      'iloveyou1',
      'admin123',
      '12345678',
      '1234567890',
      'abcdefgh',
      'aaaaaaaaaaaa',
      'zxcvbnm',
      'Пароль123',
    ]) {
      test(password, () {
        expect(PasswordStrengthCalculator.isCommonPattern(password), isTrue);
        expect(
          PasswordStrengthCalculator.evaluate(password),
          PasswordStrength.weak,
        );
      });
    }
  });

  group('strong passwords stay strong', () {
    for (final password in [
      'rWL9W\$fMG_nyiRPpP8io',
      'Foam-Post-Skin-Sharp-Navy',
      'correct horse battery staple',
      'Tv8kQm2LxP4n9.x',
    ]) {
      test(password, () {
        expect(PasswordStrengthCalculator.isCommonPattern(password), isFalse);
        expect(
          PasswordStrengthCalculator.evaluate(password).index,
          greaterThanOrEqualTo(PasswordStrength.strong.index),
        );
      });
    }
  });

  test('underscore and dash count as special characters', () {
    final status = PasswordStrengthCalculator.getRequirementStatus('ab_cd-ef');
    expect(status['hasSymbol'], isTrue);
  });
}
