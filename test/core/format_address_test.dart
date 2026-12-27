import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/utils/format_address.dart';

void main() {
  group('formatAddress', () {
    test('joins the distinct parts with a comma', () {
      expect(formatAddress(['Bole Road', 'Addis Ababa', 'Ethiopia']), 'Bole Road, Addis Ababa, Ethiopia');
    });

    test('drops a city/state that repeats the same place', () {
      expect(formatAddress(['Addis Ababa', 'Addis Ababa', 'Ethiopia']), 'Addis Ababa, Ethiopia');
    });

    test('drops a part the address line already contains (case-insensitive)', () {
      expect(formatAddress(['Bole, Addis Ababa', 'addis ababa', 'Ethiopia']), 'Bole, Addis Ababa, Ethiopia');
    });

    test('skips blanks and nulls', () {
      expect(formatAddress([null, '', 'Addis Ababa', '  ']), 'Addis Ababa');
    });

    test('returns an empty string when nothing is given', () {
      expect(formatAddress([]), '');
    });
  });
}
