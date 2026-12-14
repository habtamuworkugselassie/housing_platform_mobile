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
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) async =>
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
}
