part of 'project_records_screens.dart';

// A project's site log, change orders, budget and schedule, as on the website's project page.

String _money(double? v, String currency) => v == null ? '—' : orderMoney(v, currency);

/// "+ETB 250,000" or "−ETB 20,000": what a change adds to or takes off the cost.
String _signedMoney(double v, String currency) => '${v < 0 ? '−' : '+'}${orderMoney(v.abs(), currency)}';

// ---------------------------------------------------------------- site log

/// The project's site diary, newest day first: one entry a day.
class ProjectDailyLogScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectDailyLogScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectDailyLogScreen> createState() => _ProjectDailyLogScreenState();
}

class _ProjectDailyLogScreenState extends ConsumerState<ProjectDailyLogScreen> {
  List<DailyLog>? _rows;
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
      final r = await Future.wait([s.dailyLogs(widget.project.id), s.workChoices(widget.project.id)]);
      if (mounted) {
        setState(() {
          _rows = r[0] as List<DailyLog>;
          _choices = r[1] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the site log.'));
    }
  }

  /// One entry a day: when today has one, it is opened instead of a second one the server refuses.
  void _writeToday() {
    final today = isoDay(DateTime.now());
    final existing = (_rows ?? const <DailyLog>[]).where((l) => l.logDate == today).firstOrNull;
    _form(log: existing, readOnly: existing != null && !existing.canEdit);
  }

  Future<void> _form({DailyLog? log, bool readOnly = false}) async {
    final saved = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => DailyLogFormScreen(project: widget.project, choices: _choices, log: log, readOnly: readOnly)));
    if (saved != null && mounted) {
      setState(() => _notice = saved);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    return _RecordList(
      title: 'Site log',
      loaded: _rows != null,
      error: _error,
      notice: _notice,
      message: 'No days written yet.',
      onRefresh: _load,
      rows: [
        for (final l in _rows ?? const <DailyLog>[])
          _recordCard(
            key: Key('log-${l.id}'),
            title: dayText(l.logDate),
            facts: [
              if (l.weather != null) tr(enumLabel(l.weather)),
              if (l.workersOnSite != null) tr('{1} workers on site').replaceAll('{1}', '${l.workersOnSite}'),
              if (l.authorName != null) l.authorName!,
            ].join(' · '),
            tags: [
              if (l.incidents != null) TagChip('Incident', key: Key('log-incident-${l.id}'), background: _overdueBg, foreground: AppTheme.error),
              if (l.delays != null) TagChip('Delay', background: const Color(0xFFFEF3C7), foreground: AppTheme.goldText),
            ],
            footer: Text(l.workDone, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary, height: 1.4)),
            // Everyone may read a day in full; only its author (the server's canEdit) changes it.
            onTap: () => _form(log: l, readOnly: readOnly || !l.canEdit),
          ),
      ],
      addButton: readOnly ? null : PrimaryAction(key: const Key('log-add'), label: "Write today's log", icon: LucideIcons.plus, onPressed: _writeToday),
    );
  }
}

/// Writes or edits a day of the site log, or shows it to read. Returns the notice to show when it
/// saved. An entry is never deleted: it is the record a company relies on.
class DailyLogFormScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final WorkChoices choices;
  final DailyLog? log;

  /// Shown, not changed: someone else's entry, or a member still waiting for the company's admin.
  final bool readOnly;
  const DailyLogFormScreen({super.key, required this.project, required this.choices, this.log, this.readOnly = false});

  @override
  ConsumerState<DailyLogFormScreen> createState() => _DailyLogFormScreenState();
}

class _DailyLogFormScreenState extends ConsumerState<DailyLogFormScreen> {
  late final DailyLog? _l = widget.log;
  late DateTime _date = _day(_l?.logDate) ?? DateTime.now();
  late String? _weather = _l?.weather;
  late final _workers = TextEditingController(text: _l?.workersOnSite == null ? '' : '${_l!.workersOnSite}');
  late final _workDone = TextEditingController(text: _l?.workDone ?? '');
  late final _delays = TextEditingController(text: _l?.delays ?? '');
  late final _incidents = TextEditingController(text: _l?.incidents ?? '');
  late final _visitors = TextEditingController(text: _l?.visitors ?? '');
  late final _notes = TextEditingController(text: _l?.notes ?? '');
  bool _saving = false;
  String? _error;
  String? _workError;
  String? _workersError;

