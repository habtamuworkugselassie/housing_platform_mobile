import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/features/workspace/company/company_members_screen.dart';

class _FakeJoin extends JoinRequestService {
  _FakeJoin() : super(ApiClient());

  JoinRequest? mineValue;
  List<JoinRequest> listValue = const [];
  bool forbidden = false;
  final approved = <String>[];
  final rejected = <String>[];

  @override
  Future<JoinRequest?> mine() async => mineValue;

  @override
  Future<List<JoinRequest>> listForCompany(String organizationId, {bool pendingOnly = true}) async {
    if (forbidden) throw Exception('403');
    return listValue;
  }

  @override
  Future<void> approve(String organizationId, String requestId) async => approved.add(requestId);

  @override
  Future<void> reject(String organizationId, String requestId, {String? note}) async => rejected.add(requestId);
}

Future<_FakeJoin> _pump(WidgetTester tester, {void Function(_FakeJoin)? setup}) async {
  final fake = _FakeJoin();
  setup?.call(fake);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      joinRequestServiceProvider.overrideWithValue(fake),
      myOrganizationProvider.overrideWith((ref) async => const MyOrganization(id: 'org1', name: 'Acme')),
    ],
    child: const MaterialApp(home: CompanyMembersScreen()),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  const pending = JoinRequest(id: 'j1', organizationId: 'org1', status: 'PENDING', applicantName: 'Sara K', applicantEmail: 'sara@x.et', requestedRole: 'REALTOR');

  testWidgets('the admin sees who is waiting and approves them', (tester) async {
    final fake = await _pump(tester, setup: (f) => f.listValue = const [pending]);

    expect(find.text('Sara K'), findsOneWidget);
    expect(find.byKey(const Key('join-j1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('join-approve-j1')));
    await tester.pumpAndSettle();
    expect(fake.approved, ['j1']);
    expect(find.byKey(const Key('join-j1')), findsNothing);
  });

  testWidgets('declining asks for a reason and removes the row', (tester) async {
    final fake = await _pump(tester, setup: (f) => f.listValue = const [pending]);

    await tester.tap(find.byKey(const Key('join-reject-j1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Decline').last); // confirm in the dialog
    await tester.pumpAndSettle();
    expect(fake.rejected, ['j1']);
    expect(find.byKey(const Key('join-j1')), findsNothing);
  });

  testWidgets('a non-admin is told only the company admin can review (403)', (tester) async {
    await _pump(tester, setup: (f) => f.forbidden = true);
    expect(find.byKey(const Key('members-forbidden')), findsOneWidget);
  });

  testWidgets('a viewer who is themselves pending cannot review others', (tester) async {
    await _pump(tester, setup: (f) => f.mineValue = const JoinRequest(id: 'me', organizationId: 'org1', status: 'PENDING', organizationName: 'Acme'));
    expect(find.byKey(const Key('members-self-pending')), findsOneWidget);
  });

  testWidgets('says so when no one is waiting', (tester) async {
    await _pump(tester, setup: (f) => f.listValue = const []);
    expect(find.byKey(const Key('members-empty')), findsOneWidget);
  });
}
