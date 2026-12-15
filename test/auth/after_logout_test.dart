import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/root_tab_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/features/auth/screens/auth_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/root_screen.dart';
import 'package:housing_platform_mobile/features/profile/screens/profile_screen.dart';

class _SignedOut implements AuthService {
  @override
  Future<bool> isAuthenticated() async => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<ProviderContainer> pumpRoot(WidgetTester tester, {bool login = false}) async {
    tester.view.physicalSize = const Size(1030, 2287.5);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    // The test font is far wider than the app's, so the home tab's banner overflows here; that is
    // not what this test is about.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);
    final container = ProviderContainer(overrides: [
      authProvider.overrideWith((ref) => AuthNotifier(_SignedOut(), _Me())),
    ]);
    addTearDown(container.dispose);
    container.read(rootLoginProvider.notifier).state = login;
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MaterialApp(home: RootScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    return container;
  }

  testWidgets('after logging out the sign-in page shows in the main screen, with the bottom bar', (tester) async {
    final container = await pumpRoot(tester, login: true);
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byKey(const Key('nav-tab-1')).evaluate().isNotEmpty || find.text('Marketplace').evaluate().isNotEmpty, isTrue);
    // Tapping a tab leaves the sign-in page.
    await tester.tap(find.text('Marketplace').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(container.read(rootLoginProvider), isFalse);
    expect(find.byType(AuthScreen), findsNothing);
  });

  testWidgets('a signed-out profile offers a way in instead of a dead end', (tester) async {
    final container = ProviderContainer(overrides: [
      authProvider.overrideWith((ref) => AuthNotifier(_SignedOut(), _Me())),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-sign-in')));
    await tester.pumpAndSettle();
    expect(container.read(rootLoginProvider), isTrue);
    expect(find.byType(ProfileScreen), findsNothing);
  });
}
