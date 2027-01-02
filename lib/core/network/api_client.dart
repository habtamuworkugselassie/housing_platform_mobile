import '../i18n/i18n.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import '../diagnostics/app_debug.dart';
import '../storage/secure_storage.dart';
import 'api_config.dart';
import 'api_exceptions.dart';

/// Asks the server for typed content in the reader's language.
const contentLanguageHeader = 'X-Content-Language';

class ApiClient {
  /// Use shared config so release builds can point to Droplet via --dart-define=API_BASE_URL=...
  static String get baseUrl => ApiConfig.baseUrl;
  static String get baseOrigin => ApiConfig.baseOrigin;

  late final Dio _dio;

  /// Where a request keeps the moment it was sent.
  static const _sentAt = 'sent_at';

  /// Marks a request for which "not found" is an ordinary answer.
  static const _absentOk = 'absent_ok';

  /// The connection itself, for a test to answer in the server's place.
  @visibleForTesting
  Dio get dio => _dio;
  final FlutterSecureStorage _storage;

  /// Bumped when the session can no longer be refreshed (tokens were cleared).
  /// AuthNotifier listens and drops to signed-out, so the UI stops looking logged in.
  static final ValueNotifier<int> sessionExpired = ValueNotifier<int>(0);

  /// The refresh in progress, shared by every request that hits 401 meanwhile. With
  /// refresh-token rotation, two parallel refreshes would make the second one fail and
  /// log the user out for no reason.
  Future<bool>? _refreshInFlight;

