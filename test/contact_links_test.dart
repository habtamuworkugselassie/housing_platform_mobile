import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/widgets/record_sections.dart';

void main() {
  test('Telegram link is built from the phone when no handle is stored', () {
    expect(telegramLink(null, phone: '+251 911 971 336'), 'https://t.me/+251911971336');
    expect(whatsAppLink('+251 911 971 336'), 'https://wa.me/251911971336');
  });

  test('a stored Telegram handle or URL wins over the phone', () {
    expect(telegramLink('@meritproperties', phone: '+251911971336'), 'https://t.me/meritproperties');
    expect(telegramLink('https://t.me/meritproperties', phone: '+251911971336'), 'https://t.me/meritproperties');
  });

  test('no handle and a too-short or missing phone yields null', () {
    expect(telegramLink(null, phone: '123'), isNull);
    expect(telegramLink(null), isNull);
    expect(telegramLink(''), isNull);
  });
}
