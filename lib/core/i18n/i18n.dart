import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../providers/auth_provider.dart';

/// The app's two languages. Text is written in plain English in the code, as on the website,
/// and looked up by that English sentence: a sentence with no Amharic yet shows in English.
///
/// Amharic comes from two places, the later winning:
///  1. `assets/i18n/am.json`, shipped with the app;
///  2. what an admin saved under Settings > Translations on the website
///     (`/public/translations/am`), so a wording fixed there reaches the app without a release.
class AppLanguage {
  AppLanguage._();
  static const english = 'en';
  static const amharic = 'am';
  static const names = {english: 'English', amharic: 'አማርኛ'};
}

Map<String, String> _active = const {};
String _language = AppLanguage.english;

/// The current language code, for the few places that send it to the server.
String get currentLanguage => _language;

/// The sentence in the current language; the English itself when there is no translation.
String tr(String english) {
  if (_active.isEmpty || english.isEmpty) return english;
  final hit = _active[english];
  if (hit != null && hit.isNotEmpty) return hit;
  // Sentences are stored trimmed; text that carries its own leading or trailing space keeps it.
  final trimmed = english.trim();
  if (trimmed.length != english.length) {
    final inner = _active[trimmed];
    if (inner != null && inner.isNotEmpty) return english.replaceFirst(trimmed, inner);
  }
  return english;
}

/// [tr] for the optional texts Flutter draws itself (field labels, hints, errors, tooltips).
String? trn(String? english) => english == null ? null : tr(english);

/// For tests and for the language notifier: replaces the active translations.
void setActiveTranslations(String language, Map<String, String> translations) {
  _language = language;
  _active = language == AppLanguage.english ? const {} : translations;
}

class LanguageStore {
  static const _key = 'app_language';

  Future<String> read() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_key) ?? AppLanguage.english;
    } catch (_) {
      return AppLanguage.english;
    }
  }

  Future<void> write(String language) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, language);
    } catch (_) {}
  }

  /// The translations shipped with the app.
  Future<Map<String, String>> shipped(String language) async {
    try {
      final raw = jsonDecode(await rootBundle.loadString('assets/i18n/$language.json'));
      return raw is Map ? {for (final e in raw.entries) e.key.toString(): e.value.toString()} : const {};
    } catch (_) {
      return const {};
    }
  }
}

final languageStoreProvider = Provider<LanguageStore>((ref) => LanguageStore());

/// Set once the first screen after the splash is showing; a language change then reopens the
/// app on that screen instead of replaying the splash.
bool appStarted = false;

/// Reads the saved language and its shipped translations before the first frame, so an Amharic
/// reader never sees an English flash. Returns the language to start with.
Future<String> loadSavedLanguage(LanguageStore store) async {
  final language = await store.read();
  setActiveTranslations(language, language == AppLanguage.english ? const {} : await store.shipped(language));
  return language;
}

/// The language code in use. Changing it rebuilds the app (see `main.dart`).
class LanguageNotifier extends StateNotifier<String> {
  final LanguageStore _store;
  final ApiClient _api;
  LanguageNotifier(this._store, this._api, [String initial = AppLanguage.english]) : super(initial) {
    if (initial != AppLanguage.english) _fetchSaved(initial);
  }

  Future<void> set(String language) async {
    if (language == state) return;
    await _store.write(language);
    setActiveTranslations(language, language == AppLanguage.english ? const {} : await _store.shipped(language));
    if (mounted) state = language;
    if (language != AppLanguage.english) _fetchSaved(language);
  }

  /// What an admin saved on the website wins over what was shipped. It is applied quietly:
  /// screens opened from now on show it; offline, the shipped text stays.
  Future<void> _fetchSaved(String language) async {
    try {
      final data = (await _api.get('/public/translations/$language')).data;
      if (data is Map && data.isNotEmpty && _language == language) {
        final shipped = await _store.shipped(language);
        setActiveTranslations(language, {...shipped, for (final e in data.entries) e.key.toString(): e.value.toString()});
      }
    } catch (_) {}
  }
}

/// The language the app started in, read by `main()` before the first frame.
final initialLanguageProvider = Provider<String>((ref) => AppLanguage.english);

final languageProvider = StateNotifierProvider<LanguageNotifier, String>((ref) =>
    LanguageNotifier(ref.read(languageStoreProvider), ref.read(apiClientProvider), ref.read(initialLanguageProvider)));
