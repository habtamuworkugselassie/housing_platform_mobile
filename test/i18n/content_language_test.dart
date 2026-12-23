import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/services/property_workspace_service.dart';

/// Records plain reads; a read that asks for Amharic content does not go through here.
class _PlainReads extends ApiClient {
  final paths = <String>[];

  @override
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters, bool absentOk = false}) async {
    paths.add(path);
    return Response(requestOptions: RequestOptions(path: path), data: const [], statusCode: 200);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => setActiveTranslations(AppLanguage.english, const {}));

  test('in English a public read is an ordinary read', () async {
    final api = _PlainReads();
    await api.getContent('/properties');
    expect(api.paths, ['/properties']);
  });

  test('the workspace reads what is stored, also in Amharic: its forms save it back', () async {
    setActiveTranslations(AppLanguage.amharic, const {'Save': 'አስቀምጥ'});
    final api = _PlainReads();
    await PropertyWorkspaceService(api).myProperties();
    expect(api.paths, isNotEmpty);
  });
}
