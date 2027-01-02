part of 'project_records_screens.dart';

// A project's bills of quantities, as on the website: read here, written on the website. Every figure
// is the server's; a bill is approved by the project's manager or a company admin who did not
// prepare it, and a later approved bill replaces the earlier one (kept, marked replaced).

/// The project's bills, each with its total and status.
class ProjectBillsScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  const ProjectBillsScreen({super.key, required this.project});

  @override
  ConsumerState<ProjectBillsScreen> createState() => _ProjectBillsScreenState();
}

class _ProjectBillsScreenState extends ConsumerState<ProjectBillsScreen> {
  List<BillOfQuantities>? _rows;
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
      final rows = await ref.read(constructionServiceProvider).bills(widget.project.id);
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the bills of quantities.'));
    }
  }

  Future<void> _open(BillOfQuantities b) async {
    final approved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => BillDetailScreen(project: widget.project, billId: b.id)));
    if (approved == true && mounted) {
      setState(() => _notice = tr('The bill of quantities is approved.'));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.project.currency;
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    return _RecordList(
      title: 'Bills of quantities',
      loaded: _rows != null,
      error: _error,
      notice: _notice,
      message: 'No bills of quantities yet. They are written on the website.',
      onRefresh: _load,
      rows: [
        for (final b in _rows ?? const <BillOfQuantities>[])
          _recordCard(
            key: Key('bill-${b.id}'),
            title: b.name,
            status: b.status,
            facts: [
              _money(b.summary.total, c),
              tr('Lines: {1}').replaceAll('{1}', '${b.items.length}'),
            ].join(' · '),
            tags: [
              // The same condition as the Approve button: a waiting member cannot approve.
              if (b.canApprove && !readOnly)
                TagChip('Waiting for your approval', key: Key('bill-to-approve-${b.id}'), background: const Color(0xFFFEF3C7), foreground: AppTheme.goldText),
            ],
            onTap: () => _open(b),
          ),
      ],
    );
  }
}

