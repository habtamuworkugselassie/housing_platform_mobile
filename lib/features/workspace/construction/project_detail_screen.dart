import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'construction_widgets.dart';
import 'project_orders_screen.dart';
import 'project_records_screens.dart';
import 'project_tasks_screen.dart';

/// One project: its facts, status and phases. Phases are added and edited on their own page;
/// progress and the project's status change in sheets.
class ProjectDetailScreen extends ConsumerStatefulWidget {
  final String projectId;
  final ConstructionProject? initial;
  const ProjectDetailScreen({super.key, required this.projectId, this.initial});

  @override
  ConsumerState<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  ConstructionProject? _p;
  bool _full = false;
  String? _loadError;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _p = widget.initial;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final p = await ref.read(constructionServiceProvider).project(widget.projectId);
      if (mounted) {
        setState(() {
          _p = p;
          _full = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the project.'));
    }
  }

  Future<void> _changeStatus() async {
    final p = _p!;
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _StatusSheet(
        current: p.status,
        submit: (s) => ref.read(constructionServiceProvider).setProjectStatus(p.id, s),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _notice = 'Status changed to ${enumLabel(picked)}.');
      _load();
    }
  }

  Future<void> _phaseForm([ConstructionPhase? phase]) async {
    final p = _p!;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PhaseFormScreen(projectId: p.id, phase: phase, nextSequence: p.phases.length + 1)),
    );
    if (saved == true && mounted) {
      setState(() => _notice = phase == null ? 'Phase added.' : 'Phase saved.');
      _load();
    }
  }

  Future<void> _progress(ConstructionPhase phase) async {
    final done = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _CompletionSheet(
        phase: phase,
        submit: (v) => ref.read(constructionServiceProvider).setPhaseCompletion(_p!.id, phase.id, v),
      ),
    );
    if (done != null && mounted) {
      setState(() => _notice = '"${phase.name}" is now $done% complete.');
      _load();
    }
  }

  Future<void> _open(Widget screen, {bool reload = false}) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (reload && mounted) _load();
  }

  /// Waiting for the company admin's approval, or taking part from outside the company (the
  /// server's answer): shown, nothing can be changed.
  bool get _readOnly => ref.watch(membershipReadOnlyProvider) || _p?.viewerCanChange == false;

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Project'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: p == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(p)),
    );
  }

  Widget _body(ConstructionProject p) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
          const SizedBox(width: 8),
          ConstructionStatusChip(p.status),
        ]),
        if (p.description != null) ...[
          const SizedBox(height: 6),
          Text(p.description!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.4)),
        ],
        if (_loadError != null) ...[const SizedBox(height: 12), InlineError(_loadError!)],
        const SizedBox(height: 12),
        if (p.overallCompletionPercentage != null) ...[ProgressLine(p.overallCompletionPercentage!), const SizedBox(height: 12)],
        FactRows({
          'Type': enumLabel(p.type),
          if (p.viewerCanSeeMoney) 'Budget': p.budget == null ? '—' : orderMoney(p.budget!, p.currency),
          if (p.totalCost != null) 'Cost so far': orderMoney(p.totalCost!, p.currency),
          if (p.viewerOutsideRole != null) 'You take part as': enumLabel(p.viewerOutsideRole),
          'Start': dayText(p.startDate),
          'Planned end': dayText(p.plannedEndDate),
          'Location': [p.locationAddress, p.locationCity, p.locationCountry].whereType<String>().join(', ').let((s) => s.isEmpty ? '—' : s),
        }),
        if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
        const SizedBox(height: 14),
        // The company's own: status and orders are not for anyone from outside.
        if (p.viewerOutsideRole == null) Row(children: [
          if (!_readOnly) ...[
            Expanded(child: SecondaryAction(key: const Key('project-status'), label: 'Change status', icon: LucideIcons.flag, onPressed: _changeStatus)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: SecondaryAction(
              key: const Key('project-orders'),
              label: 'Orders',
              icon: LucideIcons.shoppingBag,
              // An order cancelled there changes the project's cost so far.
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectOrdersScreen(projectId: p.id, projectName: p.name)));
                if (mounted) _load();
              },
            ),
          ),
        ]),
        const SizedBox(height: 10),
        // Who does what by when; the team the tasks go to.
        Row(children: [
          Expanded(
            child: SecondaryAction(
              key: const Key('project-tasks'),
              label: 'Tasks',
              icon: LucideIcons.listChecks,
              // The phases take their progress from their tasks: read them again on the way back.
              onPressed: _full ? () => _open(ProjectTasksScreen(project: p), reload: true) : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SecondaryAction(
              key: const Key('project-team'),
              label: 'Team',
              icon: LucideIcons.users,
              onPressed: () => _open(ProjectTeamScreen(project: p)),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: SecondaryAction(
              key: const Key('project-milestones'),
              label: 'Milestones',
              icon: LucideIcons.flag,
              onPressed: _full ? () => _open(ProjectMilestonesScreen(project: p)) : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SecondaryAction(
              key: const Key('project-issues'),
              label: 'Issues',
              icon: LucideIcons.triangleAlert,
              onPressed: _full ? () => _open(ProjectIssuesScreen(project: p)) : null,
            ),
          ),
        ]),
        // Two buttons a row: three left each label too narrow on a small phone, in Amharic above all.
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: SecondaryAction(
              key: const Key('project-documents'),
              label: 'Documents',
              icon: LucideIcons.fileText,
              onPressed: _full ? () => _open(ProjectDocumentsScreen(project: p)) : null,
            ),
          ),
          // A bill is money: the project's own people and its client.
          if (p.viewerCanSeeMoney) ...[
          const SizedBox(width: 10),
          Expanded(
            child: SecondaryAction(
              key: const Key('project-bills'),
              label: 'Bill of quantities',
              icon: LucideIcons.receiptText,
              // An approved bill sets the phases' budgets: read the project again on the way back.
              onPressed: _full ? () => _open(ProjectBillsScreen(project: p), reload: true) : null,
            ),
          ),
          ],
        ]),
        const SizedBox(height: 10),
        // When things happen, and what they cost.
        Row(children: [
          Expanded(
            child: SecondaryAction(
              key: const Key('project-schedule'),
              label: 'Schedule',
              icon: LucideIcons.calendarDays,
              onPressed: _full ? () => _open(ProjectScheduleScreen(project: p)) : null,
            ),
          ),
          if (p.viewerCanSeeMoney) ...[
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryAction(
                key: const Key('project-budget'),
                label: 'Budget',
                icon: LucideIcons.wallet,
                onPressed: () => _open(ProjectBudgetScreen(project: p)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: SecondaryAction(
              key: const Key('project-daily-log'),
              label: 'Site log',
              icon: LucideIcons.notebookPen,
              onPressed: _full ? () => _open(ProjectDailyLogScreen(project: p)) : null,
            ),
          ),
          if (p.viewerCanSeeMoney) ...[
          const SizedBox(width: 10),
          Expanded(
            child: SecondaryAction(
              key: const Key('project-change-orders'),
              label: 'Change orders',
              icon: LucideIcons.gitCompare,
              // An approved change revises the budget: read the project again on the way back.
              onPressed: _full ? () => _open(ProjectChangeOrdersScreen(project: p), reload: true) : null,
            ),
          ),
          ],
        ]),
        SectionTitle('Phases (${p.phases.length})'),
        if (!_full)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (p.phases.isEmpty)
          const Text('No phases yet. Add the first one.', style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final ph in p.phases) _phase(ph),
        if (!_readOnly) ...[
          const SizedBox(height: 8),
          PrimaryAction(key: const Key('phase-add'), label: 'Add a phase', icon: LucideIcons.plus, onPressed: _full ? () => _phaseForm() : null),
        ],
      ],
    );
  }

  Widget _phase(ConstructionPhase ph) {
    return Container(
      key: Key('phase-${ph.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Text('${ph.sequence}. ${ph.name}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            ),
            const SizedBox(width: 8),
            ConstructionStatusChip(ph.status),
          ]),
          const SizedBox(height: 4),
          Text(
            [
              enumLabel(ph.type),
              if (ph.budget != null) 'Budget ${marketMoneyQty(ph.budget!)}',
              if (ph.plannedEndDate != null) 'Due ${dayText(ph.plannedEndDate)}',
            ].join(' · '),
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          if (ph.description != null) ...[
            const SizedBox(height: 4),
            Text(ph.description!, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary)),
          ],
          const SizedBox(height: 8),
          ProgressLine(ph.completionPercentage),
          if (!_readOnly) ...[
            const SizedBox(height: 10),
            Row(children: [
              // A phase with tasks takes its % from them: a typed one would be overwritten.
              if (!ph.progressFromTasks) ...[
                Expanded(
                    child: SecondaryAction(key: Key('phase-progress-${ph.id}'), label: 'Progress', icon: LucideIcons.gauge, onPressed: () => _progress(ph))),
                const SizedBox(width: 10),
              ],
              Expanded(child: SecondaryAction(key: Key('phase-edit-${ph.id}'), label: 'Edit', icon: LucideIcons.pencil, onPressed: () => _phaseForm(ph))),
            ]),
            if (ph.progressFromTasks)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Progress follows its tasks.', key: Key('phase-progress-tasks-${ph.id}'), style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
              ),
          ],
        ],
      ),
    );
  }
}

