import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import '../providers/auth_provider.dart';

/// What can be reported, as the backend names it (`POST /reports`).
enum ReportTarget { review, liveBroadcast, property, building, listing, tender, organization }

extension ReportTargetApi on ReportTarget {
  String get apiName => switch (this) {
        ReportTarget.review => 'REVIEW',
        ReportTarget.liveBroadcast => 'LIVE_BROADCAST',
        ReportTarget.property => 'PROPERTY',
        ReportTarget.building => 'BUILDING',
        ReportTarget.listing => 'LISTING',
        ReportTarget.tender => 'TENDER',
        ReportTarget.organization => 'ORGANIZATION',
      };
}

/// The reasons offered, with the words the person reads.
const reportReasons = <String, String>{
  'OFFENSIVE': 'Offensive or abusive',
  'SPAM': 'Spam or advertising',
  'FRAUD': 'Scam or fraud',
  'WRONG_INFORMATION': 'Wrong or misleading information',
  'OTHER': 'Something else',
};

/// Reports something that should not be on the platform. Open to everyone, signed in or not; an
/// administrator reviews every report.
class ReportService {
  final ApiClient _api;
  ReportService(this._api);

  Future<void> send({
    required ReportTarget target,
    required String targetId,
    String? title,
    required String reason,
    String? details,
  }) async {
    await _api.post('/reports', data: {
      'targetType': target.apiName,
      'targetId': targetId,
      if (title != null && title.isNotEmpty) 'targetTitle': title,
      'reason': reason,
      if (details != null && details.trim().isNotEmpty) 'details': details.trim(),
    });
  }
}

final reportServiceProvider = Provider<ReportService>((ref) => ReportService(ref.read(apiClientProvider)));

/// Where the reported items are remembered: on this phone, like the saved properties.
class HiddenContentStore {
  static const _key = 'reported_content_keys';

  Future<List<String>> read() async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_key) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> write(List<String> keys) async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(_key, keys);
    } catch (_) {
      // Still hidden for this session.
    }
  }
}

final hiddenContentStoreProvider = Provider<HiddenContentStore>((ref) => HiddenContentStore());

/// What this person reported. A reported review or live broadcast is hidden from them at once,
/// without waiting for an administrator; nobody has to keep looking at what they found abusive.
class HiddenContentNotifier extends StateNotifier<Set<String>> {
  final HiddenContentStore _store;
  HiddenContentNotifier(this._store) : super(const {}) {
    _store.read().then((keys) {
      if (mounted) state = {...state, ...keys};
    });
  }

  static String keyOf(ReportTarget target, String id) => '${target.apiName}:$id';

  bool isHidden(ReportTarget target, String id) => state.contains(keyOf(target, id));

  void hide(ReportTarget target, String id) {
    state = {...state, keyOf(target, id)};
    _store.write(state.toList());
  }
}

final hiddenContentProvider =
    StateNotifierProvider<HiddenContentNotifier, Set<String>>((ref) => HiddenContentNotifier(ref.read(hiddenContentStoreProvider)));
