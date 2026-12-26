import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:housing_platform_mobile/core/diagnostics/app_debug.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:housing_platform_mobile/core/models/auth_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/apple_auth_gateway.dart';
import 'package:housing_platform_mobile/core/services/google_auth_gateway.dart';
import 'package:housing_platform_mobile/features/auth/widgets/google_sign_in_button.dart';

class _Gateway extends GoogleAuthGateway {
  final bool available;
  final String? token;
  final Object? refused;
  _Gateway({this.available = true, this.token = 'id-token', this.refused});
  @override
  bool get isAvailable => available;
  @override
  Future<String?> obtainIdToken() async {
    if (refused != null) throw refused!;
    return token;
  }
}

class _Quiet extends AppDebugServer {
  @override
  Future<bool?> isOn() async => true;
  @override
  Future<bool?> send(Map<String, dynamic> batch) async => null;
}

class _Apple extends AppleAuthGateway {
  final bool available;
  final AppleCredential? credential;
  _Apple({this.available = false, this.credential = const AppleCredential(identityToken: 'apple-token', authorizationCode: 'code', givenName: 'Selam')});
  @override
  bool get isAvailable => available;
  @override
  Future<AppleCredential?> obtainCredential() async => credential;
}

class _Auth implements AuthService {
  final Object? failure;
  String? received;
  _Auth({this.failure});
  @override
  Future<bool> isAuthenticated() async => false;
  @override
  Future<AuthResponse> loginWithGoogle(String idToken) async {
    received = idToken;
    if (failure != null) throw failure!;
    return const AuthResponse(
      accessToken: 'a',
      tokenType: 'Bearer',
      expiresIn: 3600,
      refreshToken: 'r',
      userId: '1',
      email: 'buyer@example.com',
      firstName: 'Abebe',
      lastName: 'Kebede',
      roles: ['BUYER'],
      scopes: [],
    );
  }

  AppleCredential? apple;
  @override
  Future<AuthResponse> loginWithApple(AppleCredential credential) async {
    apple = credential;
    if (failure != null) throw failure!;
    return loginWithGoogle('via-apple');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<List<AuthResponse>> _pump(WidgetTester tester, _Gateway gateway, _Auth auth, [_Apple? apple]) async {
  final signedIn = <AuthResponse>[];
  await tester.pumpWidget(ProviderScope(
    overrides: [
      googleAuthGatewayProvider.overrideWithValue(gateway),
      appleAuthGatewayProvider.overrideWithValue(apple ?? _Apple()),
      authServiceProvider.overrideWithValue(auth),
    ],
    child: MaterialApp(home: Scaffold(body: GoogleSignInButton(onSignedIn: signedIn.add))),
  ));
  await tester.pump();
  return signedIn;
}

void main() {
  testWidgets('signs in with the Google ID token', (tester) async {
    final auth = _Auth();
    final signedIn = await _pump(tester, _Gateway(), auth);
    await tester.tap(find.byKey(const Key('google-button')));
    await tester.pumpAndSettle();
    expect(auth.received, 'id-token');
    expect(signedIn.single.email, 'buyer@example.com');
    expect(find.byKey(const Key('google-error')), findsNothing);
  });

  testWidgets('a dismissed account picker is not an error', (tester) async {
    final auth = _Auth();
    final signedIn = await _pump(tester, _Gateway(token: null), auth);
    await tester.tap(find.byKey(const Key('google-button')));
    await tester.pumpAndSettle();
    expect(auth.received, isNull);
    expect(signedIn, isEmpty);
    expect(find.byKey(const Key('google-error')), findsNothing);
  });

  testWidgets('shows the failure under the button', (tester) async {
    final signedIn = await _pump(tester, _Gateway(), _Auth(failure: const ApiException('This account is disabled.')));
    await tester.tap(find.byKey(const Key('google-button')));
    await tester.pumpAndSettle();
    expect(signedIn, isEmpty);
    expect(find.text('This account is disabled.'), findsOneWidget);
  });

  testWidgets('what the phone itself refused is noted for the app\'s debugging', (tester) async {
    // Google refuses a build signed with a key it does not know before any request is made.
    SharedPreferences.setMockInitialValues({});
    // What this copy was installed as: the two things Google matches against an Android client.
    PackageInfo.setMockInitialValues(
        appName: 'Ethio Build Connect', packageName: 'com.ethiobuildconnect.app', version: '1.3.0', buildNumber: '52', buildSignature: 'B36EE079', installerStore: null);
    final debug = AppDebug(server: _Quiet(), phone: () async => {});
    await debug.load();
    await debug.heard(true);
    AppDebug.instance = debug;
    addTearDown(() => AppDebug.instance = null);

    await _pump(tester, _Gateway(refused: PlatformException(code: 'sign_in_failed', message: 'ApiException: 10')), _Auth());
    await tester.tap(find.byKey(const Key('google-button')));
    await tester.pumpAndSettle();

    expect(find.text('Google sign-in did not complete. Please try again.'), findsOneWidget);
    expect(debug.waiting, 1);
  });

  testWidgets('renders nothing where Google sign-in is not available', (tester) async {
    await _pump(tester, _Gateway(available: false), _Auth());
    expect(find.byKey(const Key('google-button')), findsNothing);
    expect(find.text('OR'), findsNothing);
  });

  testWidgets('on iPhone, Apple comes first and signs in with the Apple credential', (tester) async {
    final auth = _Auth();
    final signedIn = await _pump(tester, _Gateway(), auth, _Apple(available: true));
    final apple = tester.getTopLeft(find.byKey(const Key('apple-button')));
    final google = tester.getTopLeft(find.byKey(const Key('google-button')));
    expect(apple.dy, lessThan(google.dy));
    // As large as the Google button: Apple asks for equal prominence.
    expect(tester.getSize(find.byKey(const Key('apple-button'))).height,
        greaterThanOrEqualTo(tester.getSize(find.byKey(const Key('google-button'))).height));
    await tester.tap(find.byKey(const Key('apple-button')));
    await tester.pumpAndSettle();
    expect(auth.apple?.identityToken, 'apple-token');
    expect(auth.apple?.toJson(), {'identityToken': 'apple-token', 'authorizationCode': 'code', 'givenName': 'Selam'});
    expect(signedIn.single.email, 'buyer@example.com');
  });

  testWidgets('a dismissed Apple sheet is not an error, and Apple stands alone without Google', (tester) async {
    final auth = _Auth();
    final signedIn = await _pump(tester, _Gateway(available: false), auth, _Apple(available: true, credential: null));
    expect(find.byKey(const Key('google-button')), findsNothing);
    expect(find.text('OR'), findsOneWidget);
    await tester.tap(find.byKey(const Key('apple-button')));
    await tester.pumpAndSettle();
    expect(auth.apple, isNull);
    expect(signedIn, isEmpty);
    expect(find.byKey(const Key('google-error')), findsNothing);
  });

  testWidgets('no Apple button off iPhone', (tester) async {
    await _pump(tester, _Gateway(), _Auth());
    expect(find.byKey(const Key('apple-button')), findsNothing);
  });
}
