import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/services/seller_service.dart' show UploadFile;
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart' show SectionTitle;
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../../purchase/widgets/purchase_payment_widgets.dart' show openFileAt;
import '../widgets/workspace_widgets.dart';
import 'construction_widgets.dart';

part 'project_control_screens.dart';
part 'project_boq_screens.dart';

// A project's milestones, issues and documents (and, in project_control_screens.dart, its site
// log, change orders, budget and schedule), as on the website's project page. The values of
// their statuses, types and kinds come from the server (`WorkChoices`).

const _overdueBg = Color(0xFFFEF2F2);

/// A date picked from a calendar. [last] is the last day offered (today for a day that has
/// happened); with [onClear] a date once set can be taken away again.
Widget _dateField(BuildContext context, String key, String label, DateTime? value, bool enabled, ValueChanged<DateTime> set,
    {DateTime? last, VoidCallback? onClear}) {
  return InkWell(
    key: Key(key),
    onTap: !enabled
        ? null
        : () async {
            final now = DateTime.now();
            final end = last ?? DateTime(now.year + 15);
            final start = value != null && value.isAfter(end) ? end : (value ?? (now.isAfter(end) ? end : now));
            final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(now.year - 5), lastDate: end);
            if (d != null) set(d);
          },
    child: InputDecorator(
      decoration: orderField(label).copyWith(
        suffixIcon: value != null && onClear != null && enabled
            ? IconButton(key: Key('$key-clear'), tooltip: trn('Clear'), icon: const Icon(LucideIcons.x, size: 18), onPressed: onClear)
            : null,
      ),
      child: Text(value == null ? 'Choose a date' : shortDay(value), style: TextStyle(color: value == null ? AppTheme.textMuted : AppTheme.textPrimary)),
    ),
  );
}

DateTime? _day(String? isoDate) => isoDate == null ? null : DateTime.tryParse(isoDate);
String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

Widget _choice(String key, String label, String? value, List<String> values, bool enabled, ValueChanged<String?> set) {
  return DropdownButtonFormField<String?>(
    key: Key(key),
    initialValue: values.contains(value) ? value : null,
    isExpanded: true,
    decoration: orderField(label),
    items: [
      for (final v in values) DropdownMenuItem<String?>(value: v, child: Text(enumLabel(v))),
    ],
    onChanged: enabled ? set : null,
  );
}

Widget _phaseChoice(ConstructionProject project, String? value, bool enabled, ValueChanged<String?> set) {
  return DropdownButtonFormField<String?>(
    key: const Key('record-phase'),
    initialValue: project.phases.any((p) => p.id == value) ? value : null,
    isExpanded: true,
    decoration: orderField('Phase'),
    items: [
      const DropdownMenuItem<String?>(value: null, child: Text('The whole project')),
      for (final p in project.phases) DropdownMenuItem<String?>(value: p.id, child: Text('${p.sequence}. ${p.name}')),
    ],
    onChanged: enabled ? set : null,
  );
}

Future<bool> _confirmDelete(BuildContext context, String key, String title, String help, Future<void> Function() delete) async {
  final done = await showActionSheet<bool>(
    context,
    key: Key(key),
    title: title,
    help: help,
    submitLabel: 'Delete',
    danger: true,
    submit: (_) async {
      await delete();
      return true;
    },
  );
  return done == true;
}

/// A list screen's frame: loading, a failure, a notice, the rows, and the add button.
class _RecordList extends StatelessWidget {
  final String title;
  final bool loaded;
  final String? error;
  final String? notice;
  final String message;
  final List<Widget> rows;
  final Future<void> Function() onRefresh;
  final Widget? header;
  final Widget? addButton;
  const _RecordList({
    required this.title,
    required this.loaded,
    this.error,
    this.notice,
    required this.message,
    required this.rows,
    required this.onRefresh,
    this.header,
    this.addButton,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: Text(title), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: !loaded
          ? (error != null ? LoadErrorView(message: error, onRetry: onRefresh) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: onRefresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                children: [
                  if (header != null) header!,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (error != null) ...[InlineError(error!), const SizedBox(height: 10)],
                      if (notice != null) ...[InlineNotice(notice!), const SizedBox(height: 10)],
                      if (rows.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
                        )
                      else
                        ...rows,
                    ]),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: addButton == null ? null : BottomActionBar(children: [addButton!]),
    );
  }
}

