import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/construction_model.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_tasks_screen.dart';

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
  testWidgets('the project page opens its tasks: what is overdue, a count, a filter, and marking one done', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), c);
    await tapKey(tester, 'project-tasks');
    expect(find.text('Raise the columns'), findsOneWidget);
    expect(find.byKey(const Key('task-overdue-t1')), findsOneWidget);
    expect(find.byKey(const Key('task-overdue-t2')), findsNothing);
    expect(find.text('1 open · 1 overdue · 1 done'), findsOneWidget);
    // A finished task offers neither Start work nor Mark done.
    expect(find.byKey(const Key('task-done-t2')), findsNothing);

    await tester.tap(find.text('Open'));
    await settle(tester);
    expect(find.text('Pour the slab'), findsNothing);

    await tapKey(tester, 'task-done-t1');
    expect(c.calls.last, 'taskStatus:t1:COMPLETED');
  });

  testWidgets('adds a task in a phase for a team member; a name and a phase are needed', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectTasksScreen(project: sampleProject()), c);
    await tapKey(tester, 'task-add');
    await tapKey(tester, 'task-save');
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Choose a phase.'), findsOneWidget);
    expect(c.calls.where((x) => x.startsWith('saveTask')), isEmpty);

    await tester.enterText(find.byKey(const Key('task-name')), 'Lay the bricks');
    await pick(tester, 'task-phase', '2. Framing');
    await pick(tester, 'task-assignee', 'Abebe Kebede');
    await tapKey(tester, 'task-save');
    expect(c.calls.last, 'saveTask:pr1:new');
    expect(c.bodies.last['name'], 'Lay the bricks');
    expect(c.bodies.last['phaseId'], 'ph2');
    expect(c.bodies.last['assignedTo'], 'u1');
    expect(c.bodies.last['priority'], 'MEDIUM');
    expect(c.bodies.last['dueDate'], isNull);
    expect(c.bodies.last.containsKey('status'), isFalse);
    expect(find.text('Task added.'), findsOneWidget);
  });

  testWidgets('edits a task with its status and deletes one after asking', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectTasksScreen(project: sampleProject()), c);
    await tapKey(tester, 'task-t1');
    await pick(tester, 'task-status', 'Blocked');
    await tapKey(tester, 'task-save');
    expect(c.calls.last, 'saveTask:pr1:t1');
    expect(c.bodies.last['status'], 'BLOCKED');
    expect(c.bodies.last['phaseId'], 'ph2');
    expect(c.bodies.last['assignedTo'], 'u1');
    // The % was not touched here, so it is not sent over what a colleague may have set.
    expect(c.bodies.last.containsKey('completionPercentage'), isFalse);

    // An edit that leaves the status alone does not send it either.
    await tapKey(tester, 'task-t1');
    await tester.enterText(find.byKey(const Key('task-name')), 'Raise the columns again');
    await tapKey(tester, 'task-save');
    expect(c.bodies.last.containsKey('status'), isFalse);

    await tapKey(tester, 'task-t1');
    await tapKey(tester, 'task-delete');
    await tester.tap(find.text('Delete the task').last);
    await settle(tester);
    expect(c.calls.last, 'deleteTask:t1');
    expect(find.text('Task deleted.'), findsOneWidget);
  });

  testWidgets('hours that are not a number are refused, not sent as blank; a blank box is allowed', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectTasksScreen(project: sampleProject()), c);
    await tapKey(tester, 'task-t1');
    // A decimal comma is refused: it would be read as 35.
    await tester.enterText(find.byKey(const Key('task-actual')), '3,5');
    await tester.enterText(find.byKey(const Key('task-estimated')), '-2');
    await tapKey(tester, 'task-save');
    expect(find.text('Enter a number of hours.'), findsNWidgets(2));
    expect(c.calls.where((x) => x.startsWith('saveTask')), isEmpty);

    await tester.enterText(find.byKey(const Key('task-actual')), '');
    await tester.enterText(find.byKey(const Key('task-estimated')), '12.5');
    await tapKey(tester, 'task-save');
    expect(c.calls.last, 'saveTask:pr1:t1');
    expect(c.bodies.last['estimatedHours'], 12.5);
    expect(c.bodies.last['actualHours'], isNull);
  });

  testWidgets('adds a person of the company to the team and takes someone off it', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectTeamScreen(project: sampleProject()), c);
    expect(find.text('Abebe Kebede'), findsOneWidget);
    await tapKey(tester, 'team-add');
    // The only person who can join is already chosen.
    await tapKey(tester, 'member-submit');
    expect(c.calls.last, 'addMember:u2:TEAM_MEMBER');
    expect(find.text('Added to the team.'), findsOneWidget);

    await tapKey(tester, 'member-edit-m1');
    await pick(tester, 'member-role', 'Team member');
    await tapKey(tester, 'member-submit');
    expect(c.calls.last, 'changeMember:m1:TEAM_MEMBER');

    await tapKey(tester, 'member-remove-m1');
    await tester.tap(find.text('Remove').last);
    await settle(tester);
    expect(c.calls.last, 'removeMember:m1');
  });

  testWidgets('waiting for the company admin: the tasks and the team show, nothing can be changed', (tester) async {
    await pumpConstruction(tester, ProjectTasksScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.text('Raise the columns'), findsOneWidget);
    for (final key in ['task-add', 'task-done-t1', 'task-start-t1']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }

    await pumpConstruction(tester, ProjectTeamScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.text('Abebe Kebede'), findsOneWidget);
    for (final key in ['team-add', 'member-edit-m1', 'member-remove-m1']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
  });

  testWidgets('invites someone from outside by their email; an invited person shows as invited and gets no task', (tester) async {
    final c = FakeConstructionService()
      ..teamRows = [
        ...FakeConstructionService().teamRows,
        TeamMember.fromJson({'id': 'm2', 'userId': 'u9', 'name': 'Sami Electric', 'role': 'SUBCONTRACTOR', 'status': 'INVITED', 'outside': true, 'organizationName': 'Sami PLC'}),
      ];
    await pumpConstruction(tester, ProjectTeamScreen(project: sampleProject()), c);
    expect(find.byKey(const Key('member-invited-m2')), findsOneWidget);
    expect(find.byKey(const Key('member-edit-m2')), findsNothing);
    await tapKey(tester, 'team-invite');
    await tester.enterText(find.byKey(const Key('member-email')), 'client@example.com');
    await pick(tester, 'member-role', 'Client');
    await tapKey(tester, 'member-submit');
    expect(c.calls.last, 'invite:client@example.com:CLIENT');
    expect(find.text('Invitation sent. They join once they accept.'), findsOneWidget);

    await pumpConstruction(tester, ProjectTasksScreen(project: sampleProject()), c);
    await tapKey(tester, 'task-add');
    await tapKey(tester, 'task-assignee');
    expect(find.text('Sami Electric'), findsNothing);
  });

  testWidgets('someone from outside sees no money and changes nothing on the project page', (tester) async {
    final c = FakeConstructionService()
      ..projectRows = [
        sampleProject(viewer: {'viewerOutsideRole': 'SUBCONTRACTOR', 'viewerCanChange': false, 'viewerCanSeeMoney': false}),
      ];
    await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), c);
    expect(find.text('You take part as'), findsOneWidget);
    for (final key in ['project-budget', 'project-bills', 'project-change-orders', 'project-orders', 'project-status', 'phase-add']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
    await tapKey(tester, 'project-team');
    expect(find.byKey(const Key('team-invite')), findsNothing);
  });
}
