part of 'project_records_screens.dart';

// A project's bills of quantities, as on the website: read here, written on the website. Every figure
// is the server's; a bill is approved by someone other than who prepared it.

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
    final approved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => BillDetailScreen(project: widget.project, bill: b)));
    if (approved == true && mounted) {
      setState(() => _notice = tr('The bill of quantities is approved.'));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.project.currency;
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
              if (b.canApprove) TagChip('Waiting for your approval', key: Key('bill-to-approve-${b.id}'), background: const Color(0xFFFEF3C7), foreground: AppTheme.goldText),
            ],
            onTap: () => _open(b),
          ),
      ],
    );
  }
}

/// One bill: its totals, where the money goes, and its lines under their sections. Returns true when
/// it was approved here.
class BillDetailScreen extends ConsumerStatefulWidget {
  final ConstructionProject project;
  final BillOfQuantities bill;
  const BillDetailScreen({super.key, required this.project, required this.bill});

  @override
  ConsumerState<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends ConsumerState<BillDetailScreen> {
  Future<void> _approve() async {
    final done = await showActionSheet<bool>(
      context,
      key: const Key('bill-approve-sheet'),
      title: 'Approve this bill of quantities?',
      help: tr('It can no longer be changed, and its lines set the budgets of their phases.'),
      submitLabel: 'Approve',
      submit: (_) async {
        await ref.read(constructionServiceProvider).approveBill(widget.bill.id);
        return true;
      },
    );
    if (done == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bill;
    final c = widget.project.currency;
    final s = b.summary;
    final readOnly = ref.watch(membershipReadOnlyProvider);
    String pct(double? p) => p == null ? '' : ' (${p % 1 == 0 ? p.toInt() : p}%)';
    // The lines under their sections, in the order the sections first appear.
    final sections = <String?, List<BoqLine>>{};
    for (final l in b.items) {
      sections.putIfAbsent(l.section, () => []).add(l);
    }
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: Text(b.name), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            ConstructionStatusChip(b.status),
            if (b.approvedAt != null) ...[
              const SizedBox(width: 8),
              Text(tr('Approved on {1}').replaceAll('{1}', shortDay(b.approvedAt!)), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ],
          ]),
          if (b.description != null) ...[const SizedBox(height: 8), Text(b.description!, style: const TextStyle(color: AppTheme.textSecondary))],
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
            FactRows({for (final p in s.byCost) tr(enumLabel(p.key)): _money(p.amount, c)}, key: const Key('bill-by-cost')),
          ],
          if (s.byPhase.isNotEmpty) ...[
            const SectionTitle('By phase'),
            FactRows({for (final p in s.byPhase) p.label ?? tr('No phase'): _money(p.amount, c)}, key: const Key('bill-by-phase')),
          ],
          for (final e in sections.entries) ...[
            SectionTitle(e.key ?? tr('Lines')),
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
            PrimaryAction(key: const Key('bill-approve'), label: 'Approve', icon: LucideIcons.check, onPressed: _approve),
          ],
        ],
      ),
    );
  }
}
