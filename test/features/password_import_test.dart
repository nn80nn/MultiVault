import 'package:flutter_test/flutter_test.dart';
import 'package:multivault/features/import_export/data/parsers/chrome_csv_parser.dart';
import 'package:multivault/features/import_export/data/parsers/generic_json_parser.dart';

void main() {
  test('CSV preserves numeric passwords and leading or trailing spaces', () {
    final entries = ChromeCsvParser().parse(
      'name,url,username,password\n'
      'First,https://example.test,user,00123\n'
      'Second,https://example.test,user," padded "\n',
    );
    expect(entries.map((entry) => entry.encryptedPassword), [
      '00123',
      ' padded ',
    ]);
  });

  test('JSON preserves whitespace in passwords', () {
    final entries = GenericJsonParser().parse(
      '[{"title":"Test","username":"user","password":" padded "}]',
    );
    expect(entries.single.encryptedPassword, ' padded ');
  });
}