  @override
  void dispose() {
    for (final c in [_workers, _workDone, _delays, _incidents, _visitors, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final workers = parseWhole(_workers.text);
    setState(() {
      _workError = _workDone.text.trim().isEmpty ? 'Write the work done.' : null;
      _workersError = _workers.text.trim().isNotEmpty && (workers == null || workers < 0) ? 'Enter a number.' : null;
      _error = _workError != null || _workersError != null ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    final body = <String, dynamic>{
      'logDate': isoDay(_date),
      'weather': _weather,
      'workersOnSite': workers,
      'workDone': _workDone.text.trim(),
      'delays': _text(_delays),
      'incidents': _text(_incidents),
      'visitors': _text(_visitors),
      'notes': _text(_notes),
    };
    setState(() => _saving = true);
    try {
      await ref.read(constructionServiceProvider).saveDailyLog(widget.project.id, _l?.id, body);
      if (mounted) Navigator.pop(context, _l == null ? tr('Site log saved.') : tr('Site log updated.'));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the site log. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange) || widget.readOnly;
    final on = !_saving && !readOnly;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_l == null ? 'New site log' : (readOnly ? 'Site log' : 'Edit site log')),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            // A day that has happened: the server refuses one to come.
            Expanded(child: _dateField(context, 'log-date', 'Day *', _date, on, (d) => setState(() => _date = d), last: DateTime.now())),
            const SizedBox(width: 10),
            Expanded(child: _choice('log-weather', 'Weather', _weather, widget.choices.weatherConditions, on, (v) => setState(() => _weather = v))),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('log-workers'),
            controller: _workers,
            enabled: on,
            keyboardType: TextInputType.number,
            decoration: orderField('Workers on site', error: _workersError),
          ),
          const SizedBox(height: 12),
          TextField(key: const Key('log-work'), controller: _workDone, enabled: on, minLines: 3, maxLines: 6, decoration: orderField('Work done *', error: _workError)),
          const SizedBox(height: 12),
          TextField(key: const Key('log-delays'), controller: _delays, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Delays')),
          const SizedBox(height: 12),
          TextField(key: const Key('log-incidents'), controller: _incidents, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Incidents and accidents')),
          const SizedBox(height: 12),
          TextField(controller: _visitors, enabled: on, minLines: 1, maxLines: 3, decoration: orderField('Visitors and inspections')),
          const SizedBox(height: 12),
          TextField(controller: _notes, enabled: on, minLines: 2, maxLines: 4, decoration: orderField('Notes')),
        ],
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
        if (!readOnly)
          BottomActionBar(children: [
            PrimaryAction(key: const Key('log-save'), label: 'Save', loading: _saving, onPressed: _save),
          ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- change orders

/// The project's change orders, newest first: proposed, then approved or rejected by someone other
/// than who asked (the server says who may, `canDecide`).
class ProjectChangeOrdersScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectChangeOrdersScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectChangeOrdersScreen> createState() => _ProjectChangeOrdersScreenState();
}

class _ProjectChangeOrdersScreenState extends ConsumerState<ProjectChangeOrdersScreen> {
  List<ChangeOrder>? _rows;
  WorkChoices _choices = const WorkChoices();
  String? _error;
  String? _notice;

  String get _id => widget.project.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = ref.read(constructionServiceProvider);
      final r = await Future.wait([s.changeOrders(_id), s.workChoices(_id)]);
      if (mounted) {
        setState(() {
          _rows = r[0] as List<ChangeOrder>;
          _choices = r[1] as WorkChoices;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the change orders.'));
    }
  }

  Future<void> _form([ChangeOrder? c]) async {
    final saved = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => ChangeOrderFormScreen(project: widget.project, choices: _choices, changeOrder: c)));
    if (saved != null && mounted) {
      setState(() => _notice = saved);
      _load();
    }
  }

  Future<void> _decide(ChangeOrder c, bool approve) async {
    final done = await showActionSheet<bool>(
      context,
      key: Key(approve ? 'co-approve-sheet' : 'co-reject-sheet'),
      title: approve ? 'Approve this change?' : 'Reject this change?',
      help: approve
          ? tr('The budget and the end date are revised by it. This cannot be undone.')
          : tr('The change is not made. This cannot be undone.'),
      fieldLabel: 'Note (optional)',
      submitLabel: approve ? 'Approve' : 'Reject',
      danger: !approve,
      submit: (note) async {
        await ref.read(constructionServiceProvider).decideChangeOrder(_id, c.id, approve: approve, note: note.isEmpty ? null : note);
        return true;
      },
    );
    if (done == true && mounted) {
      setState(() => _notice = approve ? tr('Change order approved.') : tr('Change order rejected.'));
      _load();
    }
  }

  Future<void> _withdraw(ChangeOrder c) async {
    final done = await showActionSheet<bool>(
      context,
      key: const Key('co-cancel-sheet'),
      title: 'Withdraw this change?',
      help: tr('It stays in the list as cancelled.'),
      submitLabel: 'Withdraw',
      danger: true,
      submit: (_) async {
        await ref.read(constructionServiceProvider).cancelChangeOrder(_id, c.id);
        return true;
      },
    );
    if (done == true && mounted) {
      setState(() => _notice = tr('Change order withdrawn.'));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final currency = widget.project.currency;
    return _RecordList(
      title: 'Change orders',
      loaded: _rows != null,
      error: _error,
      notice: _notice,
      message: 'No change orders yet.',
      onRefresh: _load,
      rows: [
        for (final c in _rows ?? const <ChangeOrder>[])
          _recordCard(
            key: Key('co-${c.id}'),
            title: '#${c.number} ${c.title}',
            status: c.status,
            facts: [
              _signedMoney(c.costImpact, currency),
              if (c.timeImpactDays != 0) tr('{1} days').replaceAll('{1}', '${c.timeImpactDays > 0 ? '+' : ''}${c.timeImpactDays}'),
              if (c.reason != null) tr(enumLabel(c.reason)),
              if (c.requesterName != null) tr('Asked by {1}').replaceAll('{1}', c.requesterName!),
              if (c.deciderName != null) tr('Decided by {1}').replaceAll('{1}', c.deciderName!),
            ].join(' · '),
            // Only who asked changes it (the server's canEdit).
            onTap: readOnly || !c.canEdit ? null : () => _form(c),
            // The description is always there to read, so nothing is approved unseen.
            footer: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.description, key: Key('co-description-${c.id}'), style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary, height: 1.4)),
              if (c.decisionNote != null) ...[
                const SizedBox(height: 6),
                Text(c.decisionNote!, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
              ],
              if (!readOnly && (c.canDecide || c.canEdit)) ...[
                const SizedBox(height: 10),
                Row(children: [
                  if (c.canDecide) ...[
                    Expanded(child: PrimaryAction(key: Key('co-approve-${c.id}'), label: 'Approve', icon: LucideIcons.check, onPressed: () => _decide(c, true))),
                    const SizedBox(width: 10),
                    Expanded(child: SecondaryAction(key: Key('co-reject-${c.id}'), label: 'Reject', icon: LucideIcons.x, danger: true, onPressed: () => _decide(c, false))),
                  ],
                  // An admin who asked may both decide and withdraw.
                  if (c.canEdit) ...[
                    if (c.canDecide) const SizedBox(width: 10),
                    Expanded(child: SecondaryAction(key: Key('co-cancel-${c.id}'), label: 'Withdraw', icon: LucideIcons.undo2, onPressed: () => _withdraw(c))),
                  ],
                ]),
              ],
            ]),
          ),
      ],
      addButton: readOnly ? null : PrimaryAction(key: const Key('co-add'), label: 'Propose a change', icon: LucideIcons.plus, onPressed: () => _form()),
    );
  }
}

/// Proposes a change order, or edits one while it is proposed. Returns the notice to show.
class ChangeOrderFormScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final WorkChoices choices;
  final ChangeOrder? changeOrder;
  const ChangeOrderFormScreen({super.key, required this.project, required this.choices, this.changeOrder});

  @override
  ConsumerState<ChangeOrderFormScreen> createState() => _ChangeOrderFormScreenState();
}

class _ChangeOrderFormScreenState extends ConsumerState<ChangeOrderFormScreen> {
  late final ChangeOrder? _c = widget.changeOrder;
  late final _title = TextEditingController(text: _c?.title ?? '');
  late final _description = TextEditingController(text: _c?.description ?? '');
  late final _cost = TextEditingController(text: _c == null ? '' : marketMoneyQty(_c!.costImpact));
  late final _days = TextEditingController(text: _c == null || _c!.timeImpactDays == 0 ? '' : '${_c!.timeImpactDays}');
  late String? _reason = _c?.reason;
  late String? _phaseId = _c?.phaseId;
  bool _saving = false;
  String? _error;
  String? _titleError;
  String? _descriptionError;
  String? _costError;
  String? _daysError;

  static const _signed = TextInputType.numberWithOptions(signed: true, decimal: true);

  @override
  void dispose() {
    for (final c in [_title, _description, _cost, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final cost = parseAmount(_cost.text);
    final days = parseWhole(_days.text);
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Enter a title.' : null;
      _descriptionError = _description.text.trim().isEmpty ? 'Describe the change.' : null;
      _costError = cost == null ? 'Enter the cost change (0 for none).' : null;
      _daysError = _days.text.trim().isNotEmpty && days == null ? 'Enter a whole number of days.' : null;
      _error = [_titleError, _descriptionError, _costError, _daysError].any((e) => e != null) ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'reason': _reason,
      'costImpact': cost,
      'timeImpactDays': days ?? 0,
      'phaseId': _phaseId,
    };
    setState(() => _saving = true);
    try {
      await ref.read(constructionServiceProvider).saveChangeOrder(widget.project.id, _c?.id, body);
      if (mounted) Navigator.pop(context, _c == null ? tr('Change order proposed.') : tr('Change order saved.'));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the change order. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    final on = !_saving;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_c == null ? 'New change order' : 'Edit change order'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(key: const Key('co-title'), controller: _title, enabled: on, decoration: orderField('Title *', error: _titleError)),
          const SizedBox(height: 12),
          TextField(
              key: const Key('co-description'),
              controller: _description,
              enabled: on,
              minLines: 3,
              maxLines: 6,
              decoration: orderField('What changes and why *', error: _descriptionError)),
          const SizedBox(height: 12),
          _choice('co-reason', 'Reason', _reason, widget.choices.changeOrderReasons, on, (v) => setState(() => _reason = v)),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                key: const Key('co-cost'),
                controller: _cost,
                enabled: on,
                keyboardType: _signed,
                decoration: orderField('Cost change *', error: _costError, suffix: widget.project.currency),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('co-days'),
                controller: _days,
                enabled: on,
                keyboardType: _signed,
                decoration: orderField('Days added', error: _daysError),
              ),
            ),
          ]),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('A saving is a negative number.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ),
          const SizedBox(height: 12),
          _phaseChoice(widget.project, _phaseId, on, (v) => setState(() => _phaseId = v)),
        ],
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
        BottomActionBar(children: [
          PrimaryAction(key: const Key('co-save'), label: _c == null ? 'Propose the change' : 'Save', loading: _saving, onPressed: readOnly ? null : _save),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- budget

/// Planned against spent, revised by the approved change orders; the server adds it all up.
class ProjectBudgetScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectBudgetScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectBudgetScreen> createState() => _ProjectBudgetScreenState();
}

class _ProjectBudgetScreenState extends ConsumerState<ProjectBudgetScreen> {
  ProjectBudget? _b;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final b = await ref.read(constructionServiceProvider).budget(widget.project.id);
      if (mounted) setState(() => _b = b);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the budget.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _b;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('Budget'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: b == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(b)),
    );
  }

  Widget _body(ProjectBudget b) {
    final c = b.currency;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (b.overBudget) ...[
          const InlineError('Spending is over the revised budget.', key: Key('budget-over')),
          const SizedBox(height: 12),
        ],
        if (b.originalBudget == null && b.revisedBudget == null) ...[
          const InlineNotice('This project has no budget yet. Set one on the project to compare spending with it.'),
          const SizedBox(height: 12),
        ],
        FactRows({
          'Original budget': _money(b.originalBudget, c),
          'Approved changes': _signedMoney(b.approvedChanges, c),
          'Revised budget': _money(b.revisedBudget, c),
          'Spent': _money(b.spent, c),
          'Committed (material ordered)': _money(b.committed, c),
          'Remaining': _money(b.remaining, c),
          if (b.pendingChanges != 0) 'Changes waiting for a decision': _signedMoney(b.pendingChanges, c),
          'Planned end': dayText(b.plannedEndDate),
          if (b.approvedDays != 0) 'Revised end': dayText(b.revisedEndDate),
        }, key: const Key('budget-figures')),
        SectionTitle(tr('Phases ({1})').replaceAll('{1}', '${b.phases.length}')),
        if (b.phases.isEmpty)
          const Text('No phases yet.', style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final p in b.phases)
            _recordCard(
              key: Key('budget-phase-${p.phaseId}'),
              title: p.name,
              highlighted: p.overBudget,
              facts: [
                tr('Budget {1}').replaceAll('{1}', _money(p.revisedBudget, c)),
                if (p.approvedChanges != 0) tr('with changes {1}').replaceAll('{1}', _signedMoney(p.approvedChanges, c)),
                tr('Spent {1}').replaceAll('{1}', _money(p.actualCost, c)),
              ].join(' · '),
              tags: [
                if (p.variance != null)
                  p.variance! < 0
                      ? TagChip(tr('Over by {1}').replaceAll('{1}', _money(-p.variance!, c)),
                          key: Key('budget-over-${p.phaseId}'), background: _overdueBg, foreground: AppTheme.error)
                      : TagChip(tr('{1} left').replaceAll('{1}', _money(p.variance, c)), background: const Color(0xFFD1FAE5), foreground: const Color(0xFF047857)),
              ],
            ),
      ],
    );
  }
}

