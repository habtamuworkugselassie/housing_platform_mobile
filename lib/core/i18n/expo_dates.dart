import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../diagnostics/app_debug.dart';
import '../providers/auth_provider.dart';

/// The Expo's dates. They are a setting a super admin edits on the website (Admin > Settings >
/// Expo), served with `/public/display-settings` as `expo`: the two dates and every written form
/// of them, by name.
///
/// No screen writes the date. A text names it with a placeholder, `{{expo_dates}}`,
/// `{{expo_month}}` and so on (the names are the server's), and `tr` puts the current words in,
/// so every `Text('...')` is filled by itself.
///
/// The app shows the dates it last received (kept on the phone), and before it has ever been
/// online, the ones below.
const Map<String, String> shippedExpoTexts = {
  'expo_dates': '9–13 January 2027',
  'expo_dates_short': '9–13 January',
  'expo_dates_abbr': '9–13 Jan 2027',
  'expo_month': 'January',
  'expo_ethiopian_dates': 'Tir 01–05, 2019 E.C.',
  'expo_dates_am': 'ጃንዋሪ 9–13, 2027',
  'expo_from_to_am': 'ከጃንዋሪ 9 እስከ 13 ቀን 2027',
  'expo_month_am': 'ጃንዋሪ',
  'expo_ethiopian_dates_am': 'ጥር 01–05, 2019 ዓ.ም',
  'expo_ethiopian_dates_short_am': 'ጥር 01–05',
  'expo_ethiopian_from_to_am': 'ከጥር 1 እስከ 5 ቀን 2019 ዓ.ም',
  'expo_ethiopian_month_am': 'ጥር',
};

Map<String, String> _texts = shippedExpoTexts;
final _placeholder = RegExp(r'\{\{(expo_[a-z_]+)\}\}');

/// Puts the date's words where a text names them.
String fillExpo(String text) {
  if (!text.contains('{{expo_')) return text;
  return text.replaceAllMapped(_placeholder, (m) => _texts[m.group(1)] ?? m.group(0)!);
}

/// Takes the `texts` the server sent (or, in a test, any). Names it did not send keep their words.
void setExpoTexts(Map<String, String> texts) {
  _texts = texts.isEmpty ? shippedExpoTexts : {...shippedExpoTexts, ...texts};
}

/// The `texts` of the `expo` part of the display settings; null when it is missing or unusable.
Map<String, String>? expoTextsOf(dynamic displaySettings) {
  final expo = displaySettings is Map ? displaySettings['expo'] : null;
  final texts = expo is Map ? expo['texts'] : null;
  if (texts is! Map || texts['expo_dates'] is! String) return null;
  return {for (final e in texts.entries) e.key.toString(): e.value.toString()};
}

/// The dates last received, kept on the phone so the next start shows them at once.
class ExpoDatesStore {
  static const _key = 'expo_date_texts';

  Future<Map<String, String>> read() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      final data = raw == null ? null : jsonDecode(raw);
      return data is Map ? {for (final e in data.entries) e.key.toString(): e.value.toString()} : const {};
    } catch (_) {
      return const {};
    }
  }

  Future<void> write(Map<String, String> texts) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(texts));
    } catch (_) {}
  }
}

/// Before the first frame: the dates the phone last received.
Future<void> loadSavedExpoDates(ExpoDatesStore store) async => setExpoTexts(await store.read());

final expoDatesStoreProvider = Provider<ExpoDatesStore>((ref) => ExpoDatesStore());

/// Asks the server for the dates once, when the app starts. It is applied quietly: screens opened
/// from then on show it; offline, the last known dates stay.
final expoDatesProvider = FutureProvider<void>((ref) async {
  try {
    final settings = (await ref.read(apiClientProvider).get('/public/display-settings')).data;
    // The same answer carries the switch of the app's debugging (testing builds only).
    final debug = AppDebug.instance;
    if (debug != null && settings is Map) unawaited(debug.heard(settings['appDebug'] == true));
    final texts = expoTextsOf(settings);
    if (texts == null) return;
    setExpoTexts(texts);
    await ref.read(expoDatesStoreProvider).write(texts);
  } catch (_) {}
});
