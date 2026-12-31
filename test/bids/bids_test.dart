import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/seller_model.dart';
import 'package:housing_platform_mobile/core/providers/seller_provider.dart';

import '../workspace/seller_fakes.dart' show FakeMyOrganizationService;
import 'package:housing_platform_mobile/core/models/bid_model.dart';
import 'package:housing_platform_mobile/core/models/market_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/providers/join_request_provider.dart';
import 'package:housing_platform_mobile/core/providers/bid_provider.dart';
import 'package:housing_platform_mobile/core/providers/market_provider.dart';
import 'package:housing_platform_mobile/core/services/auth_service.dart';
import 'package:housing_platform_mobile/core/services/bid_service.dart';
import 'package:housing_platform_mobile/core/services/user_service.dart';
import 'package:housing_platform_mobile/core/widgets/account_button.dart';
import 'package:housing_platform_mobile/core/widgets/action_buttons.dart';
import 'package:housing_platform_mobile/features/bids/screens/bid_form_screen.dart';
import 'package:housing_platform_mobile/features/bids/screens/my_bids_screen.dart';
import 'package:housing_platform_mobile/features/marketplace/screens/tender_detail_screen.dart';
import 'package:housing_platform_mobile/features/purchase/widgets/purchase_account_step.dart';

import '../marketplace/market_fakes.dart';

const eligible = {'signedIn': true, 'hasOrganization': true, 'typeEligible': true, 'verificationEligible': true, 'canBid': true};
const visitor = {'signedIn': false, 'hasOrganization': false, 'canBid': false, 'reason': 'Sign in with a company account to bid'};

Map<String, dynamic> bidJson({String status = 'SUBMITTED', int version = 1, double? amount = 1500000}) => {
      'id': 'b1',
      'tenderId': 'id-TND-1',
      'tenderReference': 'TND-1',
      'tenderTitle': 'Finishing works, Block A',
      'status': status,
      'versionNo': version,
      'submittedAt': status == 'DRAFT' ? null : '2026-12-10T09:00:00',
      'unsealed': true,
      'totalAmount': amount,
      'currency': 'ETB',
      'vatInclusive': false,
      'durationDays': 120,
      'startAvailableFrom': '2027-01-15',
      'validityDays': 60,
      'methodology': 'Two crews, floor by floor.',
      'items': [
        {'description': 'Tiling', 'unit': 'm2', 'quantity': 1000, 'unitPrice': 900, 'lineTotal': 900000}
      ],
      'updatedAt': '2026-12-10T09:00:00',
    };

Tender tender({Map<String, dynamic>? eligibility = eligible, Map<String, dynamic>? myBid, List<Map<String, dynamic>> questions = const [], String status = 'OPEN'}) =>
    Tender.fromJson({
      'id': 'id-TND-1',
      'reference': 'TND-1',
      'developer': {'id': 'org-9', 'name': 'Sunrise Homes'},
      'categoryNameEn': 'Finishing works',
      'title': 'Finishing works, Block A',
      'currency': 'ETB',
      'status': status,
      'acceptingBids': status == 'OPEN',
      'requiredDocuments': ['Licence'],
      'questions': questions,
      'eligibility': eligibility,
      'myBid': myBid,
    });

/// Answers from memory and records what was sent. Nothing here reaches the network.
class FakeBids extends BidService {
  FakeBids() : super(ApiClient());
  Object? failure;
  List<Tender> invited = [];
  List<Bid> bids = [];
  final List<String> calls = [];
  final List<Map<String, dynamic>> sent = [];

  void _guard() {
    if (failure != null) throw failure!;
  }

  @override
  Future<List<Tender>> invitations() async {
    _guard();
    return invited;
  }

  @override
  Future<List<Bid>> mine() async {
    _guard();
    return bids;
  }

  @override
  Future<Bid> saveDraft(String tenderId, BidDraft draft) async {
    _guard();
    calls.add('draft:$tenderId');
    sent.add(draft.toJson());
    return Bid.fromJson({...bidJson(status: 'DRAFT', version: 0), 'totalAmount': draft.totalAmount, 'items': draft.toJson()['items']});
  }