// ---------------------------------------------------------------- schedule

/// The project on a time line: phases (start to planned end), tasks (start to due) and milestones
/// (their target date). Late ones are red. Drawn from what the app already reads; no new request.
class ProjectScheduleScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectScheduleScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectScheduleScreen> createState() => _ProjectScheduleScreenState();
}

/// One line of the time line: a bar from [start] to [end], or a mark when only one date is known.
typedef _Span = ({String key, String label, DateTime? start, DateTime? end, bool late, bool done, bool milestone});

class _ProjectScheduleScreenState extends ConsumerState<ProjectScheduleScreen> {
  List<ProjectTask>? _tasks;
  List<ProjectMilestone> _milestones = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = ref.read(constructionServiceProvider);
      final r = await Future.wait([s.tasks(widget.project.id), s.milestones(widget.project.id)]);
      if (mounted) {
        setState(() {
          _tasks = r[0] as List<ProjectTask>;
          _milestones = r[1] as List<ProjectMilestone>;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the schedule.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _tasks;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('Schedule'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: tasks == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(tasks)),
    );
  }

  Widget _body(List<ProjectTask> tasks) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final phases = <_Span>[
      for (final p in widget.project.phases)
        (
          key: 'phase-${p.id}',
          label: '${p.sequence}. ${p.name}',
          start: _day(p.startDate),
          end: _day(p.plannedEndDate),
          // The server says when a phase is late, as it does for tasks and milestones.
          late: p.overdue,
          done: p.completionPercentage >= 100,
          milestone: false,
        ),
    ];
    final taskSpans = <_Span>[
      for (final t in tasks)
        (key: 'task-${t.id}', label: t.name, start: _day(t.startDate), end: _day(t.dueDate), late: t.overdue, done: !t.open, milestone: false),
    ];
    final milestoneSpans = <_Span>[
      for (final m in _milestones)
        (key: 'milestone-${m.id}', label: m.name, start: _day(m.targetDate), end: null, late: m.overdue, done: m.status == 'ACHIEVED', milestone: true),
    ];
    final all = [...phases, ...taskSpans, ...milestoneSpans];
    final dated = [for (final s in all) if (s.start != null || s.end != null) s];
    if (dated.isEmpty) {
      return ListView(padding: const EdgeInsets.all(24), children: const [
        Text('Nothing has dates yet. Give the phases, tasks and milestones their dates to see them here.',
            key: Key('schedule-empty'), textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)),
      ]);
    }
    final days = [for (final s in dated) ...[if (s.start != null) s.start!, if (s.end != null) s.end!]];
    final first = days.reduce((a, b) => a.isBefore(b) ? a : b);
    final last = days.reduce((a, b) => a.isAfter(b) ? a : b);
    final undated = all.length - dated.length;