/// A record's row: a title with its status, a line of facts, and tags.
Widget _recordCard({required Key key, required String title, String? status, required String facts, List<Widget> tags = const [], bool highlighted = false, VoidCallback? onTap, Widget? footer}) {
  return InkWell(
    key: key,
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(highlighted: highlighted),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
          if (status != null) ...[const SizedBox(width: 8), ConstructionStatusChip(status)],
        ]),
        const SizedBox(height: 4),
        Text(facts, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        if (tags.isNotEmpty) ...[const SizedBox(height: 6), Wrap(spacing: 6, runSpacing: 6, children: tags)],
        if (footer != null) ...[const SizedBox(height: 10), footer],
      ]),
    ),
  );
}

// ---------------------------------------------------------------- milestones

/// A project's key dates, by target date; the server says which are overdue.
class ProjectMilestonesScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectMilestonesScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectMilestonesScreen> createState() => _ProjectMilestonesScreenState();
}

class _ProjectMilestonesScreenState extends ConsumerState<ProjectMilestonesScreen> {
  List<ProjectMilestone>? _rows;
  WorkChoices _choices = const WorkChoices();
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
      final r = await Future.wait([s.milestones(widget.project.id), s.workChoices(widget.project.id)]);
      if (mounted) {
        setState(() {
          _rows = r[0] as List<ProjectMilestone>;
          _choices = r[1] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the milestones.'));
    }
  }

  Future<void> _form([ProjectMilestone? m]) async {
    final saved = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => MilestoneFormScreen(project: widget.project, choices: _choices, milestone: m)));
    if (saved != null && mounted) {
      setState(() => _notice = saved);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    return _RecordList(
      title: 'Milestones',
      loaded: _rows != null,
      error: _error,
      notice: _notice,
      message: 'No milestones yet.',
      onRefresh: _load,
      rows: [
        for (final m in _rows ?? const <ProjectMilestone>[])
          _recordCard(
            key: Key('milestone-${m.id}'),
            title: m.name,
            status: m.status,
            highlighted: m.overdue,
            facts: [
              tr('Target {1}').replaceAll('{1}', dayText(m.targetDate)),
              if (m.actualDate != null) tr('Reached {1}').replaceAll('{1}', dayText(m.actualDate)),
              if (m.phaseName != null) m.phaseName!,
            ].join(' · '),
            tags: [
              if (m.critical) TagChip('Critical', key: Key('milestone-critical-${m.id}'), background: const Color(0xFFFEF3C7), foreground: AppTheme.goldText),
              if (m.overdue) TagChip('Overdue', key: Key('milestone-overdue-${m.id}'), background: _overdueBg, foreground: AppTheme.error),
            ],
            // Reading is not a change: the form opens with its fields locked for a read-only member.
            onTap: () => _form(m),
          ),
      ],
      addButton: readOnly ? null : PrimaryAction(key: const Key('milestone-add'), label: 'Add a milestone', icon: LucideIcons.plus, onPressed: () => _form()),
    );
  }
}

/// Adds or edits a milestone. Returns the notice to show when it saved or deleted.
class MilestoneFormScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final WorkChoices choices;
  final ProjectMilestone? milestone;
  const MilestoneFormScreen({super.key, required this.project, required this.choices, this.milestone});

  @override
  ConsumerState<MilestoneFormScreen> createState() => _MilestoneFormScreenState();
}

class _MilestoneFormScreenState extends ConsumerState<MilestoneFormScreen> {
  late final ProjectMilestone? _m = widget.milestone;
  late final _name = TextEditingController(text: _m?.name ?? '');
  late final _description = TextEditingController(text: _m?.description ?? '');
  late final _notes = TextEditingController(text: _m?.notes ?? '');
  late DateTime? _target = _day(_m?.targetDate);
  late DateTime? _actual = _day(_m?.actualDate);
  late String? _status = _m?.status;
  late String? _phaseId = _m?.phaseId;
  late bool _critical = _m?.critical ?? false;
  bool _saving = false;
  String? _error;
  String? _nameError;
  String? _targetError;

