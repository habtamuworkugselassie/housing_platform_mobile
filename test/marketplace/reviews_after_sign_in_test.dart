import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/auth_model.dart';
import 'package:housing_platform_mobile/core/models/review_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/core/widgets/record_sections.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A visitor who then signs in.
class _Auth implements AuthService {
  @override
  Future<bool> isAuthenticated() async => false;
  @override
  Future<AuthResponse> login(LoginRequest request) async => const AuthResponse(
      accessToken: 'a', tokenType: 'Bearer', expiresIn: 60, refreshToken: 'r', userId: 'u1', email: 'sara@example.com', firstName: 'Sara', lastName: 'Bekele', roles: ['BUYER'], scopes: []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('reviews a visitor could not read are read again once they sign in', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [authProvider.overrideWith((ref) => AuthNotifier(_Auth(), _Me()))]);
    addTearDown(container.dispose);
    var reads = 0;
    Future<List<ReviewModel>> load() async {
      reads++;
      // A company's reviews are answered only to a signed-in person.
      if (!container.read(authProvider).isAuthenticated) throw const ApiException('Sign in first.');
      return [ReviewModel(id: 'r1', userId: 'u2', userName: 'Dawit', rating: 5, comment: 'Delivered on time', createdAt: DateTime(2026, 12, 1))];
    }

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReviewsSection(load: load, submit: (_, __) async {}, signedOutNote: 'Sign in to read and write reviews of this company.'),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Sign in to read and write reviews of this company.'), findsOneWidget);
    expect(reads, 1);

    await container.read(authProvider.notifier).login('sara@example.com', 'secret');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(reads, 2);
    expect(find.text('Delivered on time'), findsOneWidget);
    expect(find.byKey(const Key('reviews-note')), findsNothing);
    expect(find.byKey(const Key('write-review')), findsOneWidget);
  });
}