    Widget section(String title, List<_Span> spans) {
      final shown = [for (final s in spans) if (s.start != null || s.end != null) s];
      if (shown.isEmpty) return const SizedBox.shrink();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionTitle(title),
        for (final s in shown) _TimelineRow(span: s, first: first, last: last, today: today),
      ]);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(children: [
          Text(shortDay(first), key: const Key('schedule-first'), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const Spacer(),
          Text(shortDay(last), key: const Key('schedule-last'), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 12, runSpacing: 6, children: [
          _legend(AppTheme.primaryColor, 'Planned'),
          _legend(const Color(0xFF047857), 'Done'),
          _legend(AppTheme.error, 'Late'),
          _legend(AppTheme.goldText, 'Today'),
        ]),
        section(tr('Phases'), phases),
        section(tr('Tasks'), taskSpans),
        section(tr('Milestones'), milestoneSpans),
        if (undated > 0) ...[
          const SizedBox(height: 16),
          Text(tr('{1} without dates are not shown.').replaceAll('{1}', '$undated'),
              key: const Key('schedule-undated'), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ],
      ],
    );
  }

  Widget _legend(Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      ]);
}

class _TimelineRow extends StatelessWidget {
  final _Span span;
  final DateTime first;
  final DateTime last;
  final DateTime today;
  const _TimelineRow({required this.span, required this.first, required this.last, required this.today});

