import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'construction_widgets.dart';

/// The tasks of a project's phases, as on the website's project page: who does what by when, and
/// what is overdue (the server decides that). Tasks go to people on the project's team.
class ProjectTasksScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectTasksScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectTasksScreen> createState() => _ProjectTasksScreenState();
}

class _ProjectTasksScreenState extends ConsumerState<ProjectTasksScreen> {
  List<ProjectTask>? _tasks;
  List<TeamMember> _team = const [];
  WorkChoices _choices = const WorkChoices();
  String _filter = ''; // '', 'open', 'overdue'
  String? _error;
  String? _notice;
  bool _busy = false;

  String get _projectId => widget.project.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = ref.read(constructionServiceProvider);
      final r = await Future.wait([s.tasks(_projectId), s.team(_projectId), s.workChoices(_projectId)]);
      if (mounted) {
        setState(() {
          _tasks = r[0] as List<ProjectTask>;
          _team = r[1] as List<TeamMember>;
          _choices = r[2] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the tasks.'));
    }
  }

  Future<void> _setStatus(ProjectTask t, String status) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(constructionServiceProvider).setTaskStatus(_projectId, t.id, status);
      if (mounted) setState(() => _notice = tr('"{1}" is now {2}.').replaceAll('{1}', t.name).replaceAll('{2}', tr(enumLabel(status)).toLowerCase()));
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not change the task.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _form([ProjectTask? task]) async {
    final saved = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => TaskFormScreen(project: widget.project, team: _team, choices: _choices, tasks: _tasks ?? const [], task: task)),
    );
    if (saved != null && mounted) {
      setState(() => _notice = saved);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final tasks = _tasks;
    final shown = [
      for (final t in tasks ?? const <ProjectTask>[])
        if (_filter == '' || (_filter == 'open' && t.open) || (_filter == 'overdue' && t.overdue)) t
    ];
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('Tasks'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: tasks == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      tr('{1} open · {2} overdue · {3} done')
                          .replaceAll('{1}', '${tasks.where((t) => t.open).length}')
                          .replaceAll('{2}', '${tasks.where((t) => t.overdue).length}')
                          .replaceAll('{3}', '${tasks.where((t) => !t.open).length}'),
                      key: const Key('tasks-summary'),
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  PillChoices<String>(
                    key: const Key('tasks-filter'),
                    values: const ['', 'open', 'overdue'],
                    selected: _filter,
                    label: (f) => f == '' ? 'All' : (f == 'open' ? 'Open' : 'Overdue'),
                    onSelected: (f) => setState(() => _filter = f),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                      if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
                      if (shown.isEmpty)
                        const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('No tasks here.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)))
                      else
                        for (final t in shown)
                          TaskCard(
                              task: t,
                              readOnly: readOnly,
                              busy: _busy,
                              onTap: () => _form(t),
                              onStatus: (st) => _setStatus(t, st),
                              startedStatus: _choices.defaults['taskStartedStatus'],
                              doneStatus: _choices.defaults['taskDoneStatus']),
                    ]),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: readOnly || tasks == null
          ? null
          : Column(mainAxisSize: MainAxisSize.min, children: [
              if (widget.project.phases.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text('Add a phase first: every task belongs to a phase.', key: Key('tasks-need-phase'), style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                ),
              BottomActionBar(children: [
                PrimaryAction(key: const Key('task-add'), label: 'Add a task', icon: LucideIcons.plus, onPressed: widget.project.phases.isEmpty ? null : () => _form()),
              ]),
            ]),
    );
  }
}

/// One task: its phase (or project), who has it, when it is due and how far it is; Start work and
/// Mark done while it is open. Shared by a project's tasks and the person's own tasks.
class TaskCard extends StatelessWidget {
  final ProjectTask task;
  final bool readOnly;
  final bool busy;
  final VoidCallback? onTap;
  final ValueChanged<String> onStatus;

  /// The statuses "Start work" and "Mark done" set: the server's (its /choices defaults).
  final String? startedStatus;
  final String? doneStatus;

  /// My tasks come from every project: they say which.
  final bool showProject;
  const TaskCard(
      {super.key,
      required this.task,
      required this.readOnly,
      required this.busy,
      this.onTap,
      required this.onStatus,
      this.startedStatus,
      this.doneStatus,
      this.showProject = false});

