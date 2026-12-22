import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/widgets/legal_links.dart';

void main() {
  tearDown(() => setActiveTranslations(AppLanguage.english, const {}));

  test('the legal pages open in the language the app is in', () {
    setActiveTranslations(AppLanguage.english, const {});
    expect(LegalPages.privacy, endsWith('/privacy'));
    expect(LegalPages.privacy, isNot(contains('/am/')));

    setActiveTranslations(AppLanguage.amharic, const {'Back': 'ተመለስ'});
    expect(LegalPages.privacy, endsWith('/am/privacy'));
    expect(LegalPages.terms, endsWith('/am/terms'));
    expect(LegalPages.webPage('/register-company'), endsWith('/am/register-company'));
  });
}