extension on String {
  String let(String Function(String) f) => f(this);
}

/// Picks the project's new status and saves it; a failure stays in the sheet.
class _StatusSheet extends StatefulWidget {
  final String current;
  final Future<void> Function(String status) submit;
  const _StatusSheet({required this.current, required this.submit});

  @override
  State<_StatusSheet> createState() => _StatusSheetState();
}

class _StatusSheetState extends State<_StatusSheet> {
  late String _picked = widget.current;
  bool _busy = false;
  String? _error;

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(_picked);
      if (mounted) Navigator.pop(context, _picked);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not change the status.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Project status', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 8),
          RadioGroup<String>(
            groupValue: _picked,
            onChanged: (v) {
              if (!_busy && v != null) setState(() => _picked = v);
            },
            child: Column(children: [
              for (final s in projectStatuses)
                RadioListTile<String>(key: Key('status-$s'), contentPadding: EdgeInsets.zero, value: s, title: Text(enumLabel(s))),
            ]),
          ),
          if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
          const SizedBox(height: 14),
          PrimaryAction(
            key: const Key('status-submit'),
            label: 'Save the status',
            loading: _busy,
            onPressed: _picked == widget.current ? null : _go,
          ),
        ]),
      ),
    );
  }
}

/// Sets how far a phase is, in steps of 5%.
class _CompletionSheet extends StatefulWidget {
  final ConstructionPhase phase;
  final Future<void> Function(int percent) submit;
  const _CompletionSheet({required this.phase, required this.submit});