  @override
  Widget build(BuildContext context) {
    final t = task;
    return InkWell(
      key: Key('task-${t.id}'),
      // Reading is not a change: a member who cannot change anything still opens it.
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: workspaceCard(highlighted: t.overdue),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            const SizedBox(width: 8),
            ConstructionStatusChip(t.status),
          ]),
          if (t.parentTaskName != null) ...[
            const SizedBox(height: 2),
            Text(tr('Part of {1}').replaceAll('{1}', t.parentTaskName!), key: Key('task-parent-${t.id}'), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ],
          const SizedBox(height: 4),
          Text(
            [
              if (showProject && t.projectName != null) t.projectName!,
              if (t.phaseName != null) t.phaseName!,
              if (!showProject) t.assigneeName ?? tr('Unassigned'),
              if (t.dueDate != null) tr('Due {1}').replaceAll('{1}', dayText(t.dueDate)),
              tr(enumLabel(t.priority)),
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          if (t.overdue) ...[
            const SizedBox(height: 6),
            TagChip('Overdue', key: Key('task-overdue-${t.id}'), background: const Color(0xFFFEF2F2), foreground: AppTheme.error),
          ],
          const SizedBox(height: 8),
          ProgressLine(t.completionPercentage),
          if (!readOnly && t.open && doneStatus != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              if (t.canStart && startedStatus != null) ...[
                Expanded(
                    child: SecondaryAction(key: Key('task-start-${t.id}'), label: 'Start work', icon: LucideIcons.play, onPressed: busy ? null : () => onStatus(startedStatus!))),
                const SizedBox(width: 10),
              ],
              Expanded(
                  child: PrimaryAction(key: Key('task-done-${t.id}'), label: 'Mark done', icon: LucideIcons.check, onPressed: busy ? null : () => onStatus(doneStatus!))),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Adds or edits a task with the website's fields; the statuses, priorities and people come from
/// the server. Returns the notice to show when it saved or deleted.
class TaskFormScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final List<TeamMember> team;
  final WorkChoices choices;

  /// The project's tasks, for the "Part of" choice.
  final List<ProjectTask> tasks;
  final ProjectTask? task;
  const TaskFormScreen({super.key, required this.project, required this.team, required this.choices, this.tasks = const [], this.task});

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  late final ProjectTask? _t = widget.task;
  late final _name = TextEditingController(text: _t?.name ?? '');
  late final _description = TextEditingController(text: _t?.description ?? '');
  late final _notes = TextEditingController(text: _t?.notes ?? '');
  late final _estimated = TextEditingController(text: _t?.estimatedHours == null ? '' : _num(_t!.estimatedHours!));
  late final _actual = TextEditingController(text: _t?.actualHours == null ? '' : _num(_t!.actualHours!));
  late String? _phaseId = _t?.phaseId ?? (widget.project.phases.length == 1 ? widget.project.phases.first.id : null);
  late String? _assignee = _t?.assignedTo;
  late String? _parent = _t?.parentTaskId;
  late String _priority = _t?.priority ?? widget.choices.defaults['priority'] ?? '';
  late String _status = _t?.status ?? widget.choices.defaults['taskStatus'] ?? '';
  late double _done = (_t?.completionPercentage ?? 0).clamp(0, 100).toDouble();
  late DateTime? _start = _day(_t?.startDate);
  late DateTime? _due = _day(_t?.dueDate);
  bool _saving = false;
  String? _error;
  String? _nameError;
  String? _phaseError;
  String? _estimatedError;
  String? _actualError;

  /// The tasks this one can be part of: top-level ones other than itself.
  List<ProjectTask> get _mains => [for (final x in widget.tasks) if (x.parentTaskId == null && x.id != _t?.id) x];

  // A comma is refused: parseAmount drops it, so "2,5" would be saved as 25 hours.
  static bool _badHours(String text, double? parsed) => text.trim().isNotEmpty && (text.contains(',') || parsed == null || parsed < 0);

  static String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void dispose() {
    for (final c in [_name, _description, _notes, _estimated, _actual]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final estimated = parseAmount(_estimated.text);
    final actual = parseAmount(_actual.text);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name.' : null;
      _phaseError = _phaseId == null ? 'Choose a phase.' : null;
      // A typed value that is not a number is refused, not sent as blank (which would clear it).
      _estimatedError = _badHours(_estimated.text, estimated) ? 'Enter a number of hours.' : null;
      _actualError = _badHours(_actual.text, actual) ? 'Enter a number of hours.' : null;
      _error = [_nameError, _phaseError, _estimatedError, _actualError].any((e) => e != null) ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final body = <String, dynamic>{
      'phaseId': _phaseId,
      'name': _name.text.trim(),
      'description': text(_description),
      'priority': _priority,
      'assignedTo': _assignee,
      'startDate': _start == null ? null : isoDay(_start!),
      'dueDate': _due == null ? null : isoDay(_due!),
      'estimatedHours': estimated,
      'parentTaskId': _parent,
      if (_t != null) ...{
        // Sent only when changed here: a colleague may have moved them since this screen was read.
        if (_status != _t!.status) 'status': _status,
        if (_done.round() != _t!.completionPercentage) 'completionPercentage': _done.round(),
        'actualHours': actual,
        'notes': text(_notes),
      },
    };
    setState(() => _saving = true);
    try {
      await ref.read(constructionServiceProvider).saveTask(widget.project.id, _t?.id, body);
      if (mounted) Navigator.pop(context, _t == null ? tr('Task added.') : tr('Task saved.'));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the task. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final t = _t!;
    final done = await showActionSheet<bool>(
      context,
      key: const Key('task-delete-sheet'),
      title: 'Delete this task?',
      help: (widget.tasks.any((x) => x.parentTaskId == t.id)
              ? tr('"{1}" and its sub-tasks are deleted. This cannot be undone.')
              : tr('"{1}" is deleted. This cannot be undone.'))
          .replaceAll('{1}', t.name),
      submitLabel: 'Delete the task',
      danger: true,
      submit: (_) async {
        await ref.read(constructionServiceProvider).deleteTask(widget.project.id, t.id);
        return true;
      },
    );
    if (done == true && mounted) Navigator.pop(context, tr('Task deleted.'));
  }

  Widget _date(String key, String label, DateTime? value, ValueChanged<DateTime?> set) {
    return InkWell(
      key: Key(key),
      onTap: _saving
          ? null
          : () async {
              final now = DateTime.now();
              final d = await showDatePicker(context: context, initialDate: value ?? now, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 15));
              if (d != null) set(d);
            },
      child: InputDecorator(
        // A date tapped by mistake can be taken away again.
        decoration: orderField(label).copyWith(
          suffixIcon: value != null && !_saving
              ? IconButton(key: Key('$key-clear'), tooltip: trn('Clear'), icon: const Icon(LucideIcons.x, size: 18), onPressed: () => set(null))
              : null,
        ),
        child: Text(value == null ? 'Choose a date' : shortDay(value), style: TextStyle(color: value == null ? AppTheme.textMuted : AppTheme.textPrimary)),
      ),
    );
  }

  static DateTime? _day(String? isoDate) => isoDate == null ? null : DateTime.tryParse(isoDate);

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final people = [for (final m in widget.team) if (!m.invited) (id: m.userId, name: m.name)];
    // Someone who left the team stays on their finished task.
    if (_t?.assignedTo != null && !people.any((p) => p.id == _t!.assignedTo)) people.add((id: _t!.assignedTo!, name: _t!.assigneeName ?? '—'));
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_t == null ? 'New task' : 'Edit task'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (_t != null && !readOnly) IconButton(key: const Key('task-delete'), tooltip: trn('Delete'), icon: const Icon(LucideIcons.trash2), onPressed: _saving ? null : _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(key: const Key('task-name'), controller: _name, enabled: !_saving, decoration: orderField('Task *', error: _nameError)),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('task-phase'),
            initialValue: _phaseId,
            isExpanded: true,
            decoration: orderField('Phase *', error: _phaseError),
            items: [for (final p in widget.project.phases) DropdownMenuItem(value: p.id, child: Text('${p.sequence}. ${p.name}'))],
            onChanged: _saving ? null : (v) => setState(() => _phaseId = v),
          ),
          // One level of sub-tasks: a main task is a top-level one, and a task with sub-tasks stays one.
          if (_mains.isNotEmpty && !widget.tasks.any((x) => _t != null && x.parentTaskId == _t!.id)) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              key: const Key('task-parent'),
              initialValue: _mains.any((m) => m.id == _parent) ? _parent : null,
              isExpanded: true,
              decoration: orderField('Part of'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('A main task')),
                for (final m in _mains) DropdownMenuItem<String?>(value: m.id, child: Text(m.name)),
              ],
              onChanged: _saving ? null : (v) => setState(() => _parent = v),
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            key: const Key('task-assignee'),
            initialValue: _assignee,
            isExpanded: true,
            decoration: orderField('Assigned to'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
              for (final p in people) DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
            ],
            onChanged: _saving ? null : (v) => setState(() => _assignee = v),
          ),
          if (widget.team.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Add people to the project\'s team to give them tasks.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                key: const Key('task-priority'),
                initialValue: widget.choices.priorities.contains(_priority) ? _priority : null,
                isExpanded: true,
                decoration: orderField('Priority'),
                items: [for (final v in widget.choices.priorities) DropdownMenuItem(value: v, child: Text(enumLabel(v)))],
                onChanged: _saving ? null : (v) => setState(() => _priority = v ?? _priority),
              ),
            ),
            if (_t != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: const Key('task-status'),
                  initialValue: widget.choices.taskStatuses.contains(_status) ? _status : null,
                  isExpanded: true,
                  decoration: orderField('Status'),
                  items: [for (final v in widget.choices.taskStatuses) DropdownMenuItem(value: v, child: Text(enumLabel(v)))],
                  onChanged: _saving ? null : (v) => setState(() => _status = v ?? _status),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _date('task-start', 'Start date', _start, (d) => setState(() => _start = d))),
            const SizedBox(width: 10),
            Expanded(child: _date('task-due', 'Due date', _due, (d) => setState(() => _due = d))),
          ]),
          if (_t != null) ...[
            const SizedBox(height: 12),
            Text('${tr('Done')}: ${_done.round()}%', style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            Slider(key: const Key('task-done-slider'), value: _done, min: 0, max: 100, divisions: 20, label: '${_done.round()}%', onChanged: _saving ? null : (v) => setState(() => _done = v)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                key: const Key('task-estimated'),
                controller: _estimated,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: orderField('Estimated hours', error: _estimatedError),
              ),
            ),
            if (_t != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  key: const Key('task-actual'),
                  controller: _actual,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: orderField('Actual hours', error: _actualError),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 12),
          TextField(key: const Key('task-description'), controller: _description, enabled: !_saving, minLines: 2, maxLines: 4, decoration: orderField('Description')),
          if (_t != null) ...[
            const SizedBox(height: 12),
            TextField(controller: _notes, enabled: !_saving, minLines: 2, maxLines: 4, decoration: orderField('Notes')),
          ],
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
          BottomActionBar(children: [
            PrimaryAction(key: const Key('task-save'), label: _t == null ? 'Add the task' : 'Save', loading: _saving, onPressed: readOnly ? null : _save),
          ]),
        ],
      ),
    );
  }
}