  @override
  void dispose() {
    for (final c in [_name, _description, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name.' : null;
      _targetError = _target == null ? 'Choose the target date.' : null;
      _error = _nameError != null || _targetError != null ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _text(_description),
      'targetDate': isoDay(_target!),
      'actualDate': _actual == null ? null : isoDay(_actual!),
      'status': _status,
      'phaseId': _phaseId,
      'critical': _critical,
      'notes': _text(_notes),
    };
    setState(() => _saving = true);
    try {
      await ref.read(constructionServiceProvider).saveMilestone(widget.project.id, _m?.id, body);
      if (mounted) Navigator.pop(context, _m == null ? tr('Milestone added.') : tr('Milestone saved.'));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the milestone. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final m = _m!;
    final deleted = await _confirmDelete(context, 'milestone-delete-sheet', 'Delete this milestone?', tr('"{1}" is deleted. This cannot be undone.').replaceAll('{1}', m.name),
        () => ref.read(constructionServiceProvider).deleteMilestone(widget.project.id, m.id));
    if (deleted && mounted) Navigator.pop(context, tr('Milestone deleted.'));
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final on = !_saving && !readOnly;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_m == null ? 'New milestone' : 'Edit milestone'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (_m != null && !readOnly) IconButton(key: const Key('milestone-delete'), tooltip: trn('Delete'), icon: const Icon(LucideIcons.trash2), onPressed: on ? _delete : null),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(key: const Key('milestone-name'), controller: _name, enabled: on, decoration: orderField('Milestone *', error: _nameError)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _dateField(context, 'milestone-target', 'Target date *', _target, on, (d) => setState(() => _target = d)),
                if (_targetError != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_targetError!, style: const TextStyle(fontSize: 12, color: AppTheme.error))),
              ]),
            ),
            const SizedBox(width: 10),
            // A day that has happened, and one that can be taken away again.
            Expanded(
                child: _dateField(context, 'milestone-actual', 'Reached on', _actual, on, (d) => setState(() => _actual = d),
                    last: DateTime.now(), onClear: () => setState(() => _actual = null))),
          ]),
          const SizedBox(height: 12),
          _choice('milestone-status', 'Status', _status, widget.choices.milestoneStatuses, on, (v) => setState(() => _status = v)),
          const SizedBox(height: 12),
          _phaseChoice(widget.project, _phaseId, on, (v) => setState(() => _phaseId = v)),
          SwitchListTile(
            key: const Key('milestone-critical'),
            contentPadding: EdgeInsets.zero,
            value: _critical,
            title: const Text('Critical'),
            subtitle: const Text('The project is late if this date is missed.'),
            onChanged: on ? (v) => setState(() => _critical = v) : null,
          ),
          TextField(controller: _description, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Description')),
          const SizedBox(height: 12),
          TextField(controller: _notes, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Notes')),
        ],
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
        BottomActionBar(children: [
          PrimaryAction(key: const Key('milestone-save'), label: _m == null ? 'Add the milestone' : 'Save', loading: _saving, onPressed: readOnly ? null : _save),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- issues and risks

/// A project's issues, risks, blockers and change requests, newest first.
class ProjectIssuesScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectIssuesScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectIssuesScreen> createState() => _ProjectIssuesScreenState();
}

class _ProjectIssuesScreenState extends ConsumerState<ProjectIssuesScreen> {
  bool get _outsiderMayAdd => !ref.watch(membershipReadOnlyProvider) && widget.project.outsiderMayAdd;

  List<ProjectIssue>? _rows;
  List<TeamMember> _team = const [];
  WorkChoices _choices = const WorkChoices();
  bool _openOnly = true;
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
      final id = widget.project.id;
      final r = await Future.wait([s.issues(id), s.team(id), s.workChoices(id)]);
      if (mounted) {
        setState(() {
          _rows = r[0] as List<ProjectIssue>;
          _team = r[1] as List<TeamMember>;
          _choices = r[2] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the issues.'));
    }
  }

  Future<void> _form([ProjectIssue? i]) async {
    final saved = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => IssueFormScreen(project: widget.project, team: _team, choices: _choices, issue: i)));
    if (saved != null && mounted) {
      setState(() => _notice = saved);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final rows = [for (final i in _rows ?? const <ProjectIssue>[]) if (!_openOnly || i.open) i];
    return _RecordList(
      title: 'Issues and risks',
      loaded: _rows != null,
      error: _error,
      notice: _notice,
      message: 'No issues here.',
      onRefresh: _load,
      header: PillChoices<bool>(
        key: const Key('issues-filter'),
        values: const [true, false],
        selected: _openOnly,
        label: (open) => open ? 'Open' : 'All',
        onSelected: (open) => setState(() => _openOnly = open),
      ),
      rows: [
        for (final i in rows)
          _recordCard(
            key: Key('issue-${i.id}'),
            title: i.title,
            status: i.status,
            highlighted: i.overdue,
            facts: [
              tr(enumLabel(i.type)),
              tr('{1} severity').replaceAll('{1}', tr(enumLabel(i.severity))),
              i.assigneeName ?? tr('Unassigned'),
              if (i.dueDate != null) tr('Due {1}').replaceAll('{1}', dayText(i.dueDate)),
            ].join(' · '),
            tags: [
              if (i.overdue) TagChip('Overdue', key: Key('issue-overdue-${i.id}'), background: _overdueBg, foreground: AppTheme.error),
            ],
            onTap: () => _form(i),
          ),
      ],
      // Someone from outside (not the client) still reports an issue.
      addButton: readOnly && !_outsiderMayAdd ? null : PrimaryAction(key: const Key('issue-add'), label: 'Report an issue', icon: LucideIcons.plus, onPressed: () => _form()),
    );
  }
}

/// Reports or edits an issue; it is given only to people on the project's team.
class IssueFormScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final List<TeamMember> team;
  final WorkChoices choices;
  final ProjectIssue? issue;
  const IssueFormScreen({super.key, required this.project, required this.team, required this.choices, this.issue});

  @override
  ConsumerState<IssueFormScreen> createState() => _IssueFormScreenState();
}

class _IssueFormScreenState extends ConsumerState<IssueFormScreen> {
  late final ProjectIssue? _i = widget.issue;
  late final _title = TextEditingController(text: _i?.title ?? '');
  late final _description = TextEditingController(text: _i?.description ?? '');
  late final _impact = TextEditingController(text: _i?.impact ?? '');
  late final _mitigation = TextEditingController(text: _i?.mitigationPlan ?? '');
  late final _resolution = TextEditingController(text: _i?.resolution ?? '');
  late String? _type = _i?.type ?? widget.choices.defaults['issueType'];
  late String? _severity = _i?.severity ?? widget.choices.defaults['issueSeverity'];
  late String? _priority = _i?.priority ?? widget.choices.defaults['issuePriority'];
  late String? _status = _i?.status;
  late String? _phaseId = _i?.phaseId;
  late String? _assignee = _i?.assignedTo;
  late DateTime? _due = _day(_i?.dueDate);
  bool _saving = false;
  String? _error;
  String? _titleError;
  String? _descriptionError;

  @override
  void dispose() {
    for (final c in [_title, _description, _impact, _mitigation, _resolution]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Enter a title.' : null;
      _descriptionError = _description.text.trim().isEmpty ? 'Describe the issue.' : null;
      _error = _titleError != null || _descriptionError != null ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'type': _type,
      'severity': _severity,
      'priority': _priority,
      'status': _status,
      'phaseId': _phaseId,
      'assignedTo': _assignee,
      'dueDate': _due == null ? null : isoDay(_due!),
      'impact': _text(_impact),
      'mitigationPlan': _text(_mitigation),
      'resolution': _text(_resolution),
    };
    setState(() => _saving = true);
    try {
      await ref.read(constructionServiceProvider).saveIssue(widget.project.id, _i?.id, body);
      if (mounted) Navigator.pop(context, _i == null ? tr('Issue reported.') : tr('Issue saved.'));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the issue. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final i = _i!;
    final deleted = await _confirmDelete(context, 'issue-delete-sheet', 'Delete this issue?', tr('"{1}" is deleted. This cannot be undone.').replaceAll('{1}', i.title),
        () => ref.read(constructionServiceProvider).deleteIssue(widget.project.id, i.id));
    if (deleted && mounted) Navigator.pop(context, tr('Issue deleted.'));
  }

  @override
  Widget build(BuildContext context) {
    // Someone from outside (not the client) reports a new issue and changes none already there.
    final readOnly = ref.watch(membershipReadOnlyProvider) || (!widget.project.viewerCanChange && !(widget.project.outsiderMayAdd && _i == null));
    final on = !_saving && !readOnly;
    // Work goes to people on the team, not to those still invited.
    final people = [for (final m in widget.team) if (!m.invited) (id: m.userId, name: m.name)];
    // Someone who left the team stays on the issue they had.
    if (_i?.assignedTo != null && !people.any((p) => p.id == _i!.assignedTo)) people.add((id: _i!.assignedTo!, name: _i!.assigneeName ?? '—'));
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_i == null ? 'Report an issue' : 'Edit issue'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (_i != null && !readOnly) IconButton(key: const Key('issue-delete'), tooltip: trn('Delete'), icon: const Icon(LucideIcons.trash2), onPressed: on ? _delete : null),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(key: const Key('issue-title'), controller: _title, enabled: on, decoration: orderField('Title *', error: _titleError)),
          const SizedBox(height: 12),
          TextField(
              key: const Key('issue-description'), controller: _description, enabled: on, minLines: 2, maxLines: 5, decoration: orderField('What happened *', error: _descriptionError)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _choice('issue-type', 'Type', _type, widget.choices.issueTypes, on, (v) => setState(() => _type = v))),
            const SizedBox(width: 10),
            Expanded(child: _choice('issue-severity', 'Severity', _severity, widget.choices.issueSeverities, on, (v) => setState(() => _severity = v))),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _choice('issue-priority', 'Priority', _priority, widget.choices.issuePriorities, on, (v) => setState(() => _priority = v))),
            if (_i != null) ...[
              const SizedBox(width: 10),
              Expanded(child: _choice('issue-status', 'Status', _status, widget.choices.issueStatuses, on, (v) => setState(() => _status = v))),
            ],
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            key: const Key('issue-assignee'),
            initialValue: _assignee,
            isExpanded: true,
            decoration: orderField('Assigned to'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
              for (final p in people) DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
            ],
            onChanged: on ? (v) => setState(() => _assignee = v) : null,
          ),
          const SizedBox(height: 12),
          _phaseChoice(widget.project, _phaseId, on, (v) => setState(() => _phaseId = v)),
          const SizedBox(height: 12),
          _dateField(context, 'issue-due', 'Due date', _due, on, (d) => setState(() => _due = d), onClear: () => setState(() => _due = null)),
          const SizedBox(height: 12),
          TextField(controller: _impact, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Impact')),
          const SizedBox(height: 12),
          TextField(controller: _mitigation, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Plan to deal with it')),
          if (_i != null) ...[
            const SizedBox(height: 12),
            TextField(key: const Key('issue-resolution'), controller: _resolution, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('How it was resolved')),
          ],
        ],
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
        BottomActionBar(children: [
          PrimaryAction(key: const Key('issue-save'), label: _i == null ? 'Report the issue' : 'Save', loading: _saving, onPressed: readOnly ? null : _save),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- documents

/// A project's plans, permits, contracts, reports and site photos, every version. The files are
/// private: they are read with the person's token and opened on the phone.
class ProjectDocumentsScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;

  /// Picks the file to upload; a photo from the gallery unless a test gives another.
  final Future<XFile?> Function()? pickFile;
  const ProjectDocumentsScreen({super.key, required this.project, this.pickFile});

  @override
  ConsumerState<ProjectDocumentsScreen> createState() => _ProjectDocumentsScreenState();
}

class _ProjectDocumentsScreenState extends ConsumerState<ProjectDocumentsScreen> {
  bool get _outsiderMayAdd => !ref.watch(membershipReadOnlyProvider) && widget.project.outsiderMayAdd;

  List<ProjectDocument>? _rows;
  WorkChoices _choices = const WorkChoices();
  String? _error;
  String? _notice;
  String? _opening;
  bool _picking = false;

  /// The folders private documents were opened from: deleted when the screen closes.
  final _downloaded = <Directory>[];

  @override
  void dispose() {
    for (final d in _downloaded) {
      d.delete(recursive: true).ignore();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = ref.read(constructionServiceProvider);
      final r = await Future.wait([s.documents(widget.project.id), s.workChoices(widget.project.id)]);
      if (mounted) {
        setState(() {
          _rows = r[0] as List<ProjectDocument>;
          _choices = r[1] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the documents.'));
    }
  }

  Future<void> _upload() async {
    // Photos only: other files (PDF, drawings, Office) are uploaded on the website.
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    UploadFile? file;
    try {
      final picked = await (widget.pickFile ?? () => ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90, maxWidth: 2400))();
      if (picked != null) file = (bytes: await picked.readAsBytes(), name: picked.name.isEmpty ? 'photo.jpg' : picked.name);
    } catch (e) {
      // A refused permission or an unreadable photo is said, not thrown.
      if (mounted) setState(() => _error = failureText(e, 'Could not read the photo.'));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
    if (file == null || !mounted) return;
    final UploadFile chosen = file;
    final s = ref.read(constructionServiceProvider);
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _UploadSheet(
        project: widget.project,
        types: _choices.documentTypes,
        fileName: chosen.name,
        defaultType: _choices.defaults['photoDocumentType'],
        submit: (name, type, phaseId, description) =>
            s.uploadDocument(widget.project.id, chosen, name: name, documentType: type, phaseId: phaseId, description: description),
      ),
    );
    if (done == true && mounted) {
      setState(() => _notice = tr('Document uploaded.'));
      _load();
    }
  }

  Future<void> _open(ProjectDocument d) async {
    setState(() {
      _opening = d.id;
      _error = null;
    });
    try {
      // Streamed to a file, not read into memory; the folder is deleted when this screen closes.
      final file = await ref.read(constructionServiceProvider).documentToFile(widget.project.id, d.id, d.fileName);
      _downloaded.add(file.parent);
      if (mounted) await openFileAt(context, file, isImage: (d.contentType ?? '').startsWith('image/'));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not open the document.'));
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  Future<void> _delete(ProjectDocument d) async {
    final deleted = await _confirmDelete(
        context,
        'document-delete-sheet',
        'Delete this document?',
        tr('"{1}" (version {2}) is deleted. This cannot be undone.').replaceAll('{1}', d.name).replaceAll('{2}', '${d.versionNumber}'),
        () => ref.read(constructionServiceProvider).deleteDocument(widget.project.id, d.id));
    if (deleted && mounted) {
      setState(() => _notice = tr('Document deleted.'));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    return _RecordList(
      title: 'Documents',
      loaded: _rows != null,
      error: _error,
      notice: _notice,
      message: 'No documents yet.',
      onRefresh: _load,
      rows: [
        for (final d in _rows ?? const <ProjectDocument>[])
          _recordCard(
            key: Key('document-${d.id}'),
            title: '${d.name} · ${tr('v{1}').replaceAll('{1}', '${d.versionNumber}')}',
            status: d.documentType,
            facts: [
              d.fileName,
              if (d.phaseName != null) d.phaseName!,
              if (d.uploaderName != null) d.uploaderName!,
              if (d.uploadedAt != null) shortDay(d.uploadedAt!.toLocal()),
            ].join(' · '),
            tags: [if (!d.latest) TagChip('Earlier version', key: Key('document-old-${d.id}'))],
            footer: Row(children: [
              Expanded(
                child: SecondaryAction(
                    key: Key('document-open-${d.id}'), label: 'Open', icon: LucideIcons.fileText, onPressed: _opening == d.id ? null : () => _open(d)),
              ),
              if (!readOnly) ...[
                const SizedBox(width: 10),
                Expanded(
                    child: SecondaryAction(key: Key('document-delete-${d.id}'), label: 'Delete', icon: LucideIcons.trash2, danger: true, onPressed: () => _delete(d))),
              ],
            ]),
          ),
      ],
      // Someone from outside (not the client) still uploads a document.
      addButton: readOnly && !_outsiderMayAdd ? null : PrimaryAction(key: const Key('document-add'), label: 'Upload a photo', icon: LucideIcons.upload, onPressed: _picking ? null : _upload),
    );
  }
}

/// Names the picked file, its kind and phase, and uploads it; a failure stays in the sheet.
class _UploadSheet extends StatefulWidget {
  final ConstructionProject project;
  final List<String> types;
  final String fileName;

  /// The type a photo starts at: the server's (`photoDocumentType`).
  final String? defaultType;
  final Future<void> Function(String name, String type, String? phaseId, String? description) submit;
  const _UploadSheet({required this.project, required this.types, required this.fileName, this.defaultType, required this.submit});

  @override
  State<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends State<_UploadSheet> {
  late final _name = TextEditingController(text: widget.fileName);
  final _description = TextEditingController();
  late String? _type = widget.types.contains(widget.defaultType) ? widget.defaultType : null;
  String? _phaseId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_name.text.trim().isEmpty || _type == null) {
      setState(() => _error = 'Give the document a name and a kind.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(_name.text.trim(), _type!, _phaseId, _text(_description));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not upload the document. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final on = !_busy;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Upload a document', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          const Text('A document with the name of an earlier one becomes its next version.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 14),
          TextField(key: const Key('document-name'), controller: _name, enabled: on, decoration: orderField('Name *')),
          const SizedBox(height: 12),
          _choice('document-type', 'Kind *', _type, widget.types, on, (v) => setState(() => _type = v)),
          const SizedBox(height: 12),
          _phaseChoice(widget.project, _phaseId, on, (v) => setState(() => _phaseId = v)),
          const SizedBox(height: 12),
          TextField(controller: _description, enabled: on, minLines: 1, maxLines: 3, decoration: orderField('Description')),
          if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
          const SizedBox(height: 14),
          PrimaryAction(key: const Key('document-submit'), label: 'Upload', loading: _busy, onPressed: _go),
        ]),
      ),
    );
  }
}
