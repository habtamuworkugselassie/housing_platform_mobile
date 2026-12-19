import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/property_workspace_provider.dart';
import 'package:housing_platform_mobile/core/services/enquiry_service.dart';
import 'package:housing_platform_mobile/features/workspace/screens/enquiries_screen.dart';

class _FakeEnquiries extends EnquiryService {
  _FakeEnquiries() : super(ApiClient());

  final marked = <String>[];
  List<Enquiry> receivedRows = const [
    Enquiry(id: 'e1', subject: 'Third-floor shop', companyName: 'Merit Properties PLC', name: 'Hana', email: 'hana@example.com', phone: '+251911000000', message: 'Is it still available?', status: 'NEW'),
  ];

  @override
  Future<List<Enquiry>> received({String? status}) async => receivedRows;

  @override
  Future<List<Enquiry>> mine() async => const [
        Enquiry(id: 'm1', subject: 'Roofing sheets', companyName: 'Elfro Import', name: 'Me', email: 'me@example.com', message: 'Price for 200 sheets?', status: 'CONTACTED'),
      ];

  @override
  Future<Enquiry> setStatus(String id, String status) async {
    marked.add('$id:$status');
    final e = receivedRows.first;
    return Enquiry(id: e.id, subject: e.subject, companyName: e.companyName, name: e.name, email: e.email, phone: e.phone, message: e.message, status: status);
  }

  @override
  Future<List<ReceivedReview>> reviews() async => const [
        ReceivedReview(id: 'r1', userName: 'Ante Z', rating: 5, comment: 'it is so cool'),
        ReceivedReview(id: 'r2', userName: 'Hana T', rating: 3, comment: 'Small but central', propertyTitle: 'Third-floor shop'),
      ];
}

Future<_FakeEnquiries> _pump(WidgetTester tester, Widget screen) async {
  final fake = _FakeEnquiries();
  await tester.pumpWidget(ProviderScope(
    overrides: [enquiryServiceProvider.overrideWithValue(fake)],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('a company reads an enquiry, sees how to reply, and marks it answered', (tester) async {
    final fake = await _pump(tester, const EnquiriesScreen());

    expect(find.text('Third-floor shop'), findsOneWidget);
    expect(find.text('Is it still available?'), findsOneWidget);
    expect(find.byKey(const Key('enquiry-mail-e1')), findsOneWidget);
    expect(find.byKey(const Key('enquiry-call-e1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('enquiry-answered-e1')));
    await tester.pumpAndSettle();

    expect(fake.marked, ['e1:CONTACTED']);
    expect(find.text('Answered'), findsOneWidget);
    expect(find.byKey(const Key('enquiry-answered-e1')), findsNothing);
  });

  testWidgets('a sender sees their own enquiries without the company tools', (tester) async {
    await _pump(tester, const EnquiriesScreen(mine: true));

    expect(find.text('My enquiries'), findsOneWidget);
    expect(find.text('Roofing sheets'), findsOneWidget);
    expect(find.text('Elfro Import'), findsOneWidget);
    expect(find.byKey(const Key('enquiry-close-m1')), findsNothing);
    expect(find.byKey(const Key('enquiry-mail-m1')), findsNothing);
  });

  testWidgets('a company reads its reviews, about itself and about a property', (tester) async {
    await _pump(tester, const ReceivedReviewsScreen());

    expect(find.text('Ante Z'), findsOneWidget);
    expect(find.text('it is so cool'), findsOneWidget);
    expect(find.text('About your company'), findsOneWidget);
    expect(find.text('Third-floor shop'), findsOneWidget);
  });
}
