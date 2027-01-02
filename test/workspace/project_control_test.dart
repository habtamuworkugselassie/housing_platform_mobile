import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/construction_model.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_records_screens.dart';
import 'package:housing_platform_mobile/features/workspace/widgets/workspace_widgets.dart' show isoDay;

import 'construction_fakes.dart';
import 'seller_fakes.dart';

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
}

Future<void> pick(WidgetTester tester, String dropdownKey, String option) async {
  await tapKey(tester, dropdownKey);
  await tester.tap(find.text(option).last);
  await settle(tester);
}

const _pending = JoinRequest(id: 'j1', organizationId: 'o1', status: 'PENDING');

void main() {
  testWidgets('the project page opens the schedule, budget, site log and change orders', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), c);
    for (final (button, screen) in [
      ('project-schedule', ProjectScheduleScreen),
      ('project-budget', ProjectBudgetScreen),
      ('project-daily-log', ProjectDailyLogScreen),
      ('project-change-orders', ProjectChangeOrdersScreen),
      ('project-bills', ProjectBillsScreen),
    ]) {
      await tapKey(tester, button);
      expect(find.byType(screen), findsOneWidget, reason: button);
      Navigator.of(tester.element(find.byType(screen))).pop();
      await settle(tester);
    }
  });

  testWidgets('site log: the days with their incidents; a new day needs the work done', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectDailyLogScreen(project: sampleProject()), c);
    expect(find.text('Poured the slab'), findsOneWidget);
    expect(find.byKey(const Key('log-incident-l1')), findsOneWidget);

    await tapKey(tester, 'log-add');
    await tapKey(tester, 'log-save');
    expect(find.text('Write the work done.'), findsOneWidget);
    expect(c.calls.where((x) => x.startsWith('saveDailyLog')), isEmpty);

    await tester.enterText(find.byKey(const Key('log-work')), 'Set the rebar');
    await tester.enterText(find.byKey(const Key('log-workers')), '12');
    await pick(tester, 'log-weather', 'Sunny');
    await tapKey(tester, 'log-save');
    expect(c.calls.last, 'saveDailyLog:new');
    expect(c.bodies.last['logDate'], isoDay(DateTime.now()));
    expect(c.bodies.last['workersOnSite'], 12);
    expect(c.bodies.last['weather'], 'SUNNY');
    expect(c.bodies.last['delays'], isNull);
    expect(find.text('Site log saved.'), findsOneWidget);
  });

  testWidgets('site log: someone else\'s day opens to read, with no Save and no Delete', (tester) async {
    final c = FakeConstructionService();
    c.logRows = [DailyLog.fromJson({'id': 'l9', 'logDate': '2026-12-29', 'workDone': 'Formwork', 'authorName': 'Sara Bekele', 'canEdit': false})];
    await pumpConstruction(tester, ProjectDailyLogScreen(project: sampleProject()), c);
    await tapKey(tester, 'log-l9');
    expect(find.text('Site log'), findsWidgets);
    expect(find.byKey(const Key('log-save')), findsNothing);
    expect(find.byKey(const Key('log-delete')), findsNothing);
  });

  testWidgets('change orders: approved with a note by who may decide, withdrawn by who asked, and proposed', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectChangeOrdersScreen(project: sampleProject()), c);
    expect(find.textContaining('−ETB 20,000'), findsOneWidget);
    expect(find.textContaining('+ETB 250,000'), findsOneWidget);
    // The server says who may decide: not the person who asked.
    expect(find.byKey(const Key('co-approve-co2')), findsNothing);
    // Who may withdraw is the server's canEdit: the one who asked.
    expect(find.byKey(const Key('co-cancel-co1')), findsNothing);
    // The description is there to read before anyone approves.
    expect(find.byKey(const Key('co-description-co1')), findsOneWidget);

    await tapKey(tester, 'co-approve-co1');
    await tester.enterText(find.byType(TextField).last, 'Agreed with the client');
    await tester.tap(find.text('Approve').last);
    await settle(tester);
    expect(c.calls.last, 'decideChangeOrder:co1:true:Agreed with the client');
    expect(find.text('Change order approved.'), findsOneWidget);

    await tapKey(tester, 'co-cancel-co2');
    await tester.tap(find.text('Withdraw').last);
    await settle(tester);
    expect(c.calls.last, 'cancelChangeOrder:co2');

    await tapKey(tester, 'co-add');
    await tester.enterText(find.byKey(const Key('co-title')), 'Lighter roof');
    await tester.enterText(find.byKey(const Key('co-description')), 'Steel instead of concrete');
    await tapKey(tester, 'co-save');
    expect(find.text('Enter the cost change (0 for none).'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('co-cost')), '-5000');
    await tester.enterText(find.byKey(const Key('co-days')), '3');
    await tapKey(tester, 'co-save');
    expect(c.calls.last, 'saveChangeOrder:new');
    expect(c.bodies.last['costImpact'], -5000.0);
    expect(c.bodies.last['timeImpactDays'], 3);
    expect(find.text('Change order proposed.'), findsOneWidget);
  });

  testWidgets('budget: the revised figures, an over-budget warning, and each phase over or within', (tester) async {
    await pumpConstruction(tester, ProjectBudgetScreen(project: sampleProject()), FakeConstructionService());
    expect(find.byKey(const Key('budget-over')), findsOneWidget);
    expect(find.text('ETB 1,250,000'), findsOneWidget);
    expect(find.text('+ETB 250,000'), findsOneWidget);
    expect(find.text('30 Jul 2027'), findsOneWidget);
    expect(find.byKey(const Key('budget-over-ph1')), findsOneWidget);
    expect(find.byKey(const Key('budget-over-ph2')), findsNothing);
    expect(find.text('ETB 200,000 left'), findsOneWidget);
  });

  testWidgets('bill of quantities: the server\'s figures and lines by section; someone else approves it', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectBillsScreen(project: sampleProject()), c);
    expect(find.byKey(const Key('bill-to-approve-b1')), findsOneWidget);

    await tapKey(tester, 'bill-b1');
    expect(find.byType(BillDetailScreen), findsOneWidget);
    expect(find.text('ETB 82,500'), findsOneWidget);
    expect(find.byKey(const Key('bill-by-phase')), findsOneWidget);
    expect(find.text('Substructure'), findsOneWidget);
    expect(find.textContaining('Cement'), findsOneWidget);
    expect(find.text('Measured from Ground floor plan (version 1)'), findsOneWidget);
    expect(find.byKey(const Key('bill-design-newer')), findsOneWidget);
    await tapKey(tester, 'bill-design');
    expect(c.calls, contains('documentFile:d1'));
    expect(find.text('The file is not there'), findsOneWidget);

    expect(find.byKey(const Key('bill-section-total-Substructure')), findsOneWidget);
    expect(find.text('Prepared by Sara Bekele'), findsOneWidget);

    await tapKey(tester, 'bill-approve');
    // The sheet says what each phase's budget becomes.
    expect(find.textContaining('Foundation: ETB 5 becomes ETB 82,500'), findsOneWidget);
    await tapKey(tester, 'action-sheet-submit');
    // Sent with the version read, so a bill changed meanwhile is refused.
    expect(c.calls, contains('approveBill:b1:4'));
    expect(find.byType(BillDetailScreen), findsNothing);
    expect(find.text('The bill of quantities is approved.'), findsOneWidget);
  });

  testWidgets('bill of quantities: the server refusing an approval is shown and the sheet stays', (tester) async {
    final c = FakeConstructionService()..approveRefusal = 'This bill of quantities changed since you opened it. Read it again before approving.';
    await pumpConstruction(tester, BillDetailScreen(project: sampleProject(), billId: 'b1'), c);
    await tapKey(tester, 'bill-approve');
    await tapKey(tester, 'action-sheet-submit');
    expect(find.textContaining('changed since you opened it'), findsOneWidget);
    expect(find.byKey(const Key('bill-approve-sheet')), findsOneWidget);
  });

  testWidgets('bill of quantities the reader cannot approve says why, with no button', (tester) async {
    final c = FakeConstructionService();
    c.billRows = [BillOfQuantities.fromJson({'id': 'b2', 'name': 'Mine', 'status': 'DRAFT', 'canApprove': false, 'items': []})];
    await pumpConstruction(tester, BillDetailScreen(project: sampleProject(), billId: 'b2'), c);
    expect(find.byKey(const Key('bill-approve')), findsNothing);
    expect(find.byKey(const Key('bill-waiting')), findsOneWidget);
  });

  testWidgets('bill of quantities while the join request waits: read, not approved', (tester) async {
    await pumpConstruction(tester, BillDetailScreen(project: sampleProject(), billId: 'b1'), FakeConstructionService(), pendingJoin: _pending);
    expect(find.textContaining('Footing concrete'), findsOneWidget);
    expect(find.byKey(const Key('bill-approve')), findsNothing);
  });

  testWidgets('schedule: dated tasks and milestones on the time line; the rest counted', (tester) async {
    await pumpConstruction(tester, ProjectScheduleScreen(project: sampleProject()), FakeConstructionService());
    expect(find.byKey(const Key('schedule-task-t1')), findsOneWidget);
    expect(find.byKey(const Key('schedule-milestone-ms1')), findsOneWidget);
    // The sample phases and the second task have no dates.
    expect(find.byKey(const Key('schedule-phase-ph1')), findsNothing);
    expect(find.text('3 without dates are not shown.'), findsOneWidget);
  });

  testWidgets('waiting for the company admin: the site log and change orders show, nothing can be changed', (tester) async {
    await pumpConstruction(tester, ProjectDailyLogScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.text('Poured the slab'), findsOneWidget);
    expect(find.byKey(const Key('log-add')), findsNothing);

    await pumpConstruction(tester, ProjectChangeOrdersScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.textContaining('Extra floor'), findsOneWidget);
    for (final key in ['co-add', 'co-approve-co1', 'co-reject-co1', 'co-cancel-co2']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
  });
}
