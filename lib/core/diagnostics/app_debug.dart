import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/i18n.dart';
import '../network/api_config.dart';
import '../update/app_update.dart';
import '../utils/server_time.dart';

/// The app's debugging, for testing builds only (the owner, 2026-12-23).
///
/// An admin switches it on under Settings in the admin portal. While it is on, the app sends what
/// failed on the phone (a request that got no answer or a bad one, an error in the app itself) to
/// the server in batches, and the admin reads it there. Nothing is asked of the person holding
/// the phone.
///
/// It is compiled in with `--dart-define=APP_DEBUG=true`, which Codemagic passes for the testing
/// builds and not for production (`codemagic.yaml`). In a production build [AppDebug.record]
/// does nothing and nothing is ever sent.
///
/// What is kept is the address asked and what came back: never a header, never what was typed
/// or sent, and of an address only its path and the names of its parameters.
const appDebugBuilt = bool.fromEnvironment('APP_DEBUG');

/// One thing that went wrong.
class AppFailure {
  final DateTime occurredAt;

  /// REQUEST for a call to the server, APP for an error in the app itself.
  final String kind;
  final String? method;
  final String? path;
  final int? status;
  final int? durationMs;
  final String? message;
  final String? detail;

  const AppFailure({
    required this.occurredAt,
    required this.kind,
    this.method,
    this.path,
    this.status,
    this.durationMs,
    this.message,
    this.detail,
  });

  /// A call to the server that failed. [startedAt] is when it was sent, when known.
  factory AppFailure.request(DioException e, {DateTime? now, DateTime? startedAt}) {
    final at = now ?? DateTime.now();
    final uri = e.requestOptions.uri;
    final names = uri.queryParameters.keys.join('&');
    final body = e.response?.data;
    return AppFailure(
      occurredAt: at,
      kind: 'REQUEST',
      method: e.requestOptions.method,
      path: names.isEmpty ? uri.path : '${uri.path}?$names',
      status: e.response?.statusCode,
      durationMs: startedAt == null ? null : at.difference(startedAt).inMilliseconds,
      message: _cut(_said(e, body), 500),
      detail: body == null ? null : _cut(body is String ? body : jsonEncode(_plain(body)), 1500),
    );
  }

  /// An error nothing in the app caught.
  factory AppFailure.app(Object error, StackTrace? stack, {DateTime? now}) => AppFailure(
        occurredAt: now ?? DateTime.now(),
        kind: 'APP',
        message: _cut(error.toString(), 500),
        detail: stack == null ? null : _cut(stack.toString(), 4000),
      );

  Map<String, dynamic> toJson() => {
        'occurredAt': sendTime(occurredAt),
        'kind': kind,
        if (method != null) 'method': method,
        if (path != null) 'path': path,
        if (status != null) 'status': status,
        if (durationMs != null) 'durationMs': durationMs,
        if (message != null) 'message': message,
        if (detail != null) 'detail': detail,
      };

  static AppFailure? fromJson(dynamic json) {
    if (json is! Map) return null;
    final at = serverTime(json['occurredAt']);
    if (at == null) return null;
    return AppFailure(
      occurredAt: at,
      kind: json['kind']?.toString() ?? 'REQUEST',
      method: json['method']?.toString(),
      path: json['path']?.toString(),
      status: (json['status'] as num?)?.toInt(),
      durationMs: (json['durationMs'] as num?)?.toInt(),
      message: json['message']?.toString(),
      detail: json['detail']?.toString(),
    );
  }

  /// What went wrong, in a line: the server's own words when it gave any, else what the
  /// connection reported. (Dio's own text for a refused request is a paragraph that says nothing.)
  static String _said(DioException e, Object? body) {
    if (e.type == DioExceptionType.badResponse) {
      final words = body is Map ? (body['message'] ?? body['error']) : null;
      return words == null ? 'The server answered ${e.response?.statusCode}' : words.toString();
    }
    return '${e.type.name}: ${e.error ?? e.message ?? ''}'.trim();
  }

  static String _cut(String text, int max) => text.length <= max ? text : text.substring(0, max);

  static Object? _plain(Object? value) {
    try {
      jsonEncode(value);
      return value;
    } catch (_) {
      return value.toString();
    }
  }
}

/// What the collector keeps on the phone between starts: the failures not sent yet, whether
/// debugging was on when last heard, and this install's random name.
class AppDebugStore {
  static const _failuresKey = 'app_debug_failures';
  static const _onKey = 'app_debug_on';
  static const _installKey = 'app_debug_install';

  Future<List<AppFailure>> failures() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_failuresKey);
      final list = raw == null ? null : jsonDecode(raw);
      return list is List ? list.map(AppFailure.fromJson).whereType<AppFailure>().toList() : [];
    } catch (_) {
      return [];
    }
  }

  Future<void> saveFailures(List<AppFailure> failures) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (failures.isEmpty) {
        await prefs.remove(_failuresKey);
      } else {
        await prefs.setString(_failuresKey, jsonEncode([for (final f in failures) f.toJson()]));
      }
    } catch (_) {}
  }

  Future<bool> on() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_onKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveOn(bool on) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_onKey, on);
    } catch (_) {}
  }

  /// A random name for this install, so an admin can read one phone's failures together. It
  /// says nothing about the phone or the person.
  Future<String> installId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final known = prefs.getString(_installKey);
      if (known != null && known.isNotEmpty) return known;
      final random = Random.secure();
      final made = [for (var i = 0; i < 8; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
      await prefs.setString(_installKey, made);
      return made;
    } catch (_) {
      return 'unknown';
    }
  }
}

