import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the saved property ids are kept: on this phone, as the website keeps them in the browser.
/// No account is needed to save a property.
class SavedPropertiesStore {
  static const _key = 'saved_property_ids';

  Future<List<String>> read() async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_key) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> write(List<String> ids) async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(_key, ids);
    } catch (_) {
      // Still saved for this session; it just will not survive a restart.
    }
  }
}

final savedPropertiesStoreProvider = Provider<SavedPropertiesStore>((ref) => SavedPropertiesStore());

/// The ids of the saved properties, most recently saved first.
class SavedPropertiesNotifier extends StateNotifier<List<String>> {
  final SavedPropertiesStore _store;
  SavedPropertiesNotifier(this._store) : super(const []) {
    _store.read().then((ids) {
      if (mounted && state.isEmpty) state = ids;
    });
  }

  bool isSaved(String id) => state.contains(id);

  /// Saves or un-saves; returns true when the property is now saved.
  bool toggle(String id) {
    final saved = !state.contains(id);
    state = saved ? [id, ...state] : state.where((x) => x != id).toList();
    _store.write(state);
    return saved;
  }
}

final savedPropertiesProvider =
    StateNotifierProvider<SavedPropertiesNotifier, List<String>>((ref) => SavedPropertiesNotifier(ref.read(savedPropertiesStoreProvider)));
