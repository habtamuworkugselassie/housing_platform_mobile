import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/diagnostics/app_debug.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The server as the collector sees it: what it says about the switch, and what it was sent.
class _Server extends AppDebugServer {
  bool? switchedOn;

  /// What `send` answers: true or false is the server's word, null a batch that did not arrive.
  bool? answer;
  final batches = <Map<String, dynamic>>[];

  _Server({this.switchedOn, this.answer = true});

  @override
  Future<bool?> isOn() async => switchedOn;

  @override
  Future<bool?> send(Map<String, dynamic> batch) async {
    if (answer != null) batches.add(batch);
    return answer;
  }
}

/// Answers every request of the app with one status.
class _Answering implements HttpClientAdapter {
  final int status;
  final Object body;
  _Answering(this.status, this.body);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

AppFailure _failure(int n, {DateTime? at}) => AppFailure(
      occurredAt: at ?? DateTime.utc(2026, 12, 23, 12, 0, n % 60),
      kind: 'REQUEST',
      method: 'GET',
      path: '/properties/$n',
      status: 502,
    );

Future<Map<String, dynamic>> _phone() async => {'appVersion': '1.3.0-alpha.57', 'appBuild': '57', 'installId': 'abc'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 23, 13);

  AppDebug collector(_Server server) => AppDebug(server: server, phone: _phone, now: () => now);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppDebug.instance = null;
  });

  tearDown(() => AppDebug.instance = null);

  test('a production build has no collector and notes nothing', () async {
    await AppDebug.start(built: false);
    expect(AppDebug.instance, isNull);
    // The build flag is off unless Codemagic passes it.
    expect(appDebugBuilt, isFalse);
  });

  test('while debugging is off, failures wait on the phone and nothing is sent', () async {
    final server = _Server(switchedOn: false);
    final debug = collector(server);
    await debug.load();

    for (var i = 0; i < 30; i++) {
      debug.record(_failure(i));
    }
    await debug.tick();

    expect(server.batches, isEmpty);
    expect(debug.waiting, 30);
    // They are still there after the app is closed and opened.
    final again = collector(server);
    await Future<void>.delayed(Duration.zero);
    await again.load();
    expect(again.waiting, 30);
  });

  test('when an admin switches it on, what waits is sent in batches with which app it is', () async {
    final server = _Server(switchedOn: false);
    final debug = collector(server);
    await debug.load();
    for (var i = 0; i < 120; i++) {
      debug.record(_failure(i));
    }

    server.switchedOn = true;
    await debug.tick();

    expect(server.batches.map((b) => (b['failures'] as List).length), [50, 50, 20]);
    expect(server.batches.first['appVersion'], '1.3.0-alpha.57');
    expect(server.batches.first['installId'], 'abc');
    expect((server.batches.first['failures'] as List).first['path'], '/properties/0');
    expect(debug.waiting, 0);
  });

  test('while on, a batch goes as soon as enough failures wait', () async {
    final server = _Server(switchedOn: true);
    final debug = collector(server);
    await debug.load();
    await debug.heard(true);

    for (var i = 0; i < AppDebug.batchSize - 1; i++) {
      debug.record(_failure(i));
    }
    await Future<void>.delayed(Duration.zero);
    expect(server.batches, isEmpty);

    debug.record(_failure(99));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(server.batches.single['failures'], hasLength(AppDebug.batchSize));
  });

  test('a batch that does not arrive is kept and sent the next time', () async {
    final server = _Server(switchedOn: true, answer: null);
    final debug = collector(server);
    await debug.load();
    debug.record(_failure(1));
    await debug.tick();
    expect(debug.waiting, 1);

    server.answer = true;
    await debug.tick();
    expect(server.batches.single['failures'], hasLength(1));
    expect(debug.waiting, 0);
  });

  test('when the server says debugging is off, sending stops', () async {
    final server = _Server(switchedOn: null, answer: false);
    final debug = collector(server);
    await debug.load();
    for (var i = 0; i < 70; i++) {
      debug.record(_failure(i));
    }
    // The phone last heard "on"; the admin has switched it off since.
    await debug.heard(true);

    expect(debug.on, isFalse);
    // One batch found out; the rest stay on the phone.
    expect(server.batches, hasLength(1));
    expect(debug.waiting, 20);
  });

  test('only the newest failures are kept, and none older than three days', () async {
    final debug = collector(_Server(switchedOn: false));
    await debug.load();
    debug.record(_failure(0, at: now.subtract(const Duration(days: 4))));
    expect(debug.waiting, 0);

    for (var i = 0; i < AppDebug.keep + 25; i++) {
      debug.record(_failure(i, at: now.subtract(const Duration(minutes: 1))));
    }
    expect(debug.waiting, AppDebug.keep);
  });

  test('a request notes its address and answer, never a value typed into it', () {
    final options = RequestOptions(path: '/properties/search', baseUrl: 'https://example.test/api/v1', queryParameters: {
      'title': 'a house near my mother',
      'limit': 50,
    });
    final failure = AppFailure.request(
      DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: options, statusCode: 500, data: {'message': 'Boom'}),
      ),
      now: now,
      startedAt: now.subtract(const Duration(milliseconds: 830)),
    );
    final sent = jsonEncode(failure.toJson());

    expect(failure.path, '/api/v1/properties/search?title&limit');
    expect(failure.status, 500);
    expect(failure.durationMs, 830);
    expect(sent, contains('Boom'));
    expect(sent, isNot(contains('mother')));
  });

  test('the message is the server\'s own words, and "not found" where that is an ordinary answer is not noted', () async {
    final options = RequestOptions(path: '/users/me/profile-image', baseUrl: 'https://example.test/api/v1', method: 'POST');
    final refused = AppFailure.request(DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      message: 'This exception was thrown because the response has a status code of 400 and ...',
      response: Response(requestOptions: options, statusCode: 400, data: {'message': 'Profile image must be a JPG, PNG, GIF or WebP image.'}),
    ));
    expect(refused.message, 'Profile image must be a JPG, PNG, GIF or WebP image.');

    final debug = collector(_Server(switchedOn: false));
    await debug.load();
    AppDebug.instance = debug;
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final client = ApiClient();
    client.dio.httpClientAdapter = _Answering(404, {'message': 'No organization'});

    // A person with no company asks for theirs: an answer, not a failure.
    await expectLater(client.get('/organizations/mine', absentOk: true), throwsA(anything));
    expect(debug.waiting, 0);
    // Anywhere else a 404 is noted.
    await expectLater(client.get('/properties/unknown'), throwsA(anything));
    expect(debug.waiting, 1);
  });

  test('the app notes a request the server refused, as the server gave it', () async {
    final server = _Server(switchedOn: false);
    final debug = collector(server);
    await debug.load();
    AppDebug.instance = debug;
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    final client = ApiClient();
    client.dio.httpClientAdapter = _Answering(503, {'message': 'Down for a moment'});
    await expectLater(client.get('/properties', queryParameters: {'page': 0}), throwsA(anything));

    expect(debug.waiting, 1);
    server.switchedOn = true;
    await debug.tick();
    final noted = (server.batches.single['failures'] as List).single as Map;
    expect(noted['method'], 'GET');
    expect(noted['path'], '/api/v1/properties?page');
    expect(noted['status'], 503);
    expect(noted['detail'], contains('Down for a moment'));
  });
}
