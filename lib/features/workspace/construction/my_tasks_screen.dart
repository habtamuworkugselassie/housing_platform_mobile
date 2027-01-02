import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'project_detail_screen.dart';
import 'project_tasks_screen.dart';

/// The signed-in person's own tasks in every construction project, as the server lists them:
/// unfinished first, by due date. A task opens its project.
class MyTasksScreen extends ConsumerStatefulWidget {
  const MyTasksScreen({super.key});

  @override
  ConsumerState<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends ConsumerState<MyTasksScreen> {
  List<ProjectTask>? _tasks;

  /// The statuses "Start work" and "Mark done" set: the server's, read through a project's choices.
  Map<String, String> _defaults = const {};
  bool _showDone = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = ref.read(constructionServiceProvider);
      final tasks = await s.myTasks();
      final withProject = tasks.where((t) => t.projectId != null);
      if (_defaults.isEmpty && withProject.isNotEmpty) _defaults = (await s.workChoices(withProject.first.projectId!)).defaults;
      if (mounted) setState(() => _tasks = tasks);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load your tasks.'));
    }
  }

  Future<void> _setStatus(ProjectTask t, String status) async {
    if (t.projectId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(constructionServiceProvider).setTaskStatus(t.projectId!, t.id, status);
      if (mounted) setState(() => _notice = tr('"{1}" is now {2}.').replaceAll('{1}', t.name).replaceAll('{2}', tr(enumLabel(status)).toLowerCase()));
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not change the task.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = ref.watch(membershipReadOnlyProvider);
    final tasks = _tasks;
    final shown = [for (final t in tasks ?? const <ProjectTask>[]) if (_showDone || t.open) t];
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('My tasks'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: tasks == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  PillChoices<bool>(
                    key: const Key('my-tasks-filter'),
                    values: const [false, true],
                    selected: _showDone,
                    label: (all) => all ? 'All' : 'Open',
                    onSelected: (all) => setState(() => _showDone = all),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                      if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
                      if (shown.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Text('No tasks are given to you.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)),
                        )
                      else
                        for (final t in shown)
                          TaskCard(
                            task: t,
                            readOnly: readOnly,
                            busy: _busy,
                            showProject: true,
                            onTap: t.projectId == null
                                ? null
                                : () async {
                                    await Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: t.projectId!)));
                                    if (mounted) _load();
                                  },
                            onStatus: (s) => _setStatus(t, s),
                            startedStatus: _defaults['taskStartedStatus'],
                            doneStatus: _defaults['taskDoneStatus'],
                          ),
                    ]),
                  ),
                ],
              ),
            ),
    );
  }
}
