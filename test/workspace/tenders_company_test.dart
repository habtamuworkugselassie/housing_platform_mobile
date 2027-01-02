import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/company_profile_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/features/bids/screens/my_bids_screen.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/reservation_status_screen.dart';
import 'package:housing_platform_mobile/features/workspace/company/company_profile_screen.dart';
import 'package:housing_platform_mobile/features/workspace/tenders/developer_tender_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/tenders/developer_tender_form_screen.dart';
import 'package:housing_platform_mobile/features/workspace/tenders/developer_tenders_screen.dart';
import 'package:housing_platform_mobile/features/workspace/tenders/tender_alerts_screen.dart';
import 'package:housing_platform_mobile/features/workspace/workspace_access.dart';
import 'package:housing_platform_mobile/features/workspace/workspace_groups.dart';
import 'package:image_picker/image_picker.dart';

import 'seller_fakes.dart';
import 'tenders_company_fakes.dart';

Future<void> tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

Future<void> enter(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

Future<void> choose(WidgetTester tester, String key, String option) async {
  await tap(tester, key);
  await tester.tap(find.text(option).last);
  await settle(tester);
}

Set<String> itemsOf(WorkspaceAccess a, String group) =>
    {for (final g in visibleWorkspaceGroups(a)) if (g.id == group) ...g.items.map((i) => i.id)};

void main() {
  group('workspace registry', () {
    test('a developer company gets My tenders, My bids, Tender alerts and Company profile', () {
      final a = WorkspaceAccess(roles: ['REALTOR'], hasOrganization: true, orgType: 'REAL_ESTATE_COMPANY');
      expect(itemsOf(a, 'tenders'), {'myTenders', 'myBids', 'tenderAlerts'});
      expect(itemsOf(a, 'company'), {'companyProfile', 'members', 'enquiries', 'reviews'});
    });

    test('an account waiting for approval is not offered Submit a property', () {
      final a = WorkspaceAccess(roles: ['REALTOR'], hasOrganization: true, orgType: 'REAL_ESTATE_COMPANY');
      final waiting = WorkspaceAccess(roles: ['REALTOR'], hasOrganization: true, orgType: 'REAL_ESTATE_COMPANY', pending: true);
      expect(itemsOf(a, 'properties'), contains('submitProperty'));
      expect(itemsOf(waiting, 'properties'), isNot(contains('submitProperty')));
      expect(itemsOf(waiting, 'properties'), contains('propertiesHome'));
    });

    test('a contractor bids but posts no tenders', () {
      final a = WorkspaceAccess(roles: ['SUPPLIER'], hasOrganization: true, orgType: 'CONTRACTOR');
      expect(itemsOf(a, 'tenders'), {'myBids', 'tenderAlerts'});
      expect(itemsOf(a, 'company'), {'companyProfile', 'members', 'enquiries', 'reviews'});
    });

    test('a realtor without a company only has My tenders; a bank neither bids nor posts', () {
      expect(itemsOf(WorkspaceAccess(roles: ['REALTOR']), 'tenders'), {'myTenders'});
      expect(itemsOf(WorkspaceAccess(roles: ['REALTOR']), 'company'), isEmpty);
      final bank = WorkspaceAccess(roles: ['BANKER'], hasOrganization: true, orgType: 'BANK');
      expect(itemsOf(bank, 'tenders'), isEmpty);
      expect(itemsOf(bank, 'company'), {'companyProfile', 'members', 'enquiries', 'reviews'});
    });

    test('My bids opens the existing bid screen', () {
      final item = workspaceGroups.firstWhere((g) => g.id == 'tenders').items.firstWhere((i) => i.id == 'myBids');
      expect(item.builder(_FakeContext()), isA<MyBidsScreen>());
    });
  });

  group('my tenders', () {
    testWidgets('lists the tenders and opens one', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTendersScreen(), tenders: tenders);
      expect(find.text('Block B structural works'), findsOneWidget);
      expect(find.text('TND-2026-00t1'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      await tap(tester, 'tender-t1');
      expect(find.byType(DeveloperTenderDetailScreen), findsOneWidget);
    });

    testWidgets('a list that cannot be read again on the way back keeps its rows and says so', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTendersScreen(), tenders: tenders);
      await tap(tester, 'tender-t1');
      tenders.loadFailure = const ApiException('The server is not answering.');
      Navigator.of(tester.element(find.byType(DeveloperTenderDetailScreen))).pop();
      await settle(tester);
      expect(find.text('The server is not answering.'), findsOneWidget);
      expect(find.byKey(const Key('tender-t1')), findsOneWidget);
    });

    testWidgets('a company that may not post tenders is told why', (tester) async {
      final tenders = FakeDeveloperTenderService()..loadFailure = const ApiException('Only real-estate developers can post tenders');
      await pumpWorkspaceScreen(tester, const DeveloperTendersScreen(), tenders: tenders);
      expect(find.text('Only real-estate developers can post tenders'), findsOneWidget);
    });

    testWidgets('no tenders yet', (tester) async {
      await pumpWorkspaceScreen(tester, const DeveloperTendersScreen(), tenders: FakeDeveloperTenderService()..rows = []);
      expect(find.textContaining('No tenders yet.'), findsOneWidget);
      await tap(tester, 'tender-new');
      expect(find.byType(DeveloperTenderFormScreen), findsOneWidget);
    });
  });

  group('tender form', () {
    testWidgets('says what is missing and sends nothing', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderFormScreen(), tenders: tenders);
      await tap(tester, 'tender-publish');
      expect(find.text('Some fields need your attention.'), findsOneWidget);
      expect(find.text('A title is required.'), findsOneWidget);
      expect(find.text('Set a submission deadline.'), findsOneWidget);
      expect(tenders.calls, isEmpty);
    });

    testWidgets('posts and publishes a weighted tender, then opens it', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderFormScreen(), tenders: tenders);
      expect(find.byKey(const Key('tender-docs-after-save')), findsOneWidget);
      await enter(tester, 'tender-title', 'Block C finishing');
      await choose(tester, 'tender-group', 'Construction works');
      await choose(tester, 'tender-category-g-works', 'Finishing works');
      await enter(tester, 'tender-scopeEn', 'Plaster and paint');
      await tap(tester, 'tender-eligible-FINISHING_CONTRACTOR');
      await enter(tester, 'tender-requiredDocs', 'Licence, Tax clearance');
      await enter(tester, 'tender-budgetMax', '2,500,000');
      await choose(tester, 'tender-method', 'Weighted scoring');
      expect(find.text('Weights add up to 100% (must be 100)'), findsOneWidget);
      await enter(tester, 'tender-weightQuality', '20');
      expect(find.text('Weights add up to 110% (must be 100)'), findsOneWidget);
      await enter(tester, 'tender-weightPrice', '50');
      // The deadline through the date and time pickers.
      await tap(tester, 'tender-submissionDeadline');
      await tester.tap(find.text('OK'));
      await settle(tester);
      await tester.tap(find.text('OK'));
      await settle(tester);

      await tap(tester, 'tender-publish');
      expect(tenders.calls, ['create']);
      final body = tenders.bodies.single;
      expect(body['title'], 'Block C finishing');
      expect(body['categoryId'], 'cat-finish');
      expect(body['scopeEn'], 'Plaster and paint');
      expect(body['eligibleOrgTypes'], ['CONTRACTOR', 'FINISHING_CONTRACTOR']);
      expect(body['requiredDocuments'], ['Licence', 'Tax clearance']);
      expect(body['budgetMax'], 2500000);
      expect(body['evaluationMethod'], 'WEIGHTED');
      expect([body['weightPrice'], body['weightExperience'], body['weightDuration'], body['weightQuality']], [50, 20, 10, 20]);
      // 17:00 on the phone's clock, sent as the moment it is (UTC), not as bare text.
      final sent = DateTime.parse(body['submissionDeadline'] as String);
      expect(sent.isUtc, isTrue);
      expect([sent.toLocal().hour, sent.toLocal().minute], [17, 0]);
      expect(body['visibility'], 'PUBLIC');
      expect(body['minVerification'], 'HALF');
      expect(body['publish'], true);
      expect(find.byType(DeveloperTenderDetailScreen), findsOneWidget);
    });

    testWidgets('a failure stays on the form with what was typed', (tester) async {
      final tenders = FakeDeveloperTenderService()..failure = const ApiException('The submission deadline must be at least 24 hours away');
      await pumpWorkspaceScreen(tester, const DeveloperTenderFormScreen(tenderId: 'd1'),
          tenders: tenders..rows = [devTender(id: 'd1', status: 'DRAFT', openedAt: null)]);
      await enter(tester, 'tender-title', 'New title');
      await tap(tester, 'tender-save-draft');
      expect(find.text('The submission deadline must be at least 24 hours away'), findsOneWidget);
      expect(find.text('New title'), findsOneWidget);
      expect(find.byType(DeveloperTenderFormScreen), findsOneWidget);
    });

    testWidgets('an open tender keeps its eligibility and evaluation; it is saved, not published', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderFormScreen(tenderId: 't1'), tenders: tenders);
      expect(find.byKey(const Key('tender-locked-note')), findsOneWidget);
      expect(find.byKey(const Key('tender-publish')), findsNothing);
      expect(tester.widget<FilterChip>(find.byKey(const Key('tender-eligible-SUPPLIER'))).onSelected, isNull);
      expect(tester.widget<TextField>(find.byKey(const Key('tender-weightPrice'))).enabled, isFalse);
      await enter(tester, 'tender-title', 'Block B frame and slabs');
      await tap(tester, 'tender-save');
      expect(tenders.calls, ['update:t1']);
      expect(tenders.bodies.single['publish'], false);
      expect(tenders.bodies.single['categoryId'], 'cat-civil');
      expect(tenders.bodies.single['eligibleOrgTypes'], ['CONTRACTOR']);
    });

    testWidgets('pictures are added as documents and a document is removed after confirming', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(
        tester,
        DeveloperTenderFormScreen(tenderId: 't1', pickImages: () async => [XFile.fromData(Uint8List.fromList([1, 2]), name: 'plan.jpg', path: 'plan.jpg')]),
        tenders: tenders,
      );
      await tap(tester, 'tender-add-docs');
      expect(tenders.calls, ['docs:t1:plan.jpg']);
      await tap(tester, 'tender-doc-remove-d1');
      expect(find.text('Remove this document?'), findsOneWidget);
      await tap(tester, 'action-sheet-submit');
      expect(tenders.calls.last, 'removeDoc:t1:d1');
      expect(find.text('Document removed.'), findsOneWidget);
    });

    testWidgets('PDF and Excel files are added as documents', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(
        tester,
        DeveloperTenderFormScreen(
          tenderId: 't1',
          pickFiles: () async => [(bytes: [1], name: 'terms.pdf'), (bytes: [2], name: 'boq.xlsx')],
        ),
        tenders: tenders,
      );
      await tap(tester, 'tender-add-files');
      expect(tenders.calls, ['docs:t1:terms.pdf,boq.xlsx']);
      expect(find.text('Documents added.'), findsOneWidget);
    });

    testWidgets('only as many files as the tender has room for are sent; the rest are named', (tester) async {
      final tenders = FakeDeveloperTenderService()
        ..rows = [
          devTender(extra: {
            'documents': [for (var i = 0; i < 19; i++) {'id': 'd$i', 'fileName': 'sheet$i.pdf', 'url': '/x/$i'}]
          })
        ];
      await pumpWorkspaceScreen(
        tester,
        DeveloperTenderFormScreen(tenderId: 't1', pickFiles: () async => [(bytes: [1], name: 'a.pdf'), (bytes: [2], name: 'b.pdf')]),
        tenders: tenders,
      );
      await tap(tester, 'tender-add-files');
      expect(tenders.calls, ['docs:t1:a.pdf']);
      expect(find.textContaining('b.pdf'), findsOneWidget);
    });

    testWidgets('a picker that fails is shown, not thrown', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(
        tester,
        DeveloperTenderFormScreen(tenderId: 't1', pickFiles: () async => throw Exception('no permission')),
        tenders: tenders,
      );
      await tap(tester, 'tender-add-files');
      expect(tenders.calls, isEmpty);
      expect(find.text('Could not add the documents.'), findsOneWidget);
    });
  });

  group('tender detail', () {
    testWidgets('bids are sealed until the opening: only the bidder names', (tester) async {
      final tenders = FakeDeveloperTenderService()..rows = [devTender(openedAt: null)];
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      expect(find.text('2 sealed bids'), findsOneWidget);
      expect(find.text('Selam Builders'), findsOneWidget);
      expect(find.text('ETB 12,000,000'), findsNothing);
      expect(find.byKey(const Key('bid-award-b1')), findsNothing);
    });

    testWidgets('scores a bid, shortlists it and rejects another', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      expect(find.text('ETB 12,000,000'), findsOneWidget);
      expect(find.text('Experience / duration / quality: 70 / — / —'), findsNWidgets(2));

      await tap(tester, 'bid-score-b1');
      await enter(tester, 'sheet-duration', '150');
      await tap(tester, 'sheet-submit');
      expect(find.text('Enter 0 to 100.'), findsOneWidget);
      expect(tenders.calls, isEmpty);
      await enter(tester, 'sheet-duration', '80');
      await enter(tester, 'sheet-quality', '65');
      await tap(tester, 'sheet-submit');
      expect(tenders.calls, ['score:b1:70.0:80.0:65.0:']);
      expect(find.text('Scores saved.'), findsOneWidget);

      await tap(tester, 'bid-shortlist-b1');
      expect(tenders.calls.last, 'shortlist:b1:true');
      expect(find.text('Remove from shortlist'), findsOneWidget);

      await tap(tester, 'bid-reject-b2');
      await enter(tester, 'action-sheet-text', 'Over budget');
      await tap(tester, 'action-sheet-submit');
      expect(tenders.calls.last, 'reject:b2:Over budget');
      // A rejected bid can no longer be awarded or shortlisted.
      expect(find.byKey(const Key('bid-award-b2')), findsNothing);
      expect(find.byKey(const Key('bid-award-b1')), findsOneWidget);
    });

    testWidgets('a bid shows what the server answered even when the tender cannot be read again, and the page says so', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      tenders.reloadFailure = const ApiException('The server is not answering.');
      await tap(tester, 'bid-shortlist-b1');
      expect(tenders.calls.last, 'shortlist:b1:true');
      expect(find.text('Remove from shortlist'), findsOneWidget);
      expect(find.byKey(const Key('tender-reload-error')), findsOneWidget);
      expect(find.text('The server is not answering.'), findsOneWidget);

      // Reading it again clears the message.
      tenders.reloadFailure = null;
      await tap(tester, 'bid-shortlist-b1');
      expect(find.byKey(const Key('tender-reload-error')), findsNothing);
    });

    testWidgets('award: a failure stays in the sheet; then the tender is awarded and the decisions go', (tester) async {
      final tenders = FakeDeveloperTenderService()..failure = const ApiException('The tender was already awarded');
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      await tap(tester, 'bid-award-b1');
      expect(find.text('Award to Selam Builders?'), findsOneWidget);
      await enter(tester, 'sheet-reason', 'Best value');
      await enter(tester, 'sheet-message', 'Thank you all');
      await tap(tester, 'sheet-submit');
      expect(find.text('The tender was already awarded'), findsOneWidget);
      expect(find.text('Best value'), findsOneWidget);

      tenders.failure = null;
      await tap(tester, 'sheet-submit');
      expect(tenders.calls, ['award:b1:Best value:Thank you all']);
      expect(find.byKey(const Key('tender-awarded')), findsOneWidget);
      expect(find.text('Awarded to Selam Builders · Best value'), findsOneWidget);
      expect(find.byKey(const Key('bid-award-b2')), findsNothing);
      expect(find.byKey(const Key('bid-shortlist-b2')), findsNothing);
      expect(find.byKey(const Key('tender-cancel')), findsNothing);
    });

    testWidgets('closing asks first; cancelling sends the reason', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      await tap(tester, 'tender-close');
      expect(find.text('Close submissions now?'), findsOneWidget);
      expect(tenders.calls, isEmpty);
      await tap(tester, 'action-sheet-submit');
      expect(tenders.calls, ['close:t1']);
      expect(find.text('Submissions are closed.'), findsOneWidget);
      expect(find.byKey(const Key('tender-close')), findsNothing);

      await tap(tester, 'tender-cancel');
      await enter(tester, 'action-sheet-text', 'Project postponed');
      await tap(tester, 'action-sheet-submit');
      expect(tenders.calls.last, 'cancel:t1:Project postponed');
      expect(find.text('Cancelled: Project postponed'), findsOneWidget);
    });

    testWidgets('a draft is published from its page', (tester) async {
      final tenders = FakeDeveloperTenderService()..rows = [devTender(status: 'DRAFT', openedAt: null)];
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      expect(find.byKey(const Key('tender-close')), findsNothing);
      await tap(tester, 'tender-publish-now');
      expect(tenders.calls, ['publish:t1']);
      expect(find.text('Published. Eligible companies are invited.'), findsOneWidget);
    });

    testWidgets('invites a company found by name, not itself', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      await tester.tap(find.text('Invitations'));
      await settle(tester);
      expect(find.byKey(const Key('invitation-i1')), findsOneWidget);
      expect(find.text('Auto-matched'), findsOneWidget);
      await enter(tester, 'invite-search', 'tana');
      await tap(tester, 'invite-search-go');
      expect(tenders.calls, ['search:tana:CONTRACTOR']);
      expect(find.textContaining('Tana Engineering'), findsOneWidget);
      expect(find.byKey(const Key('invite-dev-org')), findsNothing);
      await tap(tester, 'invite-org-new');
      expect(tenders.calls.last, 'invite:t1:org-new');
      expect(find.text('Tana Engineering is invited.'), findsOneWidget);
    });

    testWidgets('answers a question; an empty answer is not sent', (tester) async {
      final tenders = FakeDeveloperTenderService();
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'), tenders: tenders);
      await tester.tap(find.text('Questions'));
      await settle(tester);
      expect(find.text('Monday at 10 (published)'), findsOneWidget);
      await tap(tester, 'answer-send-qa');
      expect(find.text('Write the answer first.'), findsOneWidget);
      await enter(tester, 'answer-qa', 'Yes, a tower crane');
      await tap(tester, 'answer-send-qa');
      expect(tenders.calls, ['answer:qa:Yes, a tower crane']);
      expect(find.text('Yes, a tower crane (published)'), findsOneWidget);
    });

    testWidgets('an account waiting for approval sees the tender, its bids, invitations and questions, and nothing that changes them',
        (tester) async {
      await pumpWorkspaceScreen(tester, const DeveloperTenderDetailScreen(tenderId: 't1'),
          tenders: FakeDeveloperTenderService(), pendingJoin: const JoinRequest(id: 'j1', organizationId: 'o1', status: 'PENDING'));
      expect(find.text('Block B structural works'), findsOneWidget);
      expect(find.text('ETB 12,000,000'), findsOneWidget);
      expect(find.byKey(const Key('bid-details-b1')), findsOneWidget);
      for (final key in ['tender-edit', 'tender-close', 'tender-cancel', 'bid-score-b1', 'bid-award-b1', 'bid-shortlist-b1', 'bid-reject-b2']) {
        expect(find.byKey(Key(key)), findsNothing, reason: key);
      }

      await tester.tap(find.text('Invitations'));
      await settle(tester);
      expect(find.byKey(const Key('invitation-i1')), findsOneWidget);
      expect(find.byKey(const Key('invite-search')), findsNothing);

      await tester.tap(find.text('Questions'));
      await settle(tester);
      expect(find.text('Monday at 10 (published)'), findsOneWidget);
      expect(find.byKey(const Key('question-qa')), findsOneWidget);
      expect(find.byKey(const Key('answer-qa')), findsNothing);
      expect(find.byKey(const Key('answer-send-qa')), findsNothing);
    });
  });

  group('tender alerts', () {
    testWidgets('loads and saves the automatic invitations and categories', (tester) async {
      final alerts = FakeBidSettingsService();
      await pumpWorkspaceScreen(tester, const TenderAlertsScreen(), alerts: alerts);
      expect(tester.widget<FilterChip>(find.byKey(const Key('alerts-category-cat-civil'))).selected, isTrue);
      await tap(tester, 'alerts-category-cat-finish');
      await tap(tester, 'alerts-auto-invite');
      await tap(tester, 'alerts-save');
      expect(alerts.saved.single, {
        'autoInvite': false,
        'categoryIds': ['cat-civil', 'cat-finish']
      });
      expect(find.text('Preferences saved.'), findsOneWidget);
    });

    testWidgets('a failure is shown where it happened and the choices stay', (tester) async {
      final alerts = FakeBidSettingsService()..failure = const ApiException('Your account is not linked to a company');
      await pumpWorkspaceScreen(tester, const TenderAlertsScreen(), alerts: alerts);
      await tap(tester, 'alerts-category-cat-finish');
      await tap(tester, 'alerts-save');
      expect(find.text('Your account is not linked to a company'), findsOneWidget);
      expect(tester.widget<FilterChip>(find.byKey(const Key('alerts-category-cat-finish'))).selected, isTrue);
    });
  });

  group('company profile', () {
    testWidgets('shows the status, sponsorship, reservations and each upload\'s review', (tester) async {
      final reservations = NoReservations();
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), reservations: reservations);
      expect(find.text('Abay Cement PLC'), findsWidgets);
      expect(find.text('Profile under review'), findsOneWidget);
      expect(find.text('Gold sponsor'), findsOneWidget);
      expect(find.byKey(const Key('sponsorship-s2')), findsNothing);
      expect(find.text('Booths: A104'), findsOneWidget);
      expect(find.text('Paid ETB 200,000 of ETB 500,000'), findsOneWidget);
      expect(find.byKey(const Key('reservation-open-EBC-OLD1')), findsNothing);
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('Not approved'), findsOneWidget);
      expect(find.text('Blurry picture'), findsOneWidget);
      expect(find.text('Awaiting review'), findsOneWidget);
      expect(find.text('Upload a new logo'), findsOneWidget);

      await tap(tester, 'reservation-open-EBC-7KQ2');
      final screen = tester.widget<ReservationStatusScreen>(find.byType(ReservationStatusScreen));
      expect([screen.reference, screen.email], ['EBC-7KQ2', 'owner@abay.et']);
      expect(reservations.lookups, ['EBC-7KQ2:owner@abay.et']);
    });

    testWidgets('someone waiting for approval sees the company but cannot change it', (tester) async {
      final company = FakeCompanyProfileService()..org = companyProfile(more: const {'registrationNumber': 'REG-1'});
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(),
          company: company, pendingJoin: const JoinRequest(id: 'j1', organizationId: 'o1', status: 'PENDING'));
      expect(find.text('REG-1'), findsOneWidget);
      expect(find.byKey(const Key('company-read-only')), findsOneWidget);
      expect(find.byKey(const Key('company-edit')), findsNothing);
      expect(find.byKey(const Key('company-upload-logo')), findsNothing);
      expect(find.byKey(const Key('company-add-photos')), findsNothing);
    });

    testWidgets('the company changes every detail it has, its registration numbers included', (tester) async {
      final company = FakeCompanyProfileService()..org = companyProfile(more: const {'registrationNumber': 'REG-1', 'vatNumber': 'VAT-1', 'country': 'Ethiopia'});
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), company: company);
      // The page shows what is saved, not only a few of the fields.
      expect(find.text('REG-1'), findsOneWidget);
      expect(find.text('Ethiopia'), findsOneWidget);
      await tap(tester, 'company-edit');
      expect(tester.widget<TextField>(find.byKey(const Key('company-vatNumber'))).controller!.text, 'VAT-1');
      await enter(tester, 'company-registrationNumber', 'REG-2');
      await enter(tester, 'company-licenseNumber', 'LIC-9');
      await enter(tester, 'company-twitterUrl', 'https://x.com/abay');
      await tap(tester, 'company-save');
      final body = company.bodies.single;
      expect([body['registrationNumber'], body['licenseNumber'], body['vatNumber'], body['country'], body['twitterUrl']],
          ['REG-2', 'LIC-9', 'VAT-1', 'Ethiopia', 'https://x.com/abay']);
    });

    testWidgets('lists the registration documents with their review, and uploads a picture of one', (tester) async {
      final company = FakeCompanyProfileService()
        ..org = companyProfile(more: const {
          'license': '/api/v1/uploads/organizations/org-1/documents/l.pdf',
          'licenseNumber': 'LIC-1',
          'licenseReviewStatus': 'NEEDS_REVISION',
          'licenseReviewComment': 'The stamp is missing',
        });
      await pumpWorkspaceScreen(
        tester,
        CompanyProfileScreen(pickDocument: () async => XFile.fromData(Uint8List.fromList([1, 2, 3]))),
        company: company,
      );
      final licence = find.byKey(const Key('document-LICENSE'));
      expect(find.descendant(of: licence, matching: find.text('LIC-1')), findsOneWidget);
      expect(find.descendant(of: licence, matching: find.text('Needs revision')), findsOneWidget);
      expect(find.descendant(of: licence, matching: find.text('The stamp is missing')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('document-VAT_REGISTRATION')), matching: find.text('Not uploaded')), findsOneWidget);
      expect(find.byKey(const Key('document-view-VAT_REGISTRATION')), findsNothing);

      await tap(tester, 'document-upload-VAT_REGISTRATION');
      expect(company.calls, contains('document:VAT_REGISTRATION:document.jpg'));
      expect(find.descendant(of: find.byKey(const Key('document-VAT_REGISTRATION')), matching: find.text('Pending')), findsOneWidget);
      expect(find.text('Uploaded and sent for review.'), findsOneWidget);
    });

    testWidgets('a company that is not verified yet writes its TIN and checks it on eTrade', (tester) async {
      final company = FakeCompanyProfileService()
        ..etrade = const EtradeRecord(businessName: 'Abay Cement PLC', registrationNumber: 'AA/1', hasActiveLicense: true);
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), company: company);
      expect(find.text('Not written yet'), findsOneWidget);
      expect(find.byKey(const Key('tin-request')), findsNothing);
      await tap(tester, 'tin-set');
      await tap(tester, 'tin-sheet-submit');
      expect(find.text('Please fill this in.'), findsOneWidget);
      await enter(tester, 'tin-sheet-tin', '0011111111');
      await tap(tester, 'tin-sheet-submit');
      expect(company.calls, contains('tin:0011111111'));
      expect(find.descendant(of: find.byKey(const Key('company-tin')), matching: find.text('0011111111')), findsOneWidget);

      await tap(tester, 'tin-check');
      expect(company.calls, contains('etrade:0011111111'));
      expect(find.descendant(of: find.byKey(const Key('tin-etrade')), matching: find.text('Abay Cement PLC')), findsOneWidget);
      expect(find.text('Licence active'), findsOneWidget);

      // What eTrade itself says of a licence, its address, and the Ethiopian date beside ours.
      final record = EtradeRecord.fromJson(const {
        'address': {'region': 'Addis Ababa', 'zone': 'Addis Ababa', 'woreda': 'Bole', 'kebele': '04', 'houseNumber': '281'},
        'businesses': [
          {'licenseNumber': 'L/1', 'licenseStatus': 'ACTIVE', 'statusDescription': 'Is active, needs to be renewed', 'renewedTo': '2026-07-07', 'renewedToEthiopian': '30/10/2018'},
          {'licenseNumber': 'L/2', 'licenseStatus': 'UNKNOWN'},
        ],
      });
      expect(record.address, 'Addis Ababa, Bole, 04, 281');
      expect([record.licences[0].status, record.licences[0].validUntil], ['Is active, needs to be renewed', '2026-07-07 · 30/10/2018']);
      expect(record.licences[1].status, 'UNKNOWN');
    });

    testWidgets('a verified company asks for its TIN to change, and can withdraw the request', (tester) async {
      final company = FakeCompanyProfileService()..tin = const TinStatus(tin: '0011111111', locked: true);
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), company: company);
      expect(find.byKey(const Key('tin-set')), findsNothing);
      await tap(tester, 'tin-request');
      await enter(tester, 'tin-sheet-tin', '0022222222');
      await tap(tester, 'tin-sheet-submit');
      // A reason is asked for before anything is sent.
      expect(company.calls.where((c) => c.startsWith('tin-request')), isEmpty);
      await enter(tester, 'tin-sheet-reason', 'We merged');
      await tap(tester, 'tin-sheet-submit');
      expect(company.calls, contains('tin-request:0022222222:We merged'));
      // The TIN in use stays; the request shows with what eTrade said, and no second one is offered.
      expect(find.descendant(of: find.byKey(const Key('company-tin')), matching: find.text('0011111111')), findsOneWidget);
      expect(find.byKey(const Key('tin-pending')), findsOneWidget);
      expect(find.text('eTrade could not be asked'), findsOneWidget);
      expect(find.byKey(const Key('tin-request')), findsNothing);

      await tap(tester, 'tin-cancel');
      expect(company.calls, contains('tin-cancel:c1'));
      expect(find.byKey(const Key('tin-pending')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('tin-change-c1')), matching: find.text('Cancelled')), findsOneWidget);
    });

    testWidgets('documents from eTrade: added for review, and a plain word when eTrade is down', (tester) async {
      final company = FakeCompanyProfileService()
        ..tin = const TinStatus(tin: '0011111111', locked: true)
        ..etradeDocuments = const ['BUSINESS_REGISTRATION'];
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), company: company);
      await tap(tester, 'tin-documents');
      expect(find.textContaining('The TIN and VAT certificates are not on eTrade'), findsOneWidget);

      company.failure = const ApiException('eTrade could not be reached');
      await tap(tester, 'tin-documents');
      expect(find.text('eTrade could not be reached'), findsOneWidget);
    });

    testWidgets('edits the profile in a sheet; a failure stays there with what was typed', (tester) async {
      final company = FakeCompanyProfileService()..failure = const ApiException('Email should be valid');
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), company: company);
      await tap(tester, 'company-edit');
      expect(tester.widget<TextField>(find.byKey(const Key('company-phone'))).controller!.text, '0911000000');
      await enter(tester, 'company-email', 'not-an-email');
      await enter(tester, 'company-phone', '0922 333 444');
      await tap(tester, 'company-save');
      expect(find.text('Email should be valid'), findsOneWidget);
      expect(find.text('not-an-email'), findsOneWidget);

      company.failure = null;
      await enter(tester, 'company-email', 'sales@abay.et');
      await tap(tester, 'company-save');
      final body = company.bodies.single;
      expect(body['name'], 'Abay Cement PLC');
      expect(body['type'], 'SUPPLIER');
      expect(body['email'], 'sales@abay.et');
      expect(body['phoneNumbers'], [
        {'countryCode': '+251', 'number': '0922 333 444'}
      ]);
      // An empty registration number is never sent: the server keeps them unique.
      expect(body.containsKey('registrationNumber'), isFalse);
      expect(find.text('Profile saved.'), findsOneWidget);
    });

    testWidgets('uploads a logo and photos, and removes a file after confirming', (tester) async {
      final company = FakeCompanyProfileService();
      final asked = <bool>[];
      await pumpWorkspaceScreen(
        tester,
        CompanyProfileScreen(pickImages: (multiple) async {
          asked.add(multiple);
          return [XFile.fromData(Uint8List.fromList([1]), name: multiple ? 'site.jpg' : 'logo.png', path: multiple ? 'site.jpg' : 'logo.png')];
        }),
        company: company,
      );
      await tap(tester, 'media-remove-m-photo');
      expect(find.text('Remove this file?'), findsOneWidget);
      await tap(tester, 'action-sheet-submit');
      expect(company.calls, ['remove:m-photo']);
      expect(find.text('Removed.'), findsOneWidget);

      await tap(tester, 'company-upload-logo');
      await tap(tester, 'company-add-photos');
      expect(asked, [false, true]);
      expect(company.calls.sublist(1), ['upload:LOGO:logo.png', 'upload:IMAGE:site.jpg']);
      expect(find.text('1 file(s) uploaded and sent for review.'), findsOneWidget);
    });

    testWidgets('an upload that fails says so on the page', (tester) async {
      final company = FakeCompanyProfileService()..failure = const ApiException('File too large');
      await pumpWorkspaceScreen(
        tester,
        CompanyProfileScreen(pickImages: (_) async => [XFile.fromData(Uint8List.fromList([1]), name: 'big.jpg')]),
        company: company,
      );
      await tap(tester, 'company-add-photos');
      expect(find.text('File too large'), findsOneWidget);
    });

    testWidgets('no company: says so', (tester) async {
      await pumpWorkspaceScreen(tester, const CompanyProfileScreen(), company: FakeCompanyProfileService()..org = null);
      expect(find.byKey(const Key('company-none')), findsOneWidget);
    });
  });
}

class _FakeContext extends Fake implements BuildContext {}
