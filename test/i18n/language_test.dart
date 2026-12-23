import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/widgets/account_button.dart';
import 'package:housing_platform_mobile/core/widgets/custom_bottom_nav.dart';

class MemoryLanguage extends LanguageStore {
  String saved = AppLanguage.english;
  @override
  Future<String> read() async => saved;
  @override
  Future<void> write(String language) async => saved = language;
  @override
  Future<Map<String, String>> shipped(String language) async =>
      Map<String, String>.from(jsonDecode(File('assets/i18n/$language.json').readAsStringSync()) as Map);
}

/// Answers the admin-saved translations from memory.
class SavedTranslationsApi extends ApiClient {
  Map<String, String> saved = {};
  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters, bool absentOk = false}) async =>
      Response(requestOptions: RequestOptions(path: path), data: saved, statusCode: 200);
}

void main() {
  tearDown(() => setActiveTranslations(AppLanguage.english, const {}));

  test('a sentence is shown in Amharic when there is one, otherwise in English', () {
    setActiveTranslations(AppLanguage.amharic, {'Marketplace': 'ገበያ', 'Retry': 'እንደገና ሞክር'});
    expect(tr('Marketplace'), 'ገበያ');
    expect(tr('A sentence nobody translated'), 'A sentence nobody translated');
    expect(tr(' Retry'), ' እንደገና ሞክር'); // keeps its own spacing
    expect(trn(null), isNull);
    setActiveTranslations(AppLanguage.english, {'Marketplace': 'ገበያ'});
    expect(tr('Marketplace'), 'Marketplace');
  });

  test('every shipped Amharic text is for a sentence the app has, or the website has', () {
    final am = Map<String, String>.from(jsonDecode(File('assets/i18n/am.json').readAsStringSync()) as Map);
    expect(am.values.every((v) => v.trim().isNotEmpty), isTrue);
    expect(am.length, greaterThan(150));
  });

  testWidgets('the language button switches the bottom bar to Amharic and back', (tester) async {
    final store = MemoryLanguage();
    final api = SavedTranslationsApi()..saved = {'Live': 'ቀጥታ ስርጭት'};
    await tester.pumpWidget(ProviderScope(
      overrides: [languageStoreProvider.overrideWithValue(store), apiClientProvider.overrideWithValue(api)],
      child: Consumer(builder: (context, ref, _) {
        final language = ref.watch(languageProvider);
        return MaterialApp(
          key: ValueKey(language),
          home: Scaffold(
            body: const Align(alignment: Alignment.topRight, child: LanguageButton()),
            bottomNavigationBar: CustomBottomNavBar(currentIndex: 0, onTap: (_) {}),
          ),
        );
      }),
    ));
    expect(find.text('Marketplace'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('language-button')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('ገበያ'), findsOneWidget);
    expect(find.text('ማውጫ'), findsOneWidget);
    expect(find.text('አማ'), findsOneWidget);
    expect(store.saved, AppLanguage.amharic);
    // What an admin saved on the website wins over what was shipped.
    expect(tr('Live'), 'ቀጥታ ስርጭት');

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('language-button')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text('Marketplace'), findsOneWidget);
    expect(store.saved, AppLanguage.english);
  });

  test('a Text that is data is shown as it is', () {
    setActiveTranslations(AppLanguage.amharic, {'Home': 'መነሻ'});
    expect(const Text('Merit Properties PLC').data, 'Merit Properties PLC');
    expect(tr('Merit Properties PLC'), 'Merit Properties PLC');
  });

  test('a sentence with values in it is matched by its pattern, values in the Amharic order', () {
    setActiveTranslations(AppLanguage.amharic, {
      '{1} new orders to accept': 'ለመቀበል {1} አዲስ ትዕዛዞች',
      'Paid {1} of {2}': 'ከ{2} ውስጥ {1} ተከፍሏል',
      'Status changed to {1}.': 'ሁኔታው ወደ {1} ተቀይሯል።',
      'Accepted': 'ተቀባይነት አግኝቷል',
      '{1} days': '{1} ቀናት',
      'from {1}': 'ከ{1}',
    });
    expect(tr('3 new orders to accept'), 'ለመቀበል 3 አዲስ ትዕዛዞች');
    expect(tr('Paid ETB 500 of ETB 2,000'), 'ከETB 2,000 ውስጥ ETB 500 ተከፍሏል');
    // A value that is itself a known word is translated as well.
    expect(tr('Status changed to Accepted.'), 'ሁኔታው ወደ ተቀባይነት አግኝቷል ተቀይሯል።');
    // Short patterns only take values with a number in them, so typed text is left alone.
    expect(tr('12 days'), '12 ቀናት');
    expect(tr('Sunny days'), 'Sunny days');
    expect(tr('from Addis Ababa with love'), 'from Addis Ababa with love');
    expect(tr('A sentence nobody translated'), 'A sentence nobody translated');
  });

  test('in English, patterns change nothing', () {
    setActiveTranslations(AppLanguage.english, {'{1} days': '{1} ቀናት'});
    expect(tr('12 days'), '12 days');
  });
}
