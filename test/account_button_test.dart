import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/core/widgets/account_button.dart';

import 'workspace/seller_fakes.dart' show FakeMyOrganizationService, FakeSellerService, sellerOverrides;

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
  // A phone, 412 x 915. The menu's five items do not fit the test default of 800 x 600: a bottom
  // sheet is at most 9/16 of the screen's height.
  tester.view.physicalSize = const Size(1030, 2287.5);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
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
    // A buyer with no company: no workspace and no bidding (that is for companies).
    expect(find.text('Company workspace'), findsNothing);
    expect(find.text('My bids'), findsNothing);
  });

  testWidgets('on a short phone the menu scrolls instead of being cut off', (tester) async {
    await pump(tester, signedIn: true);
    tester.view.physicalSize = const Size(320 * 2.5, 568 * 2.5); // iPhone SE (1st gen) size
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('My purchase orders'), 80, scrollable: find.byType(Scrollable).last);
    expect(find.text('My purchase orders'), findsOneWidget);
  });

  testWidgets('a company account is not offered property purchase orders, which are for buyers', (tester) async {
    tester.view.physicalSize = const Size(1030, 2287.5);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: sellerOverrides(FakeSellerService(), roles: const ['REALTOR']),
      child: const MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topRight, child: AccountButton()))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-button')));
    await tester.pumpAndSettle();
    expect(find.text('My orders'), findsOneWidget);
    expect(find.text('My purchase orders'), findsNothing);
  });
}
