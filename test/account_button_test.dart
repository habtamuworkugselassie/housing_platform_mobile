import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/core/widgets/account_button.dart';

import 'workspace/seller_fakes.dart' show FakeMyOrganizationService;

class _Auth implements AuthService {
  final bool signedIn;
  _Auth(this.signedIn);
  @override
  Future<bool> isAuthenticated() async => signedIn;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> pump(WidgetTester tester, {required bool signedIn}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authProvider.overrideWith((ref) => AuthNotifier(_Auth(signedIn), _Me())),
      // No company: the menu has no workspace entry.
      myOrganizationServiceProvider.overrideWithValue(FakeMyOrganizationService(null)),
    ],
    child: const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topRight, child: AccountButton()))),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a visitor sees Sign in, and no account menu', (tester) async {
    await pump(tester, signedIn: false);
    expect(find.byKey(const Key('account-sign-in')), findsOneWidget);
    expect(find.byKey(const Key('account-button')), findsNothing);
  });

  testWidgets('a signed-in person opens their places from the floating button', (tester) async {
    await pump(tester, signedIn: true);
    expect(find.byKey(const Key('account-sign-in')), findsNothing);
    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();
    for (final label in ['Profile', 'My orders', 'My quotes', 'My purchase orders']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Company workspace'), findsNothing);
  });
}