  @override
  Widget build(BuildContext context) {
    final s = span;
    final color = s.late ? AppTheme.error : (s.done ? const Color(0xFF047857) : AppTheme.primaryColor);
    final from = s.start ?? s.end!;
    final to = s.end ?? s.start!;
    final total = last.difference(first).inDays.clamp(1, 1 << 30);
    final dates = s.start != null && s.end != null && s.end != s.start ? '${shortDay(s.start!)} – ${shortDay(s.end!)}' : shortDay(from);
    return Padding(
      key: Key('schedule-${s.key}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary))),
          const SizedBox(width: 8),
          Text(dates, style: TextStyle(fontSize: 11, color: s.late ? AppTheme.error : AppTheme.textSecondary)),
        ]),
        const SizedBox(height: 4),
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth < 12 ? 12.0 : box.maxWidth;
          double at(DateTime d) => w * (d.difference(first).inDays / total).clamp(0.0, 1.0);
          final left = at(from);
          final width = (at(to) - left).clamp(6.0, w);
          final todayX = at(today);
          return SizedBox(
            height: 14,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Center(child: Container(height: 2, color: AppTheme.borderColor))),
              if (!today.isBefore(first) && !today.isAfter(last)) Positioned(left: todayX, top: 0, bottom: 0, child: Container(width: 2, color: AppTheme.goldText)),
              if (s.milestone)
                Positioned(
                  left: (left - 6).clamp(0.0, w - 12),
                  top: 1,
                  child: Transform.rotate(angle: 0.785398, child: Container(width: 12, height: 12, color: color)),
                )
              else
                Positioned(
                  left: left.clamp(0.0, w - 6),
                  top: 3,
                  child: Container(width: width, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
                ),
            ]),
          );
        }),
      ]),
    );
  }
}