/// A project's team: people of the project's own company. Tasks are given to them.
class ProjectTeamScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectTeamScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectTeamScreen> createState() => _ProjectTeamScreenState();
}

class _ProjectTeamScreenState extends ConsumerState<ProjectTeamScreen> {
  List<TeamMember>? _team;
  List<TeamCandidate> _candidates = const [];
  WorkChoices _choices = const WorkChoices();
  String? _error;
  String? _notice;

  String get _projectId => widget.project.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = ref.read(constructionServiceProvider);
      final r = await Future.wait([s.team(_projectId), s.teamCandidates(_projectId), s.workChoices(_projectId)]);
      if (mounted) {
        setState(() {
          _team = r[0] as List<TeamMember>;
          _candidates = r[1] as List<TeamCandidate>;
          _choices = r[2] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the team.'));
    }
  }

  Future<void> _member([TeamMember? member]) async {
    final s = ref.read(constructionServiceProvider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _MemberSheet(
        member: member,
        candidates: _candidates,
        roles: member?.outside == true ? _choices.outsideTeamRoles : _choices.teamRoles,
        defaultRole: _choices.defaults['teamRole'],
        submit: (userId, role) =>
            member == null ? s.addTeamMember(_projectId, userId: userId!, role: role) : s.changeTeamMember(_projectId, member, role: role),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _notice = member == null ? tr('Added to the team.') : tr('Role changed.'));
      _load();
    }
  }

  Future<void> _invite() async {
    final s = ref.read(constructionServiceProvider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _MemberSheet(
        invite: true,
        candidates: const [],
        roles: _choices.outsideTeamRoles,
        defaultRole: '',
        submit: (email, role) => s.inviteToTeam(_projectId, email: email!, role: role),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _notice = tr('Invitation sent. They join once they accept.'));
      _load();
    }
  }

  Future<void> _remove(TeamMember m) async {
    final done = await showActionSheet<bool>(
      context,
      key: const Key('member-remove-sheet'),
      title: m.invited ? 'Cancel the invitation?' : 'Take this person off the team?',
      help: m.invited ? m.name : tr('{1} leaves the team. Their unfinished tasks become unassigned.').replaceAll('{1}', m.name),
      submitLabel: m.invited ? 'Cancel invitation' : 'Remove',
      danger: true,
      submit: (_) async {
        await ref.read(constructionServiceProvider).removeTeamMember(_projectId, m.id);
        return true;
      },
    );
    if (done == true && mounted) {
      setState(() => _notice = tr('{1} is no longer on the team.').replaceAll('{1}', m.name));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final team = _team;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('Team'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: team == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const Text("People working on this project: your company's and those invited from outside. Tasks are given to them.",
                      style: TextStyle(color: AppTheme.textSecondary)),
                  const SizedBox(height: 12),
                  if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                  if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
                  if (team.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('No one is on the team yet.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)))
                  else
                    for (final m in team)
                      Container(
                        key: Key('member-${m.id}'),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: workspaceCard(),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                          const SizedBox(height: 2),
                          Text([tr(enumLabel(m.role)), if (m.organizationName != null) m.organizationName!, if (m.email != null) m.email!].join(' · '),
                              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                          if (m.invited) ...[const SizedBox(height: 6), TagChip('Invited', key: Key('member-invited-${m.id}'))],
                          if (!readOnly) ...[
                            const SizedBox(height: 10),
                            Row(children: [
                              if (!m.invited) ...[
                                Expanded(child: SecondaryAction(key: Key('member-edit-${m.id}'), label: 'Change role', icon: LucideIcons.userCog, onPressed: () => _member(m))),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                  child: SecondaryAction(
                                      key: Key('member-remove-${m.id}'),
                                      label: m.invited ? 'Cancel invitation' : 'Remove',
                                      icon: LucideIcons.userMinus,
                                      onPressed: () => _remove(m))),
                            ]),
                          ],
                        ]),
                      ),
                  if (!readOnly && _candidates.isEmpty)
                    const Text('Everyone in your company is already on the team.', key: Key('team-everyone'), style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                ],
              ),
            ),
      bottomNavigationBar: readOnly || team == null
          ? null
          : BottomActionBar(children: [
              PrimaryAction(key: const Key('team-add'), label: 'Add a person', icon: LucideIcons.userPlus, onPressed: _candidates.isEmpty ? null : () => _member()),
              SecondaryAction(key: const Key('team-invite'), label: 'Invite from outside', icon: LucideIcons.send, onPressed: _invite),
            ]),
    );
  }
}

/// Picks a person (when adding) and their role, and saves; a failure stays in the sheet.
class _MemberSheet extends StatefulWidget {
  final TeamMember? member;
  final List<TeamCandidate> candidates;
  final List<String> roles;

