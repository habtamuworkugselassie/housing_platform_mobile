import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/i18n/expo_dates.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';

/// The Expo's dates are a setting on the server. No screen writes them.
void main() {
  tearDown(() {
    setExpoTexts(const {});
    setActiveTranslations(AppLanguage.english, const {});
  });

  test('a text names the date and shows the dates in force', () {
    expect(tr('{{expo_dates}} · Addis Convention Center'), '9–13 January 2027 · Addis Convention Center');
    setExpoTexts(const {'expo_dates': '20–24 February 2027', 'expo_month': 'February'});
    expect(tr('{{expo_dates}} · Addis Convention Center'), '20–24 February 2027 · Addis Convention Center');
    expect(tr('See you in {{expo_month}}.'), 'See you in February.');
    // A form the server did not send keeps its shipped words; an unknown name is left as written.
    expect(tr('{{expo_ethiopian_dates}}'), 'Tir 01–05, 2019 E.C.');
    expect(tr('{{expo_unknown}}'), '{{expo_unknown}}');
  });

  test('the Amharic sentence is filled with the Amharic words', () {
    setActiveTranslations(AppLanguage.amharic, const {
      '{{expo_dates}} · Addis Convention Center': '{{expo_dates_am}} · አዲስ ኮንቬንሽን ማእከል',
    });
    setExpoTexts(const {'expo_dates': '20–24 February 2027', 'expo_dates_am': 'ፌብሩዋሪ 20–24, 2027'});
    expect(tr('{{expo_dates}} · Addis Convention Center'), 'ፌብሩዋሪ 20–24, 2027 · አዲስ ኮንቬንሽን ማእከል');
  });

  test('reads the dates out of the display settings, and nothing out of an older server', () {
    expect(
      expoTextsOf({
        'expo': {
          'startDate': '2027-02-20',
          'endDate': '2027-02-24',
          'texts': {'expo_dates': '20–24 February 2027'},
        },
      }),
      {'expo_dates': '20–24 February 2027'},
    );
    expect(expoTextsOf({'footer': null}), isNull);
    expect(expoTextsOf(null), isNull);
  });

  test('no screen and no translation writes the date', () {
    final written = [
      ...shippedExpoTexts.values.where((w) => w.length > 6),
      'January 2027',
      'February 2027',
    ];
    final files = [
      ...Directory('lib').listSync(recursive: true).whereType<File>().where((f) =>
          f.path.endsWith('.dart') && !f.path.endsWith('expo_dates.dart')),
      File('assets/i18n/am.json'),
    ];
    for (final file in files) {
      final text = file.readAsStringSync();
      for (final words in written) {
        expect(text.contains(words), isFalse, reason: '${file.path} writes the Expo date as "$words"');
      }
      for (final m in RegExp(r'\{\{(expo_[a-z_]+)\}\}').allMatches(text)) {
        expect(shippedExpoTexts.keys, contains(m.group(1)), reason: '${file.path} uses ${m.group(0)}');
      }
    }
  });
}