  @override
  State<_CompletionSheet> createState() => _CompletionSheetState();
}

class _CompletionSheetState extends State<_CompletionSheet> {
  late double _value = widget.phase.completionPercentage.clamp(0, 100).toDouble();
  bool _busy = false;
  String? _error;

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(_value.round());
      if (mounted) Navigator.pop(context, _value.round());
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not update the progress.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Progress of "${widget.phase.name}"', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 12),
          Center(
            child: Text('${_value.round()}%',
                key: const Key('completion-value'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
          ),
          Slider(
            key: const Key('completion-slider'),
            value: _value,
            min: 0,
            max: 100,
            divisions: 20,
            label: '${_value.round()}%',
            onChanged: _busy ? null : (v) => setState(() => _value = v),
          ),
          if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
          const SizedBox(height: 14),
          PrimaryAction(key: const Key('completion-submit'), label: 'Save the progress', loading: _busy, onPressed: _go),
        ]),
      ),
    );
  }
}

/// Adds or edits a phase with the website's fields. Returns true when saved.
class PhaseFormScreen extends ConsumerStatefulWidget {
  final String projectId;
  final ConstructionPhase? phase;
  final int nextSequence;
  const PhaseFormScreen({super.key, required this.projectId, this.phase, this.nextSequence = 1});

