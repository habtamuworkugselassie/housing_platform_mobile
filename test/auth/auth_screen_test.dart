import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/auth_model.dart';
import 'package:housing_platform_mobile/core/models/organization_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/organization_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/features/auth/screens/auth_screen.dart';

class _Orgs extends OrganizationService {
  _Orgs() : super(ApiClient());
  @override
  Future<List<OrganizationModel>> getMarketplaceOrganizations(String type, {String? subcategoryId}) async =>
      type == 'REAL_ESTATE_COMPANY' ? const [OrganizationModel(id: 'o1', name: 'Noah Homes')] : const [];
}

class _Auth implements AuthService {
  RegistrationRequest? registered;
  String? resetFor;
  @override
  Future<bool> isAuthenticated() async => false;
  @override
  Future<AuthResponse> register(RegistrationRequest request) async {
    registered = request;
    return AuthResponse(
        accessToken: 'a', tokenType: 'Bearer', expiresIn: 3600, refreshToken: 'r', userId: '1',
        email: request.email, firstName: request.firstName, lastName: request.lastName, roles: [request.role], scopes: const []);
  }

  @override
  Future<void> forgotPassword(String email) async => resetFor = email;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Opens the sign-in screen on top of a page, so signing up closes it instead of opening the app.
Future<void> _open(WidgetTester tester, _Auth auth) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authServiceProvider.overrideWithValue(auth),
      authProvider.overrideWith((ref) => AuthNotifier(auth, _Me())),
      organizationServiceProvider.overrideWithValue(_Orgs()),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (ctx) => Scaffold(
          body: ElevatedButton(
            onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const AuthScreen())),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
}

Future<void> _fillRegister(WidgetTester tester, {required String password}) async {
  await tester.tap(find.byKey(const Key('go-register')));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextFormField, 'First Name'), 'Abel');
  await tester.enterText(find.widgetWithText(TextFormField, 'Last Name'), 'Tesfaye');
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'abel@example.com');
  await tester.enterText(find.widgetWithText(TextFormField, 'Password (min 8 chars, 1 uppercase, 1 number)'), password);
}

Future<void> _chooseRealtor(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('register-role')));
  await tester.tap(find.byKey(const Key('register-role')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Realtor - Real estate agent').last);
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester) async {
  final button = find.widgetWithText(ElevatedButton, 'Register');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a realtor registering picks an existing company, as on the website', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await _fillRegister(tester, password: 'Abcdefg1');
    await _chooseRealtor(tester);

    // Joining needs a company chosen first.
    await _submit(tester);
    expect(auth.registered, isNull);
    expect(find.text('Please choose your company.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('org-select')));
    await tester.tap(find.byKey(const Key('org-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Noah Homes').last);
    await tester.pumpAndSettle();
    await _submit(tester);
    expect(auth.registered?.role, 'REALTOR');
    expect(auth.registered?.organizationId, 'o1');
  });

  testWidgets('a password the server would refuse is explained before sending', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await _fillRegister(tester, password: 'abcdefgh');
    await _chooseRealtor(tester);
    await _submit(tester);
    expect(auth.registered, isNull);
    expect(find.text('Password must contain at least one uppercase letter, one lowercase letter, and one number'), findsOneWidget);
  });

  testWidgets('forgot password emails the link to the address typed above', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await tester.enterText(find.widgetWithText(TextFormField, 'Email address'), ' abel@example.com ');
    await tester.tap(find.byKey(const Key('forgot-password')));
    await tester.pumpAndSettle();
    // Asks first, naming the address, and sends only once confirmed.
    expect(auth.resetFor, isNull);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('abel@example.com')), findsOneWidget);
    await tester.tap(find.byKey(const Key('reset-confirm-send')));
    await tester.pumpAndSettle();
    expect(auth.resetFor, 'abel@example.com');
    expect(find.textContaining('Check your email inbox'), findsOneWidget);
    expect(find.textContaining('abel@example.com'), findsWidgets);
  });

  testWidgets('forgot password sends nothing when the address is not confirmed', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await tester.enterText(find.widgetWithText(TextFormField, 'Email address'), 'aebl@example.com');
    await tester.tap(find.byKey(const Key('forgot-password')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Cancel')));
    await tester.pumpAndSettle();
    expect(auth.resetFor, isNull);
    expect(find.byKey(const Key('reset-sent')), findsNothing);
  });

  testWidgets('forgot password asks for the email first when the box is empty', (tester) async {
    final auth = _Auth();
    await _open(tester, auth);
    await tester.tap(find.byKey(const Key('forgot-password')));
    await tester.pump();
    expect(auth.resetFor, isNull);
    expect(find.text('Type your email address above, then tap Forgot Password? again.'), findsOneWidget);
  });
}