  @override
  Future<Bid> submit(String tenderId, BidDraft draft) async {
    _guard();
    calls.add('submit:$tenderId');
    sent.add(draft.toJson());
    return Bid.fromJson({...bidJson(version: 2), 'totalAmount': draft.totalAmount, 'durationDays': draft.durationDays});
  }

  @override
  Future<void> decline(String tenderId) async {
    if (failure != null) throw failure!;
    calls.add('decline:$tenderId');
    invited = invited.where((t) => t.id != tenderId).toList();
  }

  @override
  Future<Bid> withdraw(String tenderId) async {
    _guard();
    calls.add('withdraw:$tenderId');
    return Bid.fromJson(bidJson(status: 'WITHDRAWN'));
  }

  @override
  Future<Tender> ask(String tenderId, String question) async {
    _guard();
    calls.add('ask:$question');
    return tender(questions: [
      {'question': question, 'mine': true, 'askedAt': '2026-12-14T10:00:00'}
    ]);
  }
}

class _Auth implements AuthService {
  @override
  Future<bool> isAuthenticated() async => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Me implements UserService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> pump(WidgetTester tester, Widget screen, FakeBids bids, {Tender? shown, bool signedIn = true, bool company = false}) async {
  tester.view.physicalSize = const Size(1080, 6400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      bidServiceProvider.overrideWithValue(bids),
      marketServiceProvider.overrideWithValue(FakeMarketService()..allTenders = [shown ?? tender()]),
      if (signedIn) authProvider.overrideWith((ref) => AuthNotifier(_Auth(), _Me())),
      // Not waiting to join a company (the screens ask; a test never asks the live server).
      myJoinRequestProvider.overrideWith((ref) async => null),
      if (company)
        myOrganizationServiceProvider.overrideWithValue(
            FakeMyOrganizationService(const MyOrganization(id: 'o1', name: 'Abay Contractors', type: 'CONTRACTOR'))),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

PrimaryAction mainButton(WidgetTester tester) => tester.widget<PrimaryAction>(find.byKey(const Key('tender-bid-button')));

void main() {
  group('models', () {
    test('a tender carries who may bid, the reader\'s bid and whose question it is', () {
      final t = tender(myBid: bidJson(), questions: [
        {'question': 'Is paint included?', 'answer': 'Yes.', 'mine': true, 'askedAt': '2026-12-01T08:00:00'}
      ]);
      expect(t.eligibility!.canBid, isTrue);
      expect(t.myBid!.live, isTrue);
      expect(t.myBid!.startAvailableFrom, DateTime(2027, 1, 15));
      expect(t.myBid!.items.single.lineTotal, 900000);
      expect(t.questions.single.mine, isTrue);
      // A list does not say who may bid.
      expect(aTender('TND-9', 'x').eligibility, isNull);
      expect(bidChecklist(t, BidEligibility.fromJson(const {'signedIn': true, 'hasOrganization': true, 'invited': true})).map((r) => r.$2), everyElement(isTrue));
    });

    test('a bid is sent whole, with blank lines left out and the date as a day', () {
      final json = BidDraft(
        totalAmount: 1200.5,
        vatInclusive: false,
        durationDays: 30,
        startAvailableFrom: DateTime(2027, 2, 3),
        methodology: '  ',
        items: const [BidItem(description: 'Tiling', quantity: 2, unitPrice: 10), BidItem(description: ' ')],
      ).toJson();
      expect(json['startAvailableFrom'], '2027-02-03');
      expect(json['methodology'], isNull);
      expect(json.containsKey('validityDays'), isTrue);
      expect(json['items'], [
        {'description': 'Tiling', 'unit': null, 'quantity': 2.0, 'unitPrice': 10.0}
      ]);
    });
  });

  group('tender page', () {
    testWidgets('a visitor sees the checklist, the reason, a disabled button and a sign-in door', (tester) async {
      await pump(tester, const TenderDetailScreen(reference: 'TND-1'), FakeBids(), shown: tender(eligibility: visitor), signedIn: false);
      expect(find.byKey(const Key('check-Signed in-no')), findsOneWidget);
      expect(find.byKey(const Key('check-Submissions open-yes')), findsOneWidget);
      expect(find.text('Sign in with a company account to bid'), findsOneWidget);
      expect(mainButton(tester).onPressed, isNull);
      expect(find.text('Open on the website'), findsOneWidget);
      expect(find.byKey(const Key('question-input')), findsNothing);
      await tester.tap(find.byKey(const Key('tender-sign-in')));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseAccountStep), findsOneWidget);
    });

    testWidgets('a signed-in account that may not bid sees why, and no sign-in door', (tester) async {
      const refused = {'signedIn': true, 'hasOrganization': true, 'typeEligible': false, 'verificationEligible': true, 'canBid': false, 'reason': 'This tender is open to contractor'};
      await pump(tester, const TenderDetailScreen(reference: 'TND-1'), FakeBids(), shown: tender(eligibility: refused));
      expect(find.byKey(const Key('check-Eligible company type-no')), findsOneWidget);
      expect(find.text('This tender is open to contractor'), findsOneWidget);
      expect(mainButton(tester).onPressed, isNull);
      expect(find.byKey(const Key('tender-sign-in')), findsNothing);
    });

    testWidgets('an account that may bid gets Submit a bid, which opens the form', (tester) async {
      await pump(tester, const TenderDetailScreen(reference: 'TND-1'), FakeBids());
      expect(mainButton(tester).label, 'Submit a bid');
      await tester.tap(find.byKey(const Key('tender-bid-button')));
      await tester.pumpAndSettle();
      expect(find.byType(BidFormScreen), findsOneWidget);
    });

    testWidgets('with a bid in, the main button updates it; once bids are closed it shows it', (tester) async {
      await pump(tester, const TenderDetailScreen(key: ValueKey('b'), reference: 'TND-1'), FakeBids(), shown: tender(myBid: bidJson()));
      expect(mainButton(tester).label, 'Update my bid');
      expect(find.text('ETB 1,500,000'), findsOneWidget);

      const closed = {'signedIn': true, 'hasOrganization': true, 'typeEligible': true, 'verificationEligible': true, 'canBid': false, 'reason': 'Submissions are closed'};
      await pump(tester, const TenderDetailScreen(key: ValueKey('c'), reference: 'TND-1'), FakeBids(),
          shown: tender(eligibility: closed, myBid: bidJson(), status: 'CLOSED'));
      expect(mainButton(tester).label, 'View my bid');
      expect(mainButton(tester).onPressed, isNotNull);
    });

    testWidgets('a question is asked on the page; a refusal is shown there and the text is kept', (tester) async {
      final bids = FakeBids()..failure = const ApiException('The deadline for questions has passed');
      await pump(tester, const TenderDetailScreen(reference: 'TND-1'), bids);
      expect(find.text('No questions yet.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('question-send')));
      await tester.pump();
      expect(find.text('Write your question.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('question-input')), 'Is paint included?');
      await tester.tap(find.byKey(const Key('question-send')));
      await tester.pumpAndSettle();
      expect(find.text('The deadline for questions has passed'), findsOneWidget);
      expect(find.text('Is paint included?'), findsOneWidget); // still in the box
      expect(bids.calls, isEmpty);

      bids.failure = null;
      await tester.tap(find.byKey(const Key('question-send')));
      await tester.pumpAndSettle();
      expect(bids.calls, ['ask:Is paint included?']);
      expect(find.text('Is paint included?'), findsOneWidget); // now in the list, the box is empty
      expect(find.textContaining('your question'), findsOneWidget);
      expect(find.text("Awaiting the developer's answer"), findsOneWidget);
      expect(find.text('No questions yet.'), findsNothing);
    });
  });

  group('bid form', () {
    testWidgets('validates, uses the lines total, asks first and submits', (tester) async {
      final bids = FakeBids();
      await pump(tester, const BidFormScreen(reference: 'TND-1'), bids);
      await tester.tap(find.byKey(const Key('bid-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Enter the total bid amount.'), findsOneWidget);
      expect(find.text('Enter how many days the work takes.'), findsOneWidget);
      expect(find.byKey(const Key('confirm-yes')), findsNothing);

      await tester.tap(find.byKey(const Key('bid-add-line')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('line-0-description')), 'Tiling');
      await tester.enterText(find.byKey(const Key('line-0-quantity')), '1000');
      await tester.enterText(find.byKey(const Key('line-0-price')), '900');
      await tester.pump();
      expect(find.text('Lines total: ETB 900,000'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bid-use-total')));
      await tester.enterText(find.byKey(const Key('bid-duration')), '120');
      await tester.tap(find.byKey(const Key('bid-vat')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('bid-submit')));
      await tester.pumpAndSettle();
      expect(bids.calls, isEmpty); // not before the person confirms
      await tester.tap(find.byKey(const Key('confirm-yes')));
      await tester.pumpAndSettle();
      expect(bids.calls, ['submit:id-TND-1']);
      expect(bids.sent.single['totalAmount'], 900000.0);
      expect(bids.sent.single['durationDays'], 120);
      expect(bids.sent.single['validityDays'], 90);
      expect(bids.sent.single['vatInclusive'], isFalse);
      expect((bids.sent.single['items'] as List).single['description'], 'Tiling');
      expect(find.text('Bid submitted (version 2).'), findsOneWidget);
      expect(find.text('Submit again'), findsOneWidget);
      expect(find.byKey(const Key('bid-withdraw')), findsOneWidget);
    });

    testWidgets('a refusal from the server is shown in the form and nothing typed is lost', (tester) async {
      final bids = FakeBids()..failure = const ApiException('Submissions are closed');
      await pump(tester, const BidFormScreen(reference: 'TND-1'), bids);
      await tester.enterText(find.byKey(const Key('bid-amount')), '750000');
      await tester.enterText(find.byKey(const Key('bid-duration')), '45');
      await tester.enterText(find.byKey(const Key('bid-methodology')), 'One crew per floor.');
      await tester.tap(find.byKey(const Key('bid-save-draft')));
      await tester.pumpAndSettle();
      expect(find.text('Submissions are closed'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bid-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-yes')));
      await tester.pumpAndSettle();
      expect(find.text('Submissions are closed'), findsOneWidget);
      expect(find.text('750000'), findsOneWidget);
      expect(find.text('One crew per floor.'), findsOneWidget);
      expect(find.byType(BidFormScreen), findsOneWidget);

      bids.failure = null;
      await tester.tap(find.byKey(const Key('bid-save-draft')));
      await tester.pumpAndSettle();
      expect(bids.calls, ['draft:id-TND-1']);
      expect(find.text('Draft saved. It is not submitted yet.'), findsOneWidget);
      expect(find.text('Submissions are closed'), findsNothing);
    });

    testWidgets('a submitted bid is filled in to update, and can be withdrawn before the opening', (tester) async {
      final bids = FakeBids();
      await pump(tester, const BidFormScreen(reference: 'TND-1'), bids, shown: tender(myBid: bidJson()));
      expect(find.text('1500000'), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
      expect(find.text('60'), findsOneWidget);
      expect(find.text('15 Jan 2027'), findsOneWidget);
      expect(find.text('Two crews, floor by floor.'), findsOneWidget);
      expect(find.text('Tiling'), findsOneWidget);
      expect(find.text('Submitted 10 Dec 2026 (version 1)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('bid-withdraw')));
      await tester.pumpAndSettle();
      expect(bids.calls, isEmpty);
      await tester.tap(find.byKey(const Key('confirm-yes')));
      await tester.pumpAndSettle();
      expect(bids.calls, ['withdraw:id-TND-1']);
      expect(find.text('Bid withdrawn.'), findsOneWidget);
      expect(find.byKey(const Key('bid-withdraw')), findsNothing);
      expect(find.text('Submit again'), findsOneWidget); // it can be submitted again until the deadline
    });

    testWidgets('once bids are closed the bid is shown to read, with no form', (tester) async {
      const closed = {'signedIn': true, 'hasOrganization': true, 'canBid': false, 'reason': 'Submissions are closed'};
      await pump(tester, const BidFormScreen(reference: 'TND-1'), FakeBids(),
          shown: Tender.fromJson({
            'id': 'id-TND-1',
            'reference': 'TND-1',
            'developer': {'name': 'Sunrise Homes'},
            'title': 'Finishing works, Block A',
            'status': 'UNDER_EVALUATION',
            'openedAt': '2026-12-12T09:00:00',
            'eligibility': closed,
            'myBid': bidJson(status: 'SHORTLISTED'),
          }));
      expect(find.byType(TextField), findsNothing);
      expect(find.byKey(const Key('bid-submit')), findsNothing);
      expect(find.byKey(const Key('bid-withdraw')), findsNothing); // opened: too late to withdraw
      expect(find.text('Shortlisted'), findsOneWidget);
      expect(find.text('ETB 1,500,000 (VAT not included)'), findsOneWidget);
      expect(find.textContaining('Submissions are closed'), findsOneWidget);
    });

    testWidgets('an account that may not bid and has no bid sees the reason', (tester) async {
      await pump(tester, const BidFormScreen(reference: 'TND-1'), FakeBids(), shown: tender(eligibility: visitor), signedIn: false);
      expect(find.text('Sign in with a company account to bid'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('my bids', () {
    testWidgets('lists invitations and bids; a bid opens its form', (tester) async {
      final bids = FakeBids()
        ..invited = [aTender('TND-7', 'Lift supply, Block C')]
        ..bids = [Bid.fromJson(bidJson()), Bid.fromJson({...bidJson(status: 'DRAFT', amount: null), 'id': 'b2', 'tenderTitle': 'Roofing'})];
      await pump(tester, const MyBidsScreen(), bids);
      expect(find.text('Invited tenders'), findsOneWidget);
      expect(find.text('Lift supply, Block C'), findsOneWidget);
      expect(find.text('Finishing works, Block A'), findsOneWidget);
      expect(find.textContaining('ETB 1,500,000'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.textContaining('No amount yet'), findsOneWidget);
      await tester.tap(find.byKey(const Key('bid-b1')));
      await tester.pumpAndSettle();
      expect(find.byType(BidFormScreen), findsOneWidget);
    });

    testWidgets('an account with no company is told so on the page; an empty list says where tenders are', (tester) async {
      final bids = FakeBids()..failure = const ServerException('Access denied: Your account is not linked to an organization');
      await pump(tester, const MyBidsScreen(), bids);
      expect(find.text('Your account is not linked to an organization'), findsOneWidget);
      bids.failure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No invitations and no bids yet.'), findsOneWidget);
    });

    testWidgets('an invitation can be declined after asking; a failure shows on the page', (tester) async {
      final bids = FakeBids()..invited = [aTender('TND-7', 'Lift supply, Block C')];
      await pump(tester, const MyBidsScreen(), bids);
      final id = bids.invited.single.id;
      await tester.tap(find.byKey(Key('decline-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(bids.calls, isEmpty);

      bids.failure = const ApiException('The tender is closed.');
      await tester.tap(find.byKey(Key('decline-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('decline-yes')));
      await tester.pumpAndSettle();
      expect(find.text('The tender is closed.'), findsOneWidget);
      expect(find.text('Lift supply, Block C'), findsOneWidget);

      bids.failure = null;
      await tester.tap(find.byKey(Key('decline-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('decline-yes')));
      await tester.pumpAndSettle();
      expect(bids.calls, ['decline:$id']);
      expect(find.text('Lift supply, Block C'), findsNothing);
    });

    testWidgets('is one item in the account menu of a company that can bid', (tester) async {
      await pump(tester, const Scaffold(body: AccountButton()), FakeBids(), company: true);
      await tester.tap(find.byKey(const Key('account-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-bids')));
      await tester.pumpAndSettle();
      expect(find.byType(MyBidsScreen), findsOneWidget);
    });
  });
}