  ApiClient({FlutterSecureStorage? storage})
      : _storage = storage ?? appSecureStorage {
    
    // Log the base URL on initialization
    debugPrint('ApiClient initialized with Base URL: ${ApiConfig.baseUrl}');

    _dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));

    _setupInterceptors();
  }

  void _setupInterceptors() {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        // The saved sign-in goes with the request. A storage that cannot be read means signed
        // out: the request is still sent (a handler that is never called waits for ever).
        options.extra[_sentAt] = DateTime.now();
        final token = await readSecure(_storage, 'access_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        return handler.next(options);
      },
      onResponse: (response, handler) {
        return handler.next(response);
      },
      onError: (DioException e, handler) async {
        if (e.response?.statusCode == 401 && _isTokenExpiredError(e)) {
          // Attempt to refresh token
          final isRefreshed = await _refreshToken();
          if (isRefreshed) {
            try {
              // Retry the original request
              final cloneReq = await _retry(e.requestOptions);
              return handler.resolve(cloneReq);
            } on DioException catch (retryError) {
              _note(retryError);
              return handler.next(_handleError(retryError));
            }
          } else {
            // Failed to refresh token, log out
            _note(e);
            await clearSecure(_storage);
            sessionExpired.value++;
            return handler.next(DioException(
              requestOptions: e.requestOptions,
              error: const UnauthorizedException('Session expired. Please log in again.'),
            ));
          }
        }
        _note(e);
        return handler.next(_handleError(e));
      },
    ));

    // Always add LogInterceptor for debugging purposes, even in release if needed for investigation
    // Or keep it restricted to debug mode but ensure we log critical info
    if (kDebugMode) {
      _dio.interceptors.add(LogInterceptor(
        requestBody: true,
        responseBody: true,
        logPrint: (obj) => debugPrint(obj.toString()),
      ));
    } else {
       // In release mode, maybe log only errors or basic request info
       _dio.interceptors.add(InterceptorsWrapper(
         onError: (e, handler) {
           debugPrint('DioError: ${e.message} | Path: ${e.requestOptions.path}');
           return handler.next(e);
         }
       ));
    }
  }

  /// Testing builds note what failed, for the app's debugging (`core/diagnostics/app_debug.dart`):
  /// the error as the server gave it, before it is reworded for the screen. A request that
  /// succeeds once the sign-in is renewed is not a failure. Nothing is noted in a production build.
  void _note(DioException e) {
    if (e.type == DioExceptionType.cancel) return;
    if (e.response?.statusCode == 404 && e.requestOptions.extra[_absentOk] == true) return;
    final sent = e.requestOptions.extra[_sentAt];
    AppDebug.instance?.record(AppFailure.request(e, startedAt: sent is DateTime ? sent : null));
  }

  bool _isTokenExpiredError(DioException e) {
    // Customize logic based on your backend response if needed
    // Typically, receiving a 401 is treated as token expiration for guarded endpoints.
    final path = e.requestOptions.path;
    if (path.contains('/auth/login') || path.contains('/auth/refresh')) {
      return false; // Don't try to refresh if the refresh or login itself failed with 401
    }
    return true;
  }

  Future<bool> _refreshToken() {
    return _refreshInFlight ??= _doRefreshToken().whenComplete(() => _refreshInFlight = null);
  }

  Future<bool> _doRefreshToken() async {
    try {
      final refreshToken = await readSecure(_storage, 'refresh_token');
      if (refreshToken == null) return false;

      final response = await Dio(BaseOptions(baseUrl: ApiConfig.baseUrl)).post(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );

      if (response.statusCode == 200) {
        final newAccessToken = response.data['accessToken'];
        final newRefreshToken = response.data['refreshToken'];
        
        if (newAccessToken != null) {
          await _storage.write(key: 'access_token', value: newAccessToken);
          if (newRefreshToken != null) {
             await _storage.write(key: 'refresh_token', value: newRefreshToken);
          }
          return true;
        }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<Response<dynamic>> _retry(RequestOptions requestOptions) async {
    final options = Options(
      method: requestOptions.method,
      headers: requestOptions.headers,
    );
    // A FormData body is a one-shot stream: Dio refuses to send the same instance twice.
    final data = requestOptions.data is FormData
        ? (requestOptions.data as FormData).clone()
        : requestOptions.data;
    return _dio.request<dynamic>(
      requestOptions.path,
      data: data,
      queryParameters: requestOptions.queryParameters,
      options: options,
    );
  }

  DioException _handleError(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return DioException(
        requestOptions: e.requestOptions,
        error: NetworkException('Please check your internet connection. (Base URL: ${ApiConfig.baseUrl})'),
      );
    }
    
    if (e.response != null) {
      final statusCode = e.response!.statusCode;
      final data = e.response!.data;
      String message = 'An error occurred';

      if (data is Map<String, dynamic> && data.containsKey('message')) {
        message = data['message'].toString();
      }

      switch (statusCode) {
        case 400:
          return DioException(
            requestOptions: e.requestOptions,
            error: ValidationException(message, errors: data is Map<String, dynamic> ? data : null),
          );
        case 401:
          return DioException(
            requestOptions: e.requestOptions,
            error: const UnauthorizedException('Invalid credentials or session expired.'),
          );
        case 403:
          return DioException(
            requestOptions: e.requestOptions,
            error: ServerException('Access denied: $message'),
          );
        case 404:
          return DioException(
            requestOptions: e.requestOptions,
            error: NotFoundException(message),
          );
        case 409:
          // A conflict carries what it clashed with (e.g. the reservation already on file).
          return DioException(
            requestOptions: e.requestOptions,
            error: ConflictException(message, details: data is Map && data['details'] is Map ? Map<String, dynamic>.from(data['details'] as Map) : null),
          );
        case 500:
        default:
          return DioException(
            requestOptions: e.requestOptions,
            error: ServerException(message),
          );
      }
    }

    return e;
  }

  // HTTP Methods wrappers
  /// [absentOk]: "not found" is an ordinary answer to this question (a person with no company
  /// asked for theirs), so it is not noted as a failure for the app's debugging.
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters, bool absentOk = false}) async {
    try {
      return await _dio.get(path, queryParameters: queryParameters, options: absentOk ? Options(extra: {_absentOk: true}) : null);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  /// A read of what the public screens show (properties, listings, companies). People type that
  /// in English; in Amharic the server returns its translation of titles, descriptions and
  /// addresses instead ([contentLanguageHeader]). Never used by the workspace: a form there must
  /// show, and save back, the English that is stored.
  Future<Response> getContent(String path, {Map<String, dynamic>? queryParameters}) async {
    if (currentLanguage != AppLanguage.amharic) return get(path, queryParameters: queryParameters);
    try {
      return await _dio.get(
        path,
        queryParameters: queryParameters,
        options: Options(headers: {contentLanguageHeader: AppLanguage.amharic}),
      );
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  Future<Response> post(String path, {dynamic data, Map<String, dynamic>? queryParameters}) async {
    try {
      return await _dio.post(path, data: data, queryParameters: queryParameters);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  // Needed for file uploads
  Future<Response> postForm(String path, {required FormData data}) async {
     try {
      return await _dio.post(path, data: data);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  /// Downloads a file that needs the signed-in user's token (private documents, receipts).
  Future<List<int>> getBytes(String path) async {
    try {
      final response = await _dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      return response.data ?? const [];
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  /// Streams a file that needs the signed-in user's token straight to [savePath], so a large
  /// document is never held whole in memory.
  Future<void> downloadTo(String path, String savePath) async {
    try {
      await _dio.download(path, savePath);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  Future<Response> put(String path, {dynamic data}) async {
    try {
      return await _dio.put(path, data: data);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  Future<Response> patch(String path, {dynamic data}) async {
    try {
      return await _dio.patch(path, data: data);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }

  Future<Response> delete(String path) async {
    try {
      return await _dio.delete(path);
    } on DioException catch (e) {
      throw e.error ?? e;
    }
  }
}
