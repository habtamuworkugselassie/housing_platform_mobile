import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/user_profile_model.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';

const _pending = JoinRequest(id: 'j1', organizationId: 'o1', status: 'PENDING');

class _SignedIn implements AuthService {
  @override
  Future<bool> isAuthenticated() async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  Future<UserProfile> getMe() async => UserProfile(id: 'u1', email: 'sara@dtt.et', firstName: 'Sara', lastName: 'T', roles: const ['REALTOR']);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The server's answer to "is my join request pending?", changed by the test.
class _Requests implements JoinRequestService {
  JoinRequest? answer = _pending;
  int asked = 0;
  @override
  Future<JoinRequest?> mine() async {
    asked++;
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('nothing can be changed until the server has said whether a join request is pending', () async {
    final answer = Completer<JoinRequest?>();
    final c = ProviderContainer(overrides: [myJoinRequestProvider.overrideWith((ref) => answer.future)]);
    addTearDown(c.dispose);
    c.listen(membershipReadOnlyProvider, (_, __) {});

    expect(c.read(membershipReadOnlyProvider), isTrue);
    answer.complete(null);
    await c.read(myJoinRequestProvider.future);
    expect(c.read(membershipReadOnlyProvider), isFalse);
  });

  testWidgets('an approval given while the app was away opens the workspace when it comes back', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final requests = _Requests();
    final c = ProviderContainer(overrides: [
      authProvider.overrideWith((ref) => AuthNotifier(_SignedIn(), _Me())),
      joinRequestServiceProvider.overrideWithValue(requests),
    ]);
    addTearDown(c.dispose);
    c.listen(membershipReadOnlyProvider, (_, __) {});
    await tester.pumpAndSettle();
    expect(c.read(membershipReadOnlyProvider), isTrue);

    // The company admin approves; the member switches away and back.
    requests.answer = null;
    final askedBefore = requests.asked;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(requests.asked, greaterThan(askedBefore));
    expect(c.read(membershipReadOnlyProvider), isFalse);
  });

  test('while the server is asked again the last answer stands, then the new one', () async {
    JoinRequest? answer = _pending;
    final c = ProviderContainer(overrides: [myJoinRequestProvider.overrideWith((ref) async => answer)]);
    addTearDown(c.dispose);
    c.listen(membershipReadOnlyProvider, (_, __) {});
    await c.read(myJoinRequestProvider.future);
    expect(c.read(membershipReadOnlyProvider), isTrue);

    answer = null; // approved; the workspace is pulled to refresh
    c.invalidate(myJoinRequestProvider);
    expect(c.read(membershipReadOnlyProvider), isTrue);
    await c.read(myJoinRequestProvider.future);
    expect(c.read(membershipReadOnlyProvider), isFalse);
  });
}
