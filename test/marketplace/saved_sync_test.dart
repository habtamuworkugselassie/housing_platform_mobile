import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/saved_properties_provider.dart';

class MemoryStore extends SavedPropertiesStore {
  MemoryStore([List<String>? ids]) : ids = ids ?? [];
  List<String> ids;
  String? syncedUser;
  List<String> pending = [];
  @override
  Future<List<String>> read() async => ids;
  @override
  Future<void> write(List<String> value) async => ids = List.of(value);
  @override
  Future<String?> readSyncedUser() async => syncedUser;
  @override
  Future<void> writeSyncedUser(String? userId) async => syncedUser = userId;
  @override
  Future<List<String>> readPending() async => pending;
  @override
  Future<void> writePending(List<String> value) async => pending = List.of(value);
}

class FakeFavorites extends FavoritesService {
  FakeFavorites([List<String>? ids]) : server = ids ?? [], super(ApiClient());
  List<String> server;
  bool offline = false;
  @override
  Future<List<String>> list() async => offline ? throw Exception('offline') : List.of(server);
  @override
  Future<void> add(String id) async {
    if (offline) throw Exception('offline');
    if (!server.contains(id)) server.add(id);
  }

  @override
  Future<void> remove(String id) async {
    if (offline) throw Exception('offline');
    server.remove(id);
  }
}

/// Saved properties follow the account: saving needs none, signing in matches the two lists.
void main() {
  test('a visitor saves on the phone only', () async {
    final store = MemoryStore();
    final server = FakeFavorites();
    final saved = SavedPropertiesNotifier(store, server);
    await saved.onAccount(null);
    expect(saved.toggle('p1'), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(store.ids, ['p1']);
    expect(server.server, isEmpty);
  });

  test('signing in for the first time joins the two lists, losing nothing', () async {
    final store = MemoryStore(['p1', 'p2']);
    final server = FakeFavorites(['p2', 'p9']);
    final saved = SavedPropertiesNotifier(store, server);
    await saved.onAccount('u1');
    expect(saved.state, ['p1', 'p2', 'p9']);
    expect(server.server, containsAll(['p1', 'p2', 'p9']));
    expect(store.syncedUser, 'u1');
  });

  test('once matched, the account is the list: a removal elsewhere reaches this phone', () async {
    final store = MemoryStore(['p1', 'p2'])..syncedUser = 'u1';
    final server = FakeFavorites(['p2', 'p5']);
    final saved = SavedPropertiesNotifier(store, server);
    await saved.onAccount('u1');
    expect(saved.state, ['p2', 'p5']);
    expect(server.server, ['p2', 'p5']); // p1 was removed on another device and is not put back
  });

  test('a signed-in save or removal is sent to the account', () async {
    final store = MemoryStore()..syncedUser = 'u1';
    final server = FakeFavorites(['p1']);
    final saved = SavedPropertiesNotifier(store, server);
    await saved.onAccount('u1');
    saved.toggle('p2');
    saved.toggle('p1');
    await Future<void>.delayed(Duration.zero);
    expect(server.server, ['p2']);
    expect(store.pending, isEmpty);
  });

  test('a change made offline is kept and sent at the next sync', () async {
    final store = MemoryStore()..syncedUser = 'u1';
    final server = FakeFavorites(['p1']);
    final saved = SavedPropertiesNotifier(store, server);
    await saved.onAccount('u1');

    server.offline = true;
    saved.toggle('p7'); // saved while offline
    saved.toggle('p1'); // removed while offline
    await Future<void>.delayed(Duration.zero);
    expect(store.pending, containsAll(['+p7', '-p1']));
    await saved.sync(); // still offline: the phone's list stands
    expect(saved.state, ['p7']);

    server.offline = false;
    await saved.sync();
    expect(server.server, ['p7']);
    expect(saved.state, ['p7']);
    expect(store.pending, isEmpty);
  });

  test('signing out empties the phone, so the next person does not inherit the list', () async {
    final store = MemoryStore(['p1']);
    final server = FakeFavorites();
    final saved = SavedPropertiesNotifier(store, server);
    await saved.onAccount('u1');
    await saved.onAccount(null);
    expect(saved.state, isEmpty);
    expect(store.ids, isEmpty);
    expect(store.syncedUser, isNull);
    expect(server.server, ['p1']); // still in the account

    // Someone else signs in: they get their own list, not the first person's.
    final other = FakeFavorites(['p4']);
    final theirs = SavedPropertiesNotifier(store, other);
    await theirs.onAccount('u2');
    expect(theirs.state, ['p4']);
  });
}
