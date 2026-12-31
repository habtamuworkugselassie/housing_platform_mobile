import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/banking_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/banking_provider.dart';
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
import 'banking_widgets.dart';

const loanStatusFilters = ['ALL', 'SUBMITTED', 'UNDER_REVIEW', 'APPROVED', 'REJECTED'];

/// The loan applications sent to the bank, filtered by status with a count on each tab, as on
/// the website. An application opens on its own page, where it is reviewed, approved or rejected.
class LoanApplicationsScreen extends ConsumerStatefulWidget {
  const LoanApplicationsScreen({super.key});

  @override
  ConsumerState<LoanApplicationsScreen> createState() => _LoanApplicationsScreenState();
}

class _LoanApplicationsScreenState extends ConsumerState<LoanApplicationsScreen> {
  List<LoanApplication>? _rows;
  String? _loadError;
  String _status = 'ALL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(bankingServiceProvider).loanApplications();
      rows.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the loan applications.'));
    }
  }

  int _count(String status) => status == 'ALL' ? _rows!.length : _rows!.where((a) => a.status == status).length;

  String _label(String status) => '${status == 'ALL' ? 'All' : BankingStatusChip.label(status)} (${_count(status)})';

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final shown = rows == null ? const <LoanApplication>[] : [for (final a in rows) if (_status == 'ALL' || a.status == _status) a];
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Loan applications'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null && rows == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.only(top: 8, bottom: 24),
                    children: [
                      PillChoices<String>(
                        key: const Key('loan-filter'),
                        values: loanStatusFilters,
                        selected: _status,
                        label: _label,
                        onSelected: (s) => setState(() => _status = s),
                      ),
                      const SizedBox(height: 12),
                      // The rows stay when they cannot be read again; the reader is told they may be out of date.
                      if (_loadError != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: InlineError(_loadError!)),
                      if (shown.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 80),
                          child: EmptyView(icon: LucideIcons.fileSearch, message: 'No loan applications found.'),
                        )
                      else
                        for (final a in shown) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _row(a)),
                    ],
                  ),
                ),
    );
  }

  Widget _row(LoanApplication a) {
    return Container(
      decoration: workspaceCard(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('loan-${a.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => LoanApplicationDetailScreen(application: a)));
            if (mounted) _load();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(a.reference, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
                  const SizedBox(width: 8),
                  BankingStatusChip(a.status),
                ]),
                const SizedBox(height: 4),
                Text(
                  [
                    orderMoney(a.requestedAmount, a.currency),
                    if (a.requestedTenureMonths != null) '${a.requestedTenureMonths} months',
                    if (a.createdAt != null) shortDay(a.createdAt!),
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                if (a.purpose != null) ...[
                  const SizedBox(height: 4),
                  Text(a.purpose!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One loan application: what was asked for and, by status, the bank's next step. A submitted
/// application is taken into review; one under review is approved or rejected.
class LoanApplicationDetailScreen extends ConsumerStatefulWidget {
  final LoanApplication application;
  const LoanApplicationDetailScreen({super.key, required this.application});

  @override
  ConsumerState<LoanApplicationDetailScreen> createState() => _LoanApplicationDetailScreenState();
}

class _LoanApplicationDetailScreenState extends ConsumerState<LoanApplicationDetailScreen> {
  late LoanApplication _a = widget.application;
  String? _notice;

  void _updated(LoanApplication? fresh, LoanApplication fallback, String notice) {
    setState(() {
      _a = fresh ?? fallback;
      _notice = notice;
    });
  }

  LoanApplication _with(String status, {LoanApproval? approval, String? reason}) => LoanApplication(
        id: _a.id,
        buyerId: _a.buyerId,
        creditProductId: _a.creditProductId,
        propertyId: _a.propertyId,
        requestedAmount: _a.requestedAmount,
        currency: _a.currency,
        requestedTenureMonths: _a.requestedTenureMonths,
        status: status,
        purpose: _a.purpose,
        approvedAmount: approval?.approvedAmount ?? _a.approvedAmount,
        approvedInterestRate: approval?.approvedInterestRate ?? _a.approvedInterestRate,
        approvedTenureMonths: approval?.approvedTenureMonths ?? _a.approvedTenureMonths,
        approvalNotes: approval?.approvalNotes ?? _a.approvalNotes,
        rejectionReason: reason ?? _a.rejectionReason,
        createdAt: _a.createdAt,
      );

  Future<void> _startReview() async {
    final done = await showActionSheet<({LoanApplication? fresh})>(
      context,
      title: 'Start the review',
      help: 'The application moves to "Under review". You can then approve or reject it.',
      submitLabel: 'Start the review',
      fallbackError: 'Could not move the application to review.',
      submit: (_) async => (fresh: await ref.read(bankingServiceProvider).startReview(_a.id)),
    );
    if (done != null && mounted) _updated(done.fresh, _with('UNDER_REVIEW'), 'The application is now under review.');
  }

  Future<void> _approve() async {
    final done = await showModalBottomSheet<({LoanApplication? fresh, LoanApproval body})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _ApproveSheet(application: _a, submit: (body) => ref.read(bankingServiceProvider).approve(_a.id, body)),
    );
    if (done != null && mounted) _updated(done.fresh, _with('APPROVED', approval: done.body), 'Loan approved. The applicant has been told.');
  }

  Future<void> _reject() async {
    final done = await showActionSheet<({LoanApplication? fresh, String reason})>(
      context,
      title: 'Reject this application',
      help: 'The applicant sees your reason.',
      fieldLabel: 'Reason for rejecting',
      fieldRequired: true,
      submitLabel: 'Reject the application',
      danger: true,
      fallbackError: 'Could not reject the application.',
      submit: (reason) async => (fresh: await ref.read(bankingServiceProvider).reject(_a.id, reason), reason: reason),
    );
    if (done != null && mounted) _updated(done.fresh, _with('REJECTED', reason: done.reason), 'Application rejected.');
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    // Waiting for the company admin's approval: shown, nothing can be changed.
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Loan application'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(a.reference, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            const SizedBox(width: 8),
            BankingStatusChip(a.status),
          ]),
          const SizedBox(height: 12),
          FactRows({
            'Requested amount': orderMoney(a.requestedAmount, a.currency),
            'Tenure': a.requestedTenureMonths == null ? '—' : '${a.requestedTenureMonths} months',
            'Applied': a.createdAt == null ? '—' : shortDay(a.createdAt!),
            if (a.buyerId != null) 'Applicant': '${a.buyerId!.length > 8 ? a.buyerId!.substring(0, 8) : a.buyerId}…',
          }),
          if (a.purpose != null) ...[
            const SectionTitle('Purpose'),
            Text(a.purpose!, style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
          ],
          if (a.status == 'APPROVED' || a.approvedAmount != null) ...[
            const SectionTitle('Approved terms'),
            FactRows({
              'Amount': a.approvedAmount == null ? '—' : orderMoney(a.approvedAmount!, a.currency),
              'Interest rate': a.approvedInterestRate == null ? '—' : '${marketMoneyQty(a.approvedInterestRate!)}%',
              'Tenure': a.approvedTenureMonths == null ? '—' : '${a.approvedTenureMonths} months',
              if (a.approvalNotes != null && a.approvalNotes!.isNotEmpty) 'Notes': a.approvalNotes!,
            }),
          ],
          if (a.rejectionReason != null) ...[
            const SectionTitle('Rejected because'),
            Text(a.rejectionReason!, style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
          ],
          if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
          if (!readOnly && a.status == 'SUBMITTED') ...[
            const SizedBox(height: 20),
            PrimaryAction(key: const Key('loan-start-review'), label: 'Start the review', icon: LucideIcons.search, onPressed: _startReview),
          ],
          if (!readOnly && a.status == 'UNDER_REVIEW') ...[
            const SizedBox(height: 20),
            PrimaryAction(key: const Key('loan-approve'), label: 'Approve', icon: LucideIcons.check, onPressed: _approve),
            const SizedBox(height: 10),
            SecondaryAction(key: const Key('loan-reject'), label: 'Reject', danger: true, onPressed: _reject),
          ],
        ],
      ),
    );
  }
}

/// The approval form: amount, interest rate and tenure (prefilled from the request) and notes.
/// A failure stays in the sheet with what was typed.
class _ApproveSheet extends StatefulWidget {
  final LoanApplication application;
  final Future<LoanApplication?> Function(LoanApproval body) submit;
  const _ApproveSheet({required this.application, required this.submit});

  @override
  State<_ApproveSheet> createState() => _ApproveSheetState();
}

class _ApproveSheetState extends State<_ApproveSheet> {
  late final _amount = TextEditingController(text: marketMoneyQty(widget.application.requestedAmount));
  final _rate = TextEditingController();
  late final _tenure = TextEditingController(text: widget.application.requestedTenureMonths?.toString() ?? '');
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _amountError;
  String? _rateError;
  String? _tenureError;

  @override
  void dispose() {
    for (final c in [_amount, _rate, _tenure, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _go() async {
    final amount = parseAmount(_amount.text);
    final rate = parseAmount(_rate.text);
    final tenure = parseWhole(_tenure.text);
    setState(() {
      _amountError = amount == null || amount <= 0 ? 'Enter an amount above 0.' : null;
      _rateError = rate == null || rate < 0 || rate > 100 ? 'Enter a rate from 0 to 100.' : null;
      _tenureError = tenure == null || tenure < 1 ? 'Enter at least 1 month.' : null;
    });
    if (_amountError != null || _rateError != null || _tenureError != null) return;
    final body = LoanApproval(approvedAmount: amount!, approvedInterestRate: rate!, approvedTenureMonths: tenure!, approvalNotes: _notes.text.trim());
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final fresh = await widget.submit(body);
      if (mounted) Navigator.pop(context, (fresh: fresh, body: body));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not approve the loan application.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = widget.application.currency;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Approve the loan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('approve-amount'),
              controller: _amount,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: orderField('Approved amount ($currency) *', error: _amountError),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('approve-rate'),
              controller: _rate,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: orderField('Interest rate *', error: _rateError, suffix: '%'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('approve-tenure'),
              controller: _tenure,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              decoration: orderField('Tenure *', error: _tenureError, suffix: 'months'),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('approve-notes'),
              controller: _notes,
              enabled: !_busy,
              minLines: 2,
              maxLines: 4,
              decoration: orderField('Notes for the applicant (optional)'),
            ),
            if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
            const SizedBox(height: 14),
            PrimaryAction(key: const Key('approve-submit'), label: 'Approve', loading: _busy, onPressed: _go),
          ],
        ),
      ),
    );
  }
}