/// How the collector talks to the server. Its own connection, so that a failure to send is never
/// itself collected.
class AppDebugServer {
  final Dio _dio;

  AppDebugServer([Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ));

  /// Whether an admin has debugging switched on; null when the server cannot be asked.
  Future<bool?> isOn() async {
    try {
      final data = (await _dio.get('/public/display-settings')).data;
      return data is Map ? data['appDebug'] == true : null;
    } catch (_) {
      return null;
    }
  }

  /// Sends one batch. True or false is the server's word on whether debugging is on; null means
  /// the batch did not arrive and is to be sent again.
  Future<bool?> send(Map<String, dynamic> batch) async {
    try {
      final data = (await _dio.post('/public/app-failures', data: batch)).data;
      return data is Map ? data['on'] == true : null;
    } catch (_) {
      return null;
    }
  }
}

/// Collects what fails and sends it in batches while an admin has debugging switched on.
class AppDebug {
  /// At most this many failures wait on the phone; the oldest go first.
  static const keep = 200;

  /// A batch goes when this many wait, without waiting for the clock.
  static const batchSize = 20;

  /// One batch is never larger than this (the server takes 100).
  static const largestBatch = 50;

  /// Failures older than this are not worth sending.
  static const maxAge = Duration(days: 3);

  /// How often the switch is read again and what waits is sent.
  static const every = Duration(seconds: 60);

  /// The app's one collector. Null in a production build and in tests that do not make one.
  static AppDebug? instance;

  final AppDebugStore _store;
  final AppDebugServer _server;
  final Future<Map<String, dynamic>> Function() _phone;
  final DateTime Function() _now;

  final List<AppFailure> _waiting = [];
  bool _on = false;
  bool _sending = false;
  Timer? _timer;

  AppDebug({
    AppDebugStore? store,
    AppDebugServer? server,
    Future<Map<String, dynamic>> Function()? phone,
    DateTime Function()? now,
  })  : _store = store ?? AppDebugStore(),
        _server = server ?? AppDebugServer(),
        _phone = phone ?? describePhone,
        _now = now ?? DateTime.now;

  bool get on => _on;
  int get waiting => _waiting.length;

  /// Called once from `main()`. Does nothing in a build without debugging.
  static Future<void> start({bool built = appDebugBuilt}) async {
    if (!built || instance != null) return;
    final debug = AppDebug();
    instance = debug;
    await debug.load();
    debug._timer = Timer.periodic(every, (_) => debug.tick());
    unawaited(debug.tick());
  }

  /// Reads what the phone kept from the last time the app ran.
  Future<void> load() async {
    _on = await _store.on();
    _waiting
      ..clear()
      ..addAll(await _store.failures());
    _dropOld();
  }

  /// Notes a failure. It is kept on the phone whether or not debugging is on, so that what went
  /// wrong before an admin switched it on is there to send; it leaves the phone only while on.
  void record(AppFailure failure) {
    _waiting.add(failure);
    _dropOld();
    unawaited(_store.saveFailures(List.of(_waiting)));
    if (_on && _waiting.length >= batchSize) unawaited(flush());
  }

  /// What the server said about the switch (it comes with the display settings).
  Future<void> heard(bool on) async {
    if (on == _on) return;
    _on = on;
    await _store.saveOn(on);
    if (on) await flush();
  }

  /// Reads the switch again and sends what waits.
  Future<void> tick() async {
    final on = await _server.isOn();
    if (on != null) await heard(on);
    await flush();
  }

  /// Sends what waits, a batch at a time, while debugging is on.
  Future<void> flush() async {
    if (!_on || _sending) return;
    _sending = true;
    try {
      _dropOld();
      while (_on && _waiting.isNotEmpty) {
        final batch = _waiting.take(largestBatch).toList();
        final answer = await _server.send({...await _phone(), 'failures': [for (final f in batch) f.toJson()]});
        if (answer == null) break; // not delivered: it waits for the next turn
        _waiting.removeWhere(batch.contains);
        await _store.saveFailures(List.of(_waiting));
        if (!answer) {
          // Switched off since we last heard: the server kept nothing, and we stop sending.
          _on = false;
          await _store.saveOn(false);
        }
      }
    } finally {
      _sending = false;
    }
  }

  void stop() => _timer?.cancel();

  void _dropOld() {
    final oldest = _now().subtract(maxAge);
    _waiting.removeWhere((f) => f.occurredAt.isBefore(oldest));
    if (_waiting.length > keep) _waiting.removeRange(0, _waiting.length - keep);
  }

  /// Which app and which system this is; nothing about the person.
  static Future<Map<String, dynamic>> describePhone() async {
    String? version;
    String? build;
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      build = '${AppUpdateChecker.installedBuild(int.tryParse(info.buildNumber) ?? 0)}';
    } catch (_) {}
    String? platform;
    String? system;
    try {
      platform = Platform.operatingSystem;
      system = Platform.operatingSystemVersion;
    } catch (_) {}
    return {
      if (version != null) 'appVersion': version,
      if (build != null) 'appBuild': build,
      if (platform != null) 'platform': platform,
      if (system != null) 'osVersion': system,
      'language': currentLanguage,
      'installId': await AppDebugStore().installId(),
    };
  }
}

/// Catches what nothing in the app caught, keeping whatever was already listening.
void collectUncaughtErrors() {
  if (AppDebug.instance == null) return;
  final shown = FlutterError.onError;
  FlutterError.onError = (details) {
    AppDebug.instance?.record(AppFailure.app(details.exception, details.stack));
    shown?.call(details);
  };
  final before = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    AppDebug.instance?.record(AppFailure.app(error, stack));
    return before?.call(error, stack) ?? false;
  };
}