  @override
  ConsumerState<PhaseFormScreen> createState() => _PhaseFormScreenState();
}

class _PhaseFormScreenState extends ConsumerState<PhaseFormScreen> {
  late final ConstructionPhase? _ph = widget.phase;
  late final _name = TextEditingController(text: _ph?.name ?? '');
  late final _description = TextEditingController(text: _ph?.description ?? '');
  late final _sequence = TextEditingController(text: '${_ph?.sequence ?? widget.nextSequence}');
  late final _budget = TextEditingController(text: _ph?.budget == null ? '' : marketMoneyQty(_ph!.budget!));
  late final _notes = TextEditingController(text: _ph?.notes ?? '');
  late String? _type = _ph?.type;
  late DateTime? _end = _ph?.plannedEndDate == null ? null : DateTime.tryParse(_ph!.plannedEndDate!);
  bool _saving = false;
  String? _error;
  String? _nameError;
  String? _typeError;
  String? _sequenceError;
  String? _budgetError;

  @override
  void dispose() {
    for (final c in [_name, _description, _sequence, _budget, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final seq = parseWhole(_sequence.text);
    final budget = parseAmount(_budget.text);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name.' : null;
      _typeError = _type == null ? 'Choose a type.' : null;
      _sequenceError = seq == null || seq < 1 ? 'Enter 1 or more.' : null;
      _budgetError = _budget.text.trim().isNotEmpty && (budget == null || budget < 0) ? 'Enter an amount.' : null;
      _error = [_nameError, _typeError, _sequenceError, _budgetError].any((e) => e != null) ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    final body = PhaseRequest(
      projectId: widget.projectId,
      name: _name.text.trim(),
      description: _description.text.trim(),
      type: _type!,
      sequence: seq!,
      budget: budget,
      plannedEndDate: _end == null ? null : isoDay(_end!),
      notes: _notes.text.trim(),
    );
    setState(() => _saving = true);
    try {
      final service = ref.read(constructionServiceProvider);
      if (_ph == null) {
        await service.addPhase(widget.projectId, body);
      } else {
        await service.updatePhase(widget.projectId, _ph!.id, body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the phase. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = ref.watch(membershipReadOnlyProvider);
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_ph == null ? 'New phase' : 'Edit phase'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(key: const Key('phase-name'), controller: _name, enabled: !_saving, decoration: orderField('Phase name *', error: _nameError)),
          const SizedBox(height: 12),
          TextField(controller: _description, enabled: !_saving, minLines: 2, maxLines: 4, decoration: orderField('Description')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('phase-type'),
            initialValue: _type,
            isExpanded: true,
            decoration: orderField('Type *', error: _typeError),
            items: [for (final t in phaseTypes) DropdownMenuItem(value: t, child: Text(enumLabel(t)))],
            onChanged: _saving ? null : (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                key: const Key('phase-sequence'),
                controller: _sequence,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                decoration: orderField('Order *', error: _sequenceError),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('phase-budget'),
                controller: _budget,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: orderField('Budget', error: _budgetError),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          InkWell(
            key: const Key('phase-end'),
            onTap: _saving
                ? null
                : () async {
                    final now = DateTime.now();
                    final d = await showDatePicker(
                        context: context, initialDate: _end ?? now, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 15));
                    if (d != null) setState(() => _end = d);
                  },
            child: InputDecorator(
              decoration: orderField('Planned end date'),
              child: Text(_end == null ? 'Choose a date' : shortDay(_end!), style: TextStyle(color: _end == null ? AppTheme.textMuted : AppTheme.textPrimary)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(controller: _notes, enabled: !_saving, minLines: 2, maxLines: 4, decoration: orderField('Notes')),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
          BottomActionBar(children: [
            PrimaryAction(key: const Key('phase-save'), label: _ph == null ? 'Add the phase' : 'Save', loading: _saving, onPressed: readOnly ? null : _save),
          ]),
        ],
      ),
    );
  }
}