  /// The role a new member starts at: the server's.
  final String? defaultRole;
  /// Inviting someone from outside: their account's email is typed, and [submit] gets it.
  final bool invite;
  final Future<void> Function(String? userId, String role) submit;
  const _MemberSheet({this.member, required this.candidates, required this.roles, this.defaultRole, this.invite = false, required this.submit});

  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  late String? _userId = widget.candidates.length == 1 ? widget.candidates.first.userId : null;
  late String _role = widget.member?.role ?? widget.defaultRole ?? '';
  final _email = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }
  String? _error;

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(widget.invite ? _email.text.trim() : _userId, _role);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.member == null && !widget.invite;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.invite ? 'Invite from outside' : (adding ? 'Add a person to the team' : 'Change the role'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          if (widget.member != null) ...[const SizedBox(height: 4), Text(widget.member!.name, style: const TextStyle(color: AppTheme.textSecondary))],
          if (widget.invite) ...[
            const SizedBox(height: 4),
            const Text(
                'A subcontractor, a consultant or the client, by the email of their account on the platform. They are told in their notifications and join once they accept.',
                style: TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 12),
            TextField(
              key: const Key('member-email'),
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: orderField('Email of their account *'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 14),
          if (adding) ...[
            DropdownButtonFormField<String>(
              key: const Key('member-person'),
              initialValue: _userId,
              isExpanded: true,
              decoration: orderField('Person *'),
              items: [
                for (final c in widget.candidates) DropdownMenuItem(value: c.userId, child: Text(c.email == null ? c.name : '${c.name} (${c.email})')),
              ],
              onChanged: _busy ? null : (v) => setState(() => _userId = v),
            ),
            const SizedBox(height: 12),
          ],
          DropdownButtonFormField<String>(
            key: const Key('member-role'),
            initialValue: widget.roles.contains(_role) ? _role : null,
            isExpanded: true,
            decoration: orderField('Role'),
            items: [for (final r in widget.roles) DropdownMenuItem(value: r, child: Text(enumLabel(r)))],
            onChanged: _busy ? null : (v) => setState(() => _role = v ?? _role),
          ),
          if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
          const SizedBox(height: 14),
          PrimaryAction(
            key: const Key('member-submit'),
            label: widget.invite ? 'Send the invitation' : (adding ? 'Add to the team' : 'Save the role'),
            loading: _busy,
            onPressed: (adding && _userId == null) || (widget.invite && (_email.text.trim().isEmpty || _role.isEmpty)) ? null : _go,
          ),
        ]),
      ),
    );
  }
}
