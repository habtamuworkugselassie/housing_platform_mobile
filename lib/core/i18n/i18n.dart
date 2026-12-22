import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../providers/auth_provider.dart';
import 'expo_dates.dart';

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

/// Sentences with values in them, such as `{1} new orders to accept`: the English with each
/// `{n}` matching any text, and the translation with the same `{n}` where Amharic puts them.
/// The extractor writes them from `'${count} new orders to accept'` in the code, so a sentence
/// with a number, a name or a price is translated without changing the line that builds it.
List<(RegExp, String, bool)> _patterns = const [];
final Map<String, String> _patternHits = {};
final _slot = RegExp(r'\{(\d+)\}');

List<(RegExp, String, bool)> _compilePatterns(Map<String, String> translations) {
  final out = <(RegExp, String, bool)>[];
  translations.forEach((english, translated) {
    if (translated.isEmpty || !_slot.hasMatch(english)) return;
    // A pattern needs words of its own; `{1}` alone would match everything.
    if (!RegExp(r'[A-Za-z]{2}').hasMatch(english.replaceAll(_slot, ''))) return;
    final source = StringBuffer('^');
    var at = 0;
    for (final m in _slot.allMatches(english)) {
      source
        ..write(RegExp.escape(english.substring(at, m.start)))
        ..write('(?<s${m.group(1)}>.+?)');
      at = m.end;
    }
    source
      ..write(RegExp.escape(english.substring(at)))
      ..write(r'$');
    // A short pattern ("{1} days", "from {1}") could also match text people typed, such as a
    // listing title; it only applies when its values hold a number.
    // Punctuation around a value ("Cancelled: {1}", "Delete "{1}"?") is specific enough.
    final fixed = english.replaceAll(_slot, '');
    final words = RegExp(r'[A-Za-z]{2,}').allMatches(fixed).length;
    final bare = RegExp(r'^[A-Za-z ]*$').hasMatch(fixed);
    try {
      out.add((RegExp(source.toString(), dotAll: true), translated, words < 3 && bare));
    } catch (_) {
      // A pattern that repeats a slot number cannot be compiled; it is left out.
    }
  });
  // The most specific first: the pattern with the most fixed text wins.
  out.sort((a, b) => b.$1.pattern.length.compareTo(a.$1.pattern.length));
  return out;
}

String? _byPattern(String english) {
  if (_patterns.isEmpty) return null;
  final cached = _patternHits[english];
  if (cached != null) return cached;
  for (final (pattern, translated, needsNumber) in _patterns) {
    final m = pattern.firstMatch(english);
    if (m == null) continue;
    if (needsNumber && !m.groupNames.every((n) => RegExp(r'\d').hasMatch(m.namedGroup(n) ?? ''))) continue;
    // Each value is translated too when it is a known word, e.g. a status.
    final result = translated.replaceAllMapped(_slot, (s) {
      final value = m.namedGroup('s${s.group(1)}');
      return value == null ? s.group(0)! : tr(value);
    });
    if (_patternHits.length > 2000) _patternHits.clear();
    _patternHits[english] = result;
    return result;
  }
  return null;
}

/// Amharic the server sent beside an English value (a category's name, a listing's Amharic
/// description). [tr] uses it, so the value shows in Amharic wherever it is displayed, and goes
/// back to English when the reader does.
final Map<String, String> _learned = {};

/// Remembers the Amharic for a value that came from the server. Nothing happens when either is
/// missing.
void learnAmharic(String? english, String? amharic) {
  final en = english?.trim() ?? '';
  final am = amharic?.trim() ?? '';
  if (en.isEmpty || am.isEmpty || en == am) return;
  if (_learned.length > 5000) _learned.clear();
  _learned[en] = am;
}

/// The current language code, for the few places that send it to the server.
String get currentLanguage => _language;

/// The sentence in the current language; the English itself when there is no translation. A
/// sentence that names the Expo's dates (`{{expo_dates}}`) gets the dates in force.
String tr(String english) => fillExpo(_translated(english));

String _translated(String english) {
  if (_active.isEmpty || english.isEmpty) return english;
  final hit = _active[english];
  if (hit != null && hit.isNotEmpty) return hit;
  if (_language == AppLanguage.amharic) {
    final learned = _learned[english.trim()];
    if (learned != null) return english.replaceFirst(english.trim(), learned);
  }
  // Sentences are stored trimmed; text that carries its own leading or trailing space keeps it.
  final trimmed = english.trim();
  if (trimmed.length != english.length) {
    final inner = _active[trimmed];
    if (inner != null && inner.isNotEmpty) return english.replaceFirst(trimmed, inner);
  }
  return _byPattern(english) ?? english;
}

/// [tr] for the optional texts Flutter draws itself (field labels, hints, errors, tooltips).
String? trn(String? english) => english == null ? null : tr(english);

/// For tests and for the language notifier: replaces the active translations.
void setActiveTranslations(String language, Map<String, String> translations) {
  _language = language;
  _active = language == AppLanguage.english ? const {} : translations;
  _patterns = _compilePatterns(_active);
  _patternHits.clear();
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
