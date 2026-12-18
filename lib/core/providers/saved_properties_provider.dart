import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_client.dart';
import 'auth_provider.dart';

/// Where the saved property ids are kept: on this phone, as the website keeps them in the browser.
/// No account is needed to save a property. For a signed-in account the list is also kept on the
/// server (see [SavedPropertiesNotifier]), so it follows the person to their other devices.
class SavedPropertiesStore {
  static const _key = 'saved_property_ids';
  static const _syncedUserKey = 'saved_property_synced_user';
  static const _pendingKey = 'saved_property_pending';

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

  /// The account this phone's list was last matched with; null when it never was.
  Future<String?> readSyncedUser() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_syncedUserKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeSyncedUser(String? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      userId == null ? await prefs.remove(_syncedUserKey) : await prefs.setString(_syncedUserKey, userId);
    } catch (_) {}
  }

  /// Changes the server has not been told yet, as "+id" (saved) or "-id" (removed).
  Future<List<String>> readPending() async {
    try {
      return (await SharedPreferences.getInstance()).getStringList(_pendingKey) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> writePending(List<String> pending) async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(_pendingKey, pending);
    } catch (_) {}
  }
}

final savedPropertiesStoreProvider = Provider<SavedPropertiesStore>((ref) => SavedPropertiesStore());

/// The account's saved properties on the server (`/favorites`).
class FavoritesService {
  final ApiClient _api;
  FavoritesService(this._api);

  Future<List<String>> list() async {
    final data = (await _api.get('/favorites')).data;
    if (data is! List) return [];
    return data.whereType<Map>().map((p) => '${p['id']}').where((id) => id.isNotEmpty && id != 'null').toList();
  }

  Future<void> add(String propertyId) async => _api.post('/favorites/$propertyId');

  Future<void> remove(String propertyId) async => _api.delete('/favorites/$propertyId');
}

final favoritesServiceProvider = Provider<FavoritesService>((ref) => FavoritesService(ref.read(apiClientProvider)));

/// The ids of the saved properties, most recently saved first.
///
/// Saving works without an account and stays on the phone. When someone signs in:
///  * the first time on this phone, what they saved as a visitor is added to their account, and
///    what their account already holds is added to the phone;
///  * afterwards the account is the list: a property removed on another device goes here too.
/// A change the server could not be told is kept and sent at the next sync. Signing out leaves
/// the phone's list empty, so the next person to use it does not inherit it.
class SavedPropertiesNotifier extends StateNotifier<List<String>> {
  final SavedPropertiesStore _store;
  final FavoritesService? _favorites;
  late final Future<void> _ready;
  String? _userId;
  List<String> _pending = [];

  SavedPropertiesNotifier(this._store, [this._favorites]) : super(const []) {
    _ready = _load();
  }

  Future<void> _load() async {
    final ids = await _store.read();
    if (mounted && state.isEmpty) state = ids;
    _pending = List.of(await _store.readPending());
  }

  bool isSaved(String id) => state.contains(id);

  /// Saves or un-saves; returns true when the property is now saved.
  bool toggle(String id) {
    final saved = !state.contains(id);
    state = saved ? [id, ...state] : state.where((x) => x != id).toList();
    _store.write(state);
    if (_userId != null && _favorites != null) _tell(id, saved);
    return saved;
  }

  /// Tells the server; a change it could not be told waits for the next sync.
  Future<void> _tell(String id, bool saved) async {
    try {
      saved ? await _favorites!.add(id) : await _favorites!.remove(id);
      _forget(id);
    } catch (_) {
      _forget(id);
      _pending.add('${saved ? '+' : '-'}$id');
    }
    await _store.writePending(_pending);
  }

  void _forget(String id) => _pending.removeWhere((p) => p.substring(1) == id);

  /// Called when the signed-in account changes: [userId] is null for a visitor.
  Future<void> onAccount(String? userId) async {
    await _ready;
    if (!mounted || userId == _userId) return;
    _userId = userId;
    if (userId == null) {
      // Signed out: the list belonged to the account that was matched with this phone.
      if (await _store.readSyncedUser() != null) {
        state = const [];
        _pending = [];
        await _store.write(const []);
        await _store.writePending(const []);
        await _store.writeSyncedUser(null);
      }
      return;
    }
    await sync();
  }

  /// Matches the phone's list with the account's. Does nothing for a visitor or while offline.
  Future<void> sync() async {
    final userId = _userId;
    final favorites = _favorites;
    if (userId == null || favorites == null) return;
    final List<String> server;
    try {
      server = await favorites.list();
    } catch (_) {
      return; // offline, or the session ended: the phone's list stands until next time
    }
    if (!mounted || _userId != userId) return;
    final firstTime = await _store.readSyncedUser() != userId;
    final wanted = <String>[];
    if (firstTime) {
      // A visitor's saves join the account; nothing is taken away from either side.
      for (final id in state) {
        if (!server.contains(id)) await _tell(id, true);
      }
      wanted
        ..addAll(state)
        ..addAll(server.where((id) => !state.contains(id)));
    } else {
      // The account is the list, apart from what the server has not been told yet.
      final added = [for (final p in List.of(_pending)) if (p.startsWith('+')) p.substring(1)];
      final removed = [for (final p in List.of(_pending)) if (p.startsWith('-')) p.substring(1)];
      for (final id in added) {
        await _tell(id, true);
      }
      for (final id in removed) {
        await _tell(id, false);
      }
      final result = {...server, ...added}..removeAll(removed);
      wanted
        ..addAll(state.where(result.contains))
        ..addAll(result.where((id) => !state.contains(id)));
    }
    if (!mounted || _userId != userId) return;
    state = wanted;
    await _store.write(wanted);
    await _store.writeSyncedUser(userId);
  }
}

final savedPropertiesProvider = StateNotifierProvider<SavedPropertiesNotifier, List<String>>((ref) {
  final notifier = SavedPropertiesNotifier(ref.read(savedPropertiesStoreProvider), ref.read(favoritesServiceProvider));
  ref.listen<AuthState>(authProvider, (_, next) => notifier.onAccount(next.user?.userId), fireImmediately: true);
  return notifier;
});
