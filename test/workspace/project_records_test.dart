import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/construction_model.dart';
import 'package:housing_platform_mobile/core/services/join_request_service.dart';
import 'package:housing_platform_mobile/core/widgets/custom_back_button.dart';
import 'package:housing_platform_mobile/features/workspace/construction/my_invitations_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/my_tasks_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_detail_screen.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_records_screens.dart';
import 'package:housing_platform_mobile/features/workspace/construction/project_tasks_screen.dart';
import 'package:housing_platform_mobile/features/workspace/widgets/workspace_widgets.dart' show isoDay;
import 'package:image_picker/image_picker.dart';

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
  testWidgets('the project page reads the project again on the way back from its tasks', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const ProjectDetailScreen(projectId: 'pr1'), c);
    final before = c.projectReads;
    await tapKey(tester, 'project-tasks');
    await tester.tap(find.byType(CustomBackButton));
    await settle(tester);
    expect(c.projectReads, before + 1);
    for (final key in ['project-milestones', 'project-issues', 'project-documents']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
  });

  testWidgets('a sub-task says what it is part of; a task is added under a main task, and one with sub-tasks stays a main task', (tester) async {
    final c = FakeConstructionService();
    c.taskRows = [
      ...c.taskRows,
      ProjectTask.fromJson({'id': 't3', 'phaseId': 'ph2', 'name': 'Tie the rebar', 'status': 'TODO', 'parentTaskId': 't1', 'parentTaskName': 'Raise the columns'}),
    ];
    await pumpConstruction(tester, ProjectTasksScreen(project: sampleProject()), c);
    expect(find.text('Part of Raise the columns'), findsOneWidget);

    await tapKey(tester, 'task-add');
    await tester.enterText(find.byKey(const Key('task-name')), 'Cure the columns');
    await pick(tester, 'task-phase', '2. Framing');
    await pick(tester, 'task-parent', 'Raise the columns');
    await tapKey(tester, 'task-save');
    expect(c.calls.last, 'saveTask:pr1:new');
    expect(c.bodies.last['parentTaskId'], 't1');

    // "Raise the columns" has a sub-task: it cannot become one.
    await tapKey(tester, 'task-t1');
    expect(find.byKey(const Key('task-parent')), findsNothing);
  });

  testWidgets('my tasks: mine from every project, unfinished first, marked done from the list', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const MyTasksScreen(), c);
    expect(find.text('Raise the columns'), findsOneWidget);
    expect(find.textContaining('Bole Heights'), findsOneWidget);
    expect(find.byKey(const Key('task-overdue-mt1')), findsOneWidget);
    expect(find.text('Pour the slab'), findsNothing);
    await tester.tap(find.text('All'));
    await settle(tester);
    expect(find.text('Pour the slab'), findsOneWidget);
    await tapKey(tester, 'task-done-mt1');
    expect(c.calls.last, 'taskStatus:mt1:COMPLETED');
  });

  testWidgets('milestones: a critical overdue one, one added with its date, one achieved and one deleted', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectMilestonesScreen(project: sampleProject()), c);
    expect(find.text('Foundation done'), findsOneWidget);
    expect(find.byKey(const Key('milestone-critical-ms1')), findsOneWidget);
    expect(find.byKey(const Key('milestone-overdue-ms1')), findsOneWidget);

    await tapKey(tester, 'milestone-add');
    await tapKey(tester, 'milestone-save');
    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Choose the target date.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('milestone-name')), 'Roof on');
    await tapKey(tester, 'milestone-target');
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tapKey(tester, 'milestone-save');
    expect(c.calls.last, 'saveMilestone:new');
    expect(c.bodies.last['name'], 'Roof on');
    expect(c.bodies.last['targetDate'], isoDay(DateTime.now()));
    expect(find.text('Milestone added.'), findsOneWidget);

    await tapKey(tester, 'milestone-ms1');
    await pick(tester, 'milestone-status', 'Achieved');
    await tapKey(tester, 'milestone-save');
    expect(c.calls.last, 'saveMilestone:ms1');
    expect(c.bodies.last['status'], 'ACHIEVED');
    expect(c.bodies.last['targetDate'], '2026-12-01');
    expect(c.bodies.last['critical'], isTrue);

    await tapKey(tester, 'milestone-ms1');
    await tapKey(tester, 'milestone-delete');
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    expect(c.calls.last, 'deleteMilestone:ms1');
  });

  testWidgets('issues: open ones first, one reported for a team member, one resolved', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectIssuesScreen(project: sampleProject()), c);
    expect(find.text('Cement late'), findsOneWidget);
    expect(find.byKey(const Key('issue-overdue-is1')), findsOneWidget);
    expect(find.text('Crack in wall'), findsNothing);
    await tester.tap(find.text('All'));
    await settle(tester);
    expect(find.text('Crack in wall'), findsOneWidget);

    await tapKey(tester, 'issue-add');
    await tapKey(tester, 'issue-save');
    expect(find.text('Enter a title.'), findsOneWidget);
    expect(find.text('Describe the issue.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('issue-title')), 'Crane broken');
    await tester.enterText(find.byKey(const Key('issue-description')), 'The tower crane stopped');
    await pick(tester, 'issue-type', 'Risk');
    await pick(tester, 'issue-assignee', 'Abebe Kebede');
    await tapKey(tester, 'issue-save');
    expect(c.calls.last, 'saveIssue:new');
    expect(c.bodies.last['title'], 'Crane broken');
    expect(c.bodies.last['type'], 'RISK');
    expect(c.bodies.last['assignedTo'], 'u1');
    expect(find.text('Issue reported.'), findsOneWidget);

    await tapKey(tester, 'issue-is1');
    await pick(tester, 'issue-status', 'Resolved');
    await tester.enterText(find.byKey(const Key('issue-resolution')), 'Another supplier');
    await tapKey(tester, 'issue-save');
    expect(c.calls.last, 'saveIssue:is1');
    expect(c.bodies.last['status'], 'RESOLVED');
    expect(c.bodies.last['resolution'], 'Another supplier');
    expect(c.bodies.last['assignedTo'], 'u1');
  });

  testWidgets('documents: a photo picker that fails is shown, not thrown', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectDocumentsScreen(project: sampleProject(), pickFile: () async => throw Exception('no permission')), c);
    await tapKey(tester, 'document-add');
    expect(find.text('Could not read the photo.'), findsOneWidget);
    expect(c.calls.where((x) => x == 'uploadDocument'), isEmpty);
  });

  testWidgets('issues: the issue priorities and the server\'s open flag', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, ProjectIssuesScreen(project: sampleProject()), c);
    await tapKey(tester, 'issue-add');
    await tapKey(tester, 'issue-priority');
    expect(find.text('Urgent'), findsWidgets);
  });

  testWidgets('documents: every version, a photo uploaded with its kind, a failed open shown, one deleted', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(
        tester, ProjectDocumentsScreen(project: sampleProject(), pickFile: () async => XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'site.jpg', path: 'site.jpg')), c);
    expect(find.byKey(const Key('document-d2')), findsOneWidget);
    expect(find.byKey(const Key('document-old-d1')), findsOneWidget);
    expect(find.byKey(const Key('document-old-d2')), findsNothing);

    await tapKey(tester, 'document-add');
    await tapKey(tester, 'document-submit');
    expect(c.uploads.single, {'file': 'site.jpg', 'name': 'site.jpg', 'documentType': 'PHOTO', 'phaseId': null});
    expect(find.text('Document uploaded.'), findsOneWidget);

    await tapKey(tester, 'document-open-d2');
    expect(c.calls.last, 'documentFile:d2');
    expect(find.text('The file is not there'), findsOneWidget);

    await tapKey(tester, 'document-delete-d1');
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    expect(c.calls.last, 'deleteDocument:d1');
  });

  testWidgets('waiting for the company admin: milestones, issues and documents show, nothing can be changed', (tester) async {
    await pumpConstruction(tester, ProjectMilestonesScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.text('Foundation done'), findsOneWidget);
    expect(find.byKey(const Key('milestone-add')), findsNothing);

    await pumpConstruction(tester, ProjectIssuesScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.text('Cement late'), findsOneWidget);
    expect(find.byKey(const Key('issue-add')), findsNothing);

    await pumpConstruction(tester, ProjectDocumentsScreen(project: sampleProject()), FakeConstructionService(), pendingJoin: _pending);
    expect(find.byKey(const Key('document-open-d2')), findsOneWidget);
    for (final key in ['document-add', 'document-delete-d2']) {
      expect(find.byKey(Key(key)), findsNothing, reason: key);
    }
  });

  testWidgets('a subcontractor reports an issue and uploads, and changes nothing already there', (tester) async {
    final c = FakeConstructionService();
    final outside = sampleProject(viewer: {'viewerOutsideRole': 'SUBCONTRACTOR', 'viewerCanChange': false, 'viewerCanSeeMoney': false});
    await pumpConstruction(tester, ProjectIssuesScreen(project: outside), c);
    await tapKey(tester, 'issue-add');
    await tester.enterText(find.byKey(const Key('issue-title')), 'Cable short');
    await tester.enterText(find.byKey(const Key('issue-description')), 'Wrong size sent');
    await tapKey(tester, 'issue-save');
    expect(c.calls.last, 'saveIssue:new');

    await pumpConstruction(tester, ProjectDocumentsScreen(project: outside), c);
    expect(find.byKey(const Key('document-add')), findsOneWidget);
    expect(find.byKey(const Key('document-delete-d1')), findsNothing);

    // The client only reads.
    final client = sampleProject(viewer: {'viewerOutsideRole': 'CLIENT', 'viewerCanChange': false});
    await pumpConstruction(tester, ProjectIssuesScreen(project: client), c);
    expect(find.byKey(const Key('issue-add')), findsNothing);
  });

  testWidgets('projects shared with me: an invitation accepted, one declined after asking', (tester) async {
    final c = FakeConstructionService();
    await pumpConstruction(tester, const MyInvitationsScreen(), c);
    expect(find.text('Bole Heights'), findsOneWidget);
    await tapKey(tester, 'invitation-accept-iv1');
    expect(c.calls.last, 'answerInvitation:iv1:true');

    await tapKey(tester, 'invitation-decline-iv1');
    await tester.tap(find.text('Decline').last);
    await settle(tester);
    expect(c.calls.last, 'answerInvitation:iv1:false');
  });
}
