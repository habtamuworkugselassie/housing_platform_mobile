import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';

/// Answers every request with `{"ok":true}` and remembers what was asked.
class _Server implements HttpClientAdapter {
  final asked = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    asked.add(options);
    return ResponseBody.fromString(jsonEncode({'ok': true}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// The phone's secure storage can fail to open: after the app is installed again, Android may
/// restore what it held, locked with a key that no longer exists. A request must still be sent,
/// with no sign-in, instead of waiting for ever behind a spinner.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final calls = <String>[];

  void storageAnswers(Future<Object?> Function(MethodCall call) answer) {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call.method);
      return answer(call);
    });
  }

  secureStorageRules();

  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  test('a request is sent, signed out, when the saved sign-in cannot be read', () async {
    storageAnswers((call) async {
      if (call.method == 'read') throw PlatformException(code: 'Exception encountered', message: 'BadPaddingException');
      return null;
    });
    final client = ApiClient();
    final server = _Server();
    client.dio.httpClientAdapter = server;

    final response = await client.get('/properties').timeout(const Duration(seconds: 2));

    expect(response.data, {'ok': true});
    expect(server.asked.single.headers.containsKey('Authorization'), isFalse);
    // What could not be read is removed, so the next start is clean.
    expect(calls, contains('deleteAll'));
  });

  test('a request is sent when the storage does not answer at all', () async {
    storageAnswers((call) async {
      if (call.method == 'read') throw PlatformException(code: 'x');
      throw PlatformException(code: 'x');
    });
    final client = ApiClient();
    final server = _Server();
    client.dio.httpClientAdapter = server;

    final response = await client.get('/properties').timeout(const Duration(seconds: 2));
    expect(response.data, {'ok': true});
  });

  test('the saved sign-in is sent when it can be read', () async {
    storageAnswers((call) async => call.method == 'read' ? 'token-1' : null);
    final client = ApiClient();
    final server = _Server();
    client.dio.httpClientAdapter = server;

    await client.get('/properties').timeout(const Duration(seconds: 2));
    expect(server.asked.single.headers['Authorization'], 'Bearer token-1');
  });
}

/// Every user of the locked storage takes the one definition, and Android never backs it up.
void secureStorageRules() {
  test('no screen or service builds its own locked storage', () {
    final own = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('core/storage/secure_storage.dart'))
        .where((f) => RegExp(r'FlutterSecureStorage\(').hasMatch(f.readAsStringSync()))
        .map((f) => f.path)
        .toList();
    expect(own, isEmpty);
  });

  test('the locked storage is kept out of Android backups', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:fullBackupContent="@xml/backup_rules"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    for (final f in ['backup_rules.xml', 'data_extraction_rules.xml']) {
      final rules = File('android/app/src/main/res/xml/$f').readAsStringSync();
      expect(rules, contains('path="FlutterSecureStorage.xml"'), reason: f);
      expect(rules, contains('path="FlutterSecureKeyStorage.xml"'), reason: f);
    }
  });
}