/// One bill, read again when it opens so nobody approves a bill that changed meanwhile: its
/// totals, where the money goes, and its lines under their sections. Returns true when approved.
class BillDetailScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final String billId;
  const BillDetailScreen({super.key, required this.project, required this.billId});

  @override
  ConsumerState<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends ConsumerState<BillDetailScreen> {
  BillOfQuantities? _bill;
  String? _loadError;
  String? _error;
  bool _opening = false;

  /// The folders the design was opened from: deleted when the screen closes.
  final _downloaded = <Directory>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final d in _downloaded) {
      d.delete(recursive: true).ignore();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final b = await ref.read(constructionServiceProvider).bill(widget.billId);
      if (mounted) setState(() => _bill = b);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the bill of quantities.'));
    }
  }

  Future<void> _openDesign(BillOfQuantities b) async {
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final file = await ref.read(constructionServiceProvider).documentToFile(widget.project.id, b.designDocumentId!, b.designDocumentName ?? 'design');
      _downloaded.add(file.parent);
      if (mounted) await openFileAt(context, file);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not open the design.'));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// The sheet names what approving does: each phase's budget now and after, and what it replaces.
  Future<void> _approve(BillOfQuantities b) async {
    final c = widget.project.currency;
    final s = ref.read(constructionServiceProvider);
    BoqApprovalPreview preview;
    try {
      preview = await s.approvalPreview(b.id);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not read what approving does.'));
      return;
    }
    if (!mounted) return;
    final lines = [
      tr('It can no longer be changed.'),
      for (final p in preview.phases)
        tr('{1}: {2} becomes {3}').replaceAll('{1}', p.phaseName).replaceAll('{2}', _money(p.currentBudget, c)).replaceAll('{3}', _money(p.newBudget, c)),
      if (preview.replacesName != null) tr('It replaces "{1}", which is kept.').replaceAll('{1}', preview.replacesName!),
      if (preview.unallocated > 0) tr('{1} names no phase and is in no budget.').replaceAll('{1}', _money(preview.unallocated, c)),
    ];
    final done = await showActionSheet<bool>(
      context,
      key: const Key('bill-approve-sheet'),
      title: 'Approve this bill of quantities?',
      help: lines.join('\n'),
      submitLabel: 'Approve',
      submit: (_) async {
        // With the version read: a bill changed meanwhile is refused, and the sheet says so.
        await s.approveBill(b.id, version: b.version);
        return true;
      },
    );
    if (done == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final b = _bill;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: Text(b?.name ?? tr('Bill of quantities')), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: b == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(b)),
    );
  }

  Widget _body(BillOfQuantities b) {
    final c = widget.project.currency;
    final s = b.summary;
    final readOnly = (ref.watch(membershipReadOnlyProvider) || !widget.project.viewerCanChange);
    String pct(double? p) => p == null ? '' : ' (${p % 1 == 0 ? p.toInt() : p}%)';
    double? sectionTotal(String? name) => s.bySection.where((x) => x.key == name).firstOrNull?.amount;
    // The lines under their sections, in the order the sections first appear.
    final sections = <String?, List<BoqLine>>{};
    for (final l in b.items) {
      sections.putIfAbsent(l.section, () => []).add(l);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(children: [
          ConstructionStatusChip(b.status),
          if (b.approvedAt != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr('Approved by {1} on {2}').replaceAll('{1}', b.approvedByName ?? '—').replaceAll('{2}', shortDay(b.approvedAt!)),
                key: const Key('bill-approved-by'),
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
            ),
          ],
        ]),
        if (b.preparedByName != null) ...[
          const SizedBox(height: 4),
          Text(tr('Prepared by {1}').replaceAll('{1}', b.preparedByName!), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ],
        if (b.description != null) ...[const SizedBox(height: 8), Text(b.description!, style: const TextStyle(color: AppTheme.textSecondary))],
        if (_error != null) ...[const SizedBox(height: 8), InlineError(_error!)],
        if (b.designDocumentId != null) ...[
          const SizedBox(height: 10),
          SecondaryAction(
            key: const Key('bill-design'),
            label: tr('Measured from {1} (version {2})').replaceAll('{1}', b.designDocumentName ?? '—').replaceAll('{2}', '${b.designDocumentVersion ?? 1}'),
            icon: LucideIcons.fileText,
            onPressed: _opening ? null : () => _openDesign(b),
          ),
          if (!b.designDocumentLatest) ...[
            const SizedBox(height: 6),
            const InlineNotice('A newer version of the design was uploaded after this bill was made.', key: Key('bill-design-newer')),
          ],
        ],
        const SizedBox(height: 12),
        FactRows({
          'Measured work': _money(s.measured, c),
          if (s.provisionalSums != 0) 'Provisional sums': _money(s.provisionalSums, c),
          if (s.primeCost != 0) 'Prime cost sums': _money(s.primeCost, c),
          if (s.daywork != 0) 'Daywork': _money(s.daywork, c),
          if (s.overhead != 0) '${tr('Overhead')}${pct(b.overheadPercent)}': _money(s.overhead, c),
          if (s.profit != 0) '${tr('Profit')}${pct(b.profitPercent)}': _money(s.profit, c),
          if (s.contingency != 0) '${tr('Contingency')}${pct(b.contingencyPercent)}': _money(s.contingency, c),
          'Total': _money(s.total, c),
        }, key: const Key('bill-figures')),
        if (s.byCost.isNotEmpty) ...[
          const SectionTitle('By part of cost'),
          _amounts([for (final p in s.byCost) (key: p.key ?? '', label: tr(enumLabel(p.key)), amount: p.amount)], 'bill-by-cost'),
        ],
        if (s.byPhase.isNotEmpty) ...[
          const SectionTitle('By phase'),
          // A row per phase (its id), so two phases with one name are not merged.
          _amounts([for (final p in s.byPhase) (key: p.key ?? 'none', label: p.label ?? tr('No phase'), amount: p.amount)], 'bill-by-phase'),
        ],
        for (final e in sections.entries) ...[
          Row(children: [
            Expanded(child: SectionTitle(e.key ?? tr('Lines'))),
            if (sectionTotal(e.key) != null)
              Text(_money(sectionTotal(e.key), c),
                  key: Key('bill-section-total-${e.key ?? 'none'}'), style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
          ]),
          for (final l in e.value)
            _recordCard(
              key: Key('bill-line-${l.id}'),
              title: [if (l.itemNumber != null) l.itemNumber!, l.itemName].join('  '),
              facts: [
                '${marketMoneyQty(l.quantity)} ${l.unit} × ${_money(l.unitPrice, c)} = ${_money(l.totalPrice, c)}',
                if (l.phaseName != null) l.phaseName!,
              ].join(' · '),
              tags: [
                if (l.kind != 'MEASURED') TagChip(enumLabel(l.kind), background: const Color(0xFFFEF3C7), foreground: AppTheme.goldText),
              ],
              footer: l.components.isEmpty
                  ? null
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final p in l.components)
                        Text(
                          '${tr(enumLabel(p.kind))}: ${p.description} · ${marketMoneyQty(p.quantityPerUnit)}${p.unit == null ? '' : ' ${p.unit}'} × ${_money(p.rate, c)}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                    ]),
            ),
        ],
        if (b.canApprove && !readOnly) ...[
          const SizedBox(height: 8),
          PrimaryAction(key: const Key('bill-approve'), label: 'Approve', icon: LucideIcons.check, onPressed: () => _approve(b)),
        ] else if (b.status == 'DRAFT') ...[
          const SizedBox(height: 8),
          const InlineNotice("Waiting for the project's manager or a company admin who did not prepare it to approve.", key: Key('bill-waiting')),
        ],
      ],
    );
  }

  Widget _amounts(List<({String key, String label, double amount})> rows, String key) {
    final c = widget.project.currency;
    return Container(
      key: Key(key),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: workspaceCard(),
      child: Column(children: [
        for (final r in rows)
          Padding(
            key: Key('$key-${r.key}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(child: Text(r.label, style: const TextStyle(color: AppTheme.textSecondary))),
              Text(_money(r.amount, c), style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            ]),
          ),
      ]),
    );
  }
}
