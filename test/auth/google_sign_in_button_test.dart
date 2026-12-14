import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/auth_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/google_auth_gateway.dart';
import 'package:housing_platform_mobile/features/auth/widgets/google_sign_in_button.dart';

class _Gateway extends GoogleAuthGateway {
  final bool available;
  final String? token;
  _Gateway({this.available = true, this.token = 'id-token'});
  @override
  bool get isAvailable => available;
  @override
  Future<String?> obtainIdToken() async => token;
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

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<List<AuthResponse>> _pump(WidgetTester tester, _Gateway gateway, _Auth auth) async {
  final signedIn = <AuthResponse>[];
  await tester.pumpWidget(ProviderScope(
    overrides: [
      googleAuthGatewayProvider.overrideWithValue(gateway),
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

  testWidgets('renders nothing where Google sign-in is not available', (tester) async {
    await _pump(tester, _Gateway(available: false), _Auth());
    expect(find.byKey(const Key('google-button')), findsNothing);
    expect(find.text('OR'), findsNothing);
  });
}
