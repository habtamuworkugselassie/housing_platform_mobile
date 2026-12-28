import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/auth_model.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/features/auth/screens/onboarding_role_screen.dart';

AuthResponse _resp(List<String> roles) => AuthResponse(
      accessToken: 'a', tokenType: 'Bearer', expiresIn: 3600, refreshToken: 'r',
      userId: '1', email: 'x@example.com', firstName: 'Abebe', lastName: 'Kebede', roles: roles, scopes: const []);

class _Auth implements AuthService {
  String? chosenRole;
  String? chosenOrg;
  @override
  Future<bool> isAuthenticated() async => false;
  @override
  Future<AuthResponse> chooseRole(String role, {String? organizationId}) async {
    chosenRole = role;
    chosenOrg = organizationId;
    return _resp([role]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _open(WidgetTester tester, _Auth auth) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [authServiceProvider.overrideWithValue(auth)],
    child: MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const OnboardingRoleScreen())),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

void main() {
  // A company role opens the website for the company step; stub the launcher so the flow completes.
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (call) async {
      if (call.method == 'canLaunch') return true;
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), null);
  });

  testWidgets('offers the four workspace roles', (tester) async {
    await _open(tester, _Auth());
    for (final r in ['BUYER', 'REALTOR', 'BANKER', 'SUPPLIER']) {
      expect(find.byKey(Key('role-$r')), findsOneWidget);
    }
  });

  testWidgets('a buyer continues with no role change and leaves the step', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await tester.tap(find.byKey(const Key('role-BUYER')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('onboarding-continue')));
    await tester.tap(find.byKey(const Key('onboarding-continue')));
    await tester.pumpAndSettle();
    expect(auth.chosenRole, isNull);
    expect(find.byType(OnboardingRoleScreen), findsNothing);
  });

  testWidgets('a company role is set on the account', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await tester.tap(find.byKey(const Key('role-REALTOR')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('onboarding-continue')));
    await tester.tap(find.byKey(const Key('onboarding-continue')));
    await tester.pumpAndSettle();
    expect(auth.chosenRole, 'REALTOR');
  });

  testWidgets('asks for a role before continuing', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await tester.ensureVisible(find.byKey(const Key('onboarding-continue')));
    await tester.tap(find.byKey(const Key('onboarding-continue')));
    await tester.pump();
    expect(auth.chosenRole, isNull);
    expect(find.text('Please choose how you will use Ethio Build Connect.'), findsOneWidget);
  });
}
