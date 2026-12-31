import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/developer_tender_model.dart';
import '../../../core/models/market_model.dart' show organizationTypeLabel;
import '../../../core/models/organization_model.dart';
import '../../../core/providers/developer_tender_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../bids/widgets/bid_widgets.dart' show BidStatusChip;
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'developer_tender_form_screen.dart';
import 'developer_tenders_screen.dart' show DeveloperTenderStatusChip;

String _when(DateTime? d) =>
    d == null ? '—' : '${shortDay(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// One of the developer's tenders: its dates and counts, publish / close / cancel, and three
/// tabs, as on the website: the bids (sealed until the opening time, then scored, shortlisted,
/// rejected or awarded), the invitations (and inviting more companies), and bidders' questions.
/// Every action that needs words or confirmation asks in a sheet and shows a failure there.
class DeveloperTenderDetailScreen extends ConsumerStatefulWidget {
  final String tenderId;
  final DeveloperTender? initial;
  const DeveloperTenderDetailScreen({super.key, required this.tenderId, this.initial});

  @override
  ConsumerState<DeveloperTenderDetailScreen> createState() => _DeveloperTenderDetailScreenState();
}

class _DeveloperTenderDetailScreenState extends ConsumerState<DeveloperTenderDetailScreen> {
  late DeveloperTender? _tender = widget.initial;
  List<TenderBid>? _bids;
  List<TenderInvitation>? _invitations;
  String? _loadError;
  String? _error;
  String? _notice;
  bool _busy = false;
  String _tab = 'bids';

  // Invitations: searching for companies to invite.
  final _search = TextEditingController();
  List<OrganizationModel>? _results;
  bool _searching = false;
  String? _searchError;

  // Questions: the answer being written for each, and a failure shown under it.
  final Map<String, TextEditingController> _answers = {};
  final Map<String, String> _answerErrors = {};
  String? _answering;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    for (final c in _answers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final service = ref.read(developerTenderServiceProvider);
    try {
      final tender = await service.one(widget.tenderId);
      final bidsCall = service.bids(widget.tenderId), invitationsCall = service.invitations(widget.tenderId);
      await Future.wait([bidsCall, invitationsCall]);
      final bids = await bidsCall, invitations = await invitationsCall;
      if (mounted) {
        setState(() {
          _tender = tender;
          _bids = bids;
          _invitations = invitations;
        });
      }
    } catch (e) {
      // With a tender on screen the failure shows above the tabs: what is listed may be out of date.
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load this tender.'));
    }
  }

  /// Shows the bid an action returned at once, then reads the tender again with its bids and
  /// invitations: scoring one bid moves the others, and the counts follow.
  Future<void> _afterBid(TenderBid bid) async {
    setState(() => _bids = [for (final b in _bids ?? const <TenderBid>[]) b.id == bid.id ? bid : b]);
    await _load();
  }

  /// Runs an action on the tender from the page; the result or the failure shows on the page.
  Future<void> _act(Future<DeveloperTender> Function() action, String done, String fallback) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final t = await action();
      if (!mounted) return;
      setState(() {
        _tender = t;
        _notice = done;
      });
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, fallback));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Shows what a sheet returned: the tender (reloaded with its bids) or a bid.
  Future<void> _after(Object? result, String done) async {
    if (result == null || !mounted) return;
    setState(() {
      if (result is DeveloperTender) _tender = result;
      _notice = done;
      _error = null;
    });
    if (result is TenderBid) {
      await _afterBid(result);
    } else {
      await _load();
    }
  }

  Future<void> _edit(DeveloperTender t) async {
    final saved = await Navigator.push<DeveloperTender>(context, MaterialPageRoute(builder: (_) => DeveloperTenderFormScreen(tenderId: t.id)));
    await _after(saved, 'Tender updated.');
  }

  Future<void> _close(DeveloperTender t) async {
    final service = ref.read(developerTenderServiceProvider);
    final r = await showActionSheet<DeveloperTender>(
      context,
      key: const Key('tender-close-sheet'),
      title: 'Close submissions now?',
      help: 'Bidders will no longer be able to submit.',
      submitLabel: 'Close submissions',
      fallbackError: 'Could not close the tender.',
      submit: (_) => service.close(t.id),
    );
    await _after(r, 'Submissions are closed.');
  }

  Future<void> _cancel(DeveloperTender t) async {
    final service = ref.read(developerTenderServiceProvider);
    final r = await showActionSheet<DeveloperTender>(
      context,
      title: 'Cancel this tender?',
      help: 'Invited companies and bidders are told it is cancelled. This cannot be undone.',
      fieldLabel: 'Reason for cancelling (optional)',
      submitLabel: 'Cancel tender',
      danger: true,
      fallbackError: 'Could not cancel the tender.',
      submit: (reason) => service.cancel(t.id, reason: reason),
    );
    await _after(r, 'Tender cancelled.');
  }

  Future<void> _award(DeveloperTender t, TenderBid b) async {
    final service = ref.read(developerTenderServiceProvider);
    final r = await showModalBottomSheet<DeveloperTender>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => TenderFormSheet<DeveloperTender>(
        key: const Key('award-sheet'),
        title: 'Award to ${b.bidderName}?',
        help: 'The other bidders are told the tender was awarded.',
        fields: const [
          SheetField('reason', 'Reason (shared with the winner)'),
          SheetField('message', 'Message to the other bidders (optional)'),
        ],
        submitLabel: 'Award',
        fallbackError: 'Could not award the tender.',
        submit: (v) => service.award(t.id, b.id, reason: v['reason'], messageToOthers: v['message']),
      ),
    );
    await _after(r, 'Awarded to ${b.bidderName}.');
  }

  Future<void> _score(DeveloperTender t, TenderBid b) async {
    final service = ref.read(developerTenderServiceProvider);
    String n(double? v) => v == null ? '' : marketMoneyQty(v);
    final r = await showModalBottomSheet<TenderBid>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => TenderFormSheet<TenderBid>(
        key: const Key('score-sheet'),
        title: 'Score · ${b.bidderName}',
        help: 'Scores from 0 to 100. The price score is worked out from the bid amounts.',
        fields: [
          SheetField('experience', 'Experience', number: true, initial: n(b.scoreExperience)),
          SheetField('duration', 'Duration', number: true, initial: n(b.scoreDuration)),
          SheetField('quality', 'Quality', number: true, initial: n(b.scoreQuality)),
          SheetField('notes', 'Evaluator notes (optional)', initial: b.evaluatorNotes ?? ''),
        ],
        submitLabel: 'Save scores',
        fallbackError: 'Could not save the scores.',
        submit: (v) => service.score(t.id, b.id,
            experience: parseAmount(v['experience'] ?? ''),
            duration: parseAmount(v['duration'] ?? ''),
            quality: parseAmount(v['quality'] ?? ''),
            notes: v['notes']),
      ),
    );
    await _after(r, 'Scores saved.');
  }

  Future<void> _shortlist(DeveloperTender t, TenderBid b) async {
    final on = b.status != 'SHORTLISTED';
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final bid = await ref.read(developerTenderServiceProvider).shortlist(t.id, b.id, value: on);
      if (!mounted) return;
      setState(() => _notice = on ? '${b.bidderName} is shortlisted.' : '${b.bidderName} is off the shortlist.');
      await _afterBid(bid);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not change the shortlist.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(DeveloperTender t, TenderBid b) async {
    final service = ref.read(developerTenderServiceProvider);
    final r = await showActionSheet<TenderBid>(
      context,
      title: 'Reject the bid of ${b.bidderName}?',
      fieldLabel: 'Reason (shared with the bidder, optional)',
      submitLabel: 'Reject',
      danger: true,
      fallbackError: 'Could not reject the bid.',
      submit: (reason) => service.rejectBid(t.id, b.id, reason: reason),
    );
    await _after(r, 'Bid rejected.');
  }

  Future<void> _runSearch(DeveloperTender t) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final rows = await ref.read(developerTenderServiceProvider).searchOrganizations(_search.text, types: t.eligibleOrgTypes);
      if (mounted) setState(() => _results = rows.where((o) => o.id != t.developerId).toList());
    } catch (e) {
      if (mounted) setState(() => _searchError = failureText(e, 'Could not search companies.'));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _invite(DeveloperTender t, OrganizationModel o) async {
    setState(() {
      _busy = true;
      _searchError = null;
    });
    try {
      final updated = await ref.read(developerTenderServiceProvider).invite(t.id, [o.id]);
      if (!mounted) return;
      setState(() {
        _tender = updated;
        _notice = '${o.name} is invited.';
        _error = null;
      });
      await _load();
    } catch (e) {
      if (mounted) setState(() => _searchError = failureText(e, 'Could not invite ${o.name}.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(DeveloperTender t, DeveloperTenderQuestion q) async {
    final text = _answers[q.id]?.text.trim() ?? '';
    if (text.isEmpty) {
      setState(() => _answerErrors[q.id] = 'Write the answer first.');
      return;
    }
    setState(() {
      _answering = q.id;
      _answerErrors.remove(q.id);
    });
    try {
      final updated = await ref.read(developerTenderServiceProvider).answer(t.id, q.id, text);
      if (!mounted) return;
      setState(() {
        _tender = updated;
        _answers.remove(q.id)?.dispose();
        _notice = 'Answer published.';
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _answerErrors[q.id] = failureText(e, 'Could not send the answer.'));
    } finally {
      if (mounted) setState(() => _answering = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _tender;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(t?.reference ?? 'Tender'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: t == null
          ? (_loadError != null ? LoadErrorView(message: _loadError, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(t)),
    );
  }

  Widget _body(DeveloperTender t) {
    final subtitle = [
      if (t.categoryName.isNotEmpty) t.categoryName,
      if (t.siteLocation != null) t.siteLocation!,
      t.visibility == 'PUBLIC' ? 'Public' : 'By invitation only',
    ].join(' · ');
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(t.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
          const SizedBox(width: 8),
          DeveloperTenderStatusChip(t.status),
        ]),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 12),
        TileGrid(children: [
          KpiTile(label: 'Submission deadline', value: t.submissionDeadline == null ? '—' : shortDay(t.submissionDeadline!)),
          KpiTile(label: 'Bid opening', value: t.openingAt == null ? '—' : shortDay(t.openingAt!)),
          KpiTile(key: const Key('tender-invited-count'), label: 'Invited', value: '${t.invitationCount}'),
          KpiTile(key: const Key('tender-bid-count'), label: 'Bids', value: '${t.bidCount}'),
        ]),
        if (!_readOnly)
          Wrap(spacing: 4, runSpacing: 4, children: [
            if (t.editable)
              TextButton.icon(
                key: const Key('tender-edit'),
                onPressed: _busy ? null : () => _edit(t),
                icon: const Icon(LucideIcons.pencil, size: 16),
                label: const Text('Edit'),
              ),
            if (t.isDraft)
              TextButton.icon(
                key: const Key('tender-publish-now'),
                onPressed: _busy ? null : () => _act(() => ref.read(developerTenderServiceProvider).publish(t.id), 'Published. Eligible companies are invited.', 'Could not publish the tender.'),
                icon: const Icon(LucideIcons.send, size: 16),
                label: const Text('Publish'),
              ),
            if (t.isOpen)
              TextButton.icon(
                key: const Key('tender-close'),
                onPressed: _busy ? null : () => _close(t),
                icon: const Icon(LucideIcons.lock, size: 16),
                label: const Text('Close submissions now'),
              ),
            if (!t.finished)
              TextButton.icon(
                key: const Key('tender-cancel'),
                style: TextButton.styleFrom(foregroundColor: AppTheme.error),
                onPressed: _busy ? null : () => _cancel(t),
                icon: const Icon(LucideIcons.ban, size: 16),
                label: const Text('Cancel tender'),
              ),
          ]),
        if (t.status == 'AWARDED')
          _banner('Awarded to ${t.awardedTo ?? '—'}${t.awardReason == null ? '' : ' · ${t.awardReason}'}', key: 'tender-awarded'),
        if (t.status == 'CANCELLED' && t.cancelReason != null) _banner('Cancelled: ${t.cancelReason}'),
        if (_notice != null) ...[const SizedBox(height: 10), InlineNotice(_notice!)],
        if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
        if (_loadError != null) ...[const SizedBox(height: 10), InlineError(_loadError!, key: const Key('tender-reload-error'))],
        const SizedBox(height: 14),
        PillChoices<String>(
          key: const Key('tender-tabs'),
          values: const ['bids', 'invitations', 'questions'],
          selected: _tab,
          label: (v) => const {'bids': 'Bids', 'invitations': 'Invitations', 'questions': 'Questions'}[v]!,
          onSelected: (v) => setState(() => _tab = v),
          padding: EdgeInsets.zero,
        ),
        const SizedBox(height: 12),
        ...switch (_tab) {
          'invitations' => _invitationsTab(t),
          'questions' => _questionsTab(t),
          _ => _bidsTab(t),
        },
      ],
    );
  }

  Widget _banner(String text, {String? key}) => Container(
        key: key == null ? null : Key(key),
        width: double.infinity,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark)),
      );

  // ---------------------------------------------------------------- bids

  List<Widget> _bidsTab(DeveloperTender t) {
    final bids = _bids;
    if (bids == null) return const [Center(child: CircularProgressIndicator())];
    if (t.sealed) {
      return [
        Container(
          key: const Key('bids-sealed'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppTheme.goldLight, borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${bids.length} sealed bids', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'Bid amounts and details open on ${_when(t.openingAt ?? t.submissionDeadline)}. Until then only the bidder names are shown, to you and to the platform alike.',
              style: const TextStyle(color: AppTheme.textSecondary, height: 1.35),
            ),
            if (bids.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final b in bids) TagChip(b.bidderName, background: Colors.white)]),
            ],
          ]),
        ),
      ];
    }
    if (bids.isEmpty) {
      return const [Padding(padding: EdgeInsets.only(top: 16), child: EmptyView(icon: LucideIcons.inbox, message: 'No bids were received.'))];
    }
    return [for (final b in bids) _bidCard(t, b)];
  }

  Widget _bidCard(DeveloperTender t, TenderBid b) {
    final canDecide = !t.finished && b.status != 'REJECTED' && !_readOnly;
    return Container(
      key: Key('bid-${b.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(highlighted: b.status == 'AWARDED'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.bidderName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                Text('v${b.versionNo}${b.submittedAt == null ? '' : ' · ${shortDay(b.submittedAt!)}'}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ]),
            ),
            BidStatusChip(b.status),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _fact('Bid amount', b.amountLabel, strong: true)),
            Expanded(child: _fact('Duration', b.durationDays == null ? '—' : '${b.durationDays} days')),
            Expanded(child: _fact('Total score', scoreText(b.scoreTotal))),
          ]),
          const SizedBox(height: 6),
          Text('${b.vatInclusive ? 'VAT included' : 'VAT excluded'} · price score ${scoreText(b.scorePrice)}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          if (t.weighted)
            Row(children: [
              Expanded(
                child: Text('Experience / duration / quality: ${b.scoreLine}',
                    key: Key('bid-scores-${b.id}'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
              ),
              if (!_readOnly) TextButton(key: Key('bid-score-${b.id}'), onPressed: _busy ? null : () => _score(t, b), child: const Text('Score')),
            ]),
          Wrap(spacing: 4, children: [
            TextButton.icon(
              key: Key('bid-details-${b.id}'),
              onPressed: () => _details(b),
              icon: const Icon(LucideIcons.fileSearch, size: 16),
              label: const Text('Show details'),
            ),
            if (canDecide) ...[
              TextButton.icon(
                key: Key('bid-award-${b.id}'),
                onPressed: _busy ? null : () => _award(t, b),
                icon: const Icon(LucideIcons.award, size: 16),
                label: const Text('Award'),
              ),
              TextButton.icon(
                key: Key('bid-shortlist-${b.id}'),
                onPressed: _busy ? null : () => _shortlist(t, b),
                icon: Icon(b.status == 'SHORTLISTED' ? LucideIcons.starOff : LucideIcons.star, size: 16),
                label: Text(b.status == 'SHORTLISTED' ? 'Remove from shortlist' : 'Shortlist'),
              ),
              TextButton.icon(
                key: Key('bid-reject-${b.id}'),
                style: TextButton.styleFrom(foregroundColor: AppTheme.error),
                onPressed: _busy ? null : () => _reject(t, b),
                icon: const Icon(LucideIcons.x, size: 16),
                label: const Text('Reject'),
              ),
            ],
          ]),
        ],
      ),
    );
  }

  Widget _fact(String label, String value, {bool strong = false}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
        Text(value,
            style: TextStyle(
                fontWeight: strong ? FontWeight.w800 : FontWeight.w700, color: strong ? AppTheme.primaryColorDark : AppTheme.textPrimary)),
      ]);

  void _details(TenderBid b) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          key: const Key('bid-details-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${b.bidderName} · ${b.amountLabel}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              const SectionTitle('Methodology'),
              Text(b.methodology ?? '—'),
              const SectionTitle('Team'),
              Text(b.team ?? '—'),
              const SectionTitle('References'),
              Text(b.referencesText ?? '—'),
              if (b.items.isNotEmpty) ...[
                const SectionTitle('Priced items'),
                FactRows({
                  for (final (i, item) in b.items.indexed)
                    '${i + 1}. ${item.description}${item.quantity == null ? '' : ' (${marketMoneyQty(item.quantity!)} ${item.unit ?? ''})'}': b.money(item.lineTotal),
                }),
              ],
              if (b.versions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Previous versions: ${b.versions.map((v) => 'v${v.versionNo} ${b.money(v.totalAmount)}').join(' · ')}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ],
              if (b.evaluatorNotes != null) ...[
                const SizedBox(height: 8),
                Text('Evaluator notes: ${b.evaluatorNotes}', style: const TextStyle(fontSize: 12)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- invitations

  List<Widget> _invitationsTab(DeveloperTender t) {
    final rows = _invitations;
    return [
      if (!_readOnly) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: workspaceCard(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Invite more organizations', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 8),
            if (!t.isOpen)
              const Text('Companies can be invited while the tender is open for bids.', style: TextStyle(color: AppTheme.textSecondary))
            else ...[
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('invite-search'),
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _runSearch(t),
                    decoration: orderField('Search companies by name'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('invite-search-go'),
                  onPressed: _searching ? null : () => _runSearch(t),
                  icon: const Icon(LucideIcons.search, size: 18),
                ),
              ]),
              if (_searching) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
              if (_searchError != null) ...[const SizedBox(height: 8), InlineError(_searchError!)],
              if (_results != null && _results!.isEmpty && !_searching)
                const Padding(padding: EdgeInsets.only(top: 8), child: Text('No company matches.', style: TextStyle(color: AppTheme.textSecondary))),
              for (final o in _results ?? const <OrganizationModel>[])
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: o.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: ' · ${organizationTypeLabel(o.type)}', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                      ])),
                    ),
                    TextButton(key: Key('invite-${o.id}'), onPressed: _busy ? null : () => _invite(t, o), child: const Text('Invite')),
                  ]),
                ),
            ],
          ]),
        ),
        const SizedBox(height: 12),
      ],
      if (rows == null)
        const Center(child: CircularProgressIndicator())
      else if (rows.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 8), child: EmptyView(icon: LucideIcons.mail, message: 'No invitations yet.'))
      else
        for (final i in rows)
          Container(
            key: Key('invitation-${i.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: workspaceCard(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.organizationName, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
              Text([organizationTypeLabel(i.organizationType), if (i.verificationLevel != null) i.verificationLevel!].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Text(i.sourceLabel, style: const TextStyle(fontSize: 12))),
                Expanded(child: Text('Viewed: ${i.viewedAt == null ? '—' : shortDay(i.viewedAt!)}', style: const TextStyle(fontSize: 12))),
                Text(i.bidLabel,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: i.declinedAt != null ? AppTheme.error : (i.bidSubmitted ? const Color(0xFF047857) : AppTheme.textSecondary))),
              ]),
            ]),
          ),
    ];
  }

  // ---------------------------------------------------------------- questions

  List<Widget> _questionsTab(DeveloperTender t) {
    if (t.questions.isEmpty) {
      return const [Padding(padding: EdgeInsets.only(top: 8), child: EmptyView(icon: LucideIcons.messageCircleQuestion, message: 'No questions yet.'))];
    }
    return [
      const Text('Published answers are visible to every bidder.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      const SizedBox(height: 8),
      for (final q in t.questions)
        Container(
          key: Key('question-${q.id}'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: workspaceCard(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(q.question, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            Text([if (q.organizationName != null) q.organizationName!, if (q.askedAt != null) _when(q.askedAt)].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(height: 8),
            if (q.answer != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(10)),
                child: Text('${q.answer} (${q.published ? 'published' : 'private'})'),
              )
            else if (!_readOnly) ...[
              TextField(
                key: Key('answer-${q.id}'),
                controller: _answers.putIfAbsent(q.id, TextEditingController.new),
                minLines: 2,
                maxLines: 5,
                enabled: _answering != q.id,
                decoration: orderField('Write the answer; it will be published to all bidders', error: null),
              ),
              if (_answerErrors[q.id] != null) ...[const SizedBox(height: 8), InlineError(_answerErrors[q.id]!)],
              const SizedBox(height: 8),
              PrimaryAction(
                key: Key('answer-send-${q.id}'),
                label: 'Answer and publish',
                loading: _answering == q.id,
                onPressed: () => _answer(t, q),
              ),
            ],
          ]),
        ),
    ];
  }
}

/// One field of a [TenderFormSheet].
class SheetField {
  final String key;
  final String label;
  final bool number;
  final String initial;
  const SheetField(this.key, this.label, {this.number = false, this.initial = ''});
}

/// A sheet with a few fields and one action, for actions that need more than one answer (award,
/// score). A failure is shown in the sheet and what was typed stays; on success the sheet closes
/// with what the action returned.
class TenderFormSheet<T> extends StatefulWidget {
  final String title;
  final String? help;
  final List<SheetField> fields;
  final String submitLabel;
  final String fallbackError;
  final Future<T> Function(Map<String, String> values) submit;
  const TenderFormSheet({
    super.key,
    required this.title,
    this.help,
    required this.fields,
    required this.submitLabel,
    required this.fallbackError,
    required this.submit,
  });

  @override
  State<TenderFormSheet<T>> createState() => _TenderFormSheetState<T>();
}

class _TenderFormSheetState<T> extends State<TenderFormSheet<T>> {
  late final Map<String, TextEditingController> _c = {for (final f in widget.fields) f.key: TextEditingController(text: f.initial)};
  final Map<String, String> _fieldErrors = {};
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _go() async {
    _fieldErrors.clear();
    for (final f in widget.fields.where((f) => f.number)) {
      final text = _c[f.key]!.text.trim();
      final v = parseAmount(text);
      if (text.isNotEmpty && (v == null || v < 0 || v > 100)) _fieldErrors[f.key] = 'Enter 0 to 100.';
    }
    if (_fieldErrors.isNotEmpty) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.submit({for (final e in _c.entries) e.key: e.value.text.trim()});
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, widget.fallbackError));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            if (widget.help != null) ...[
              const SizedBox(height: 6),
              Text(widget.help!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.35)),
            ],
            const SizedBox(height: 14),
            for (final f in widget.fields)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  key: Key('sheet-${f.key}'),
                  controller: _c[f.key],
                  enabled: !_busy,
                  minLines: f.number ? 1 : 2,
                  maxLines: f.number ? 1 : 4,
                  keyboardType: f.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.multiline,
                  decoration: orderField(f.label, error: _fieldErrors[f.key]),
                ),
              ),
            if (_error != null) ...[InlineError(_error!), const SizedBox(height: 12)],
            PrimaryAction(key: const Key('sheet-submit'), label: widget.submitLabel, loading: _busy, onPressed: _go),
          ],
        ),
      ),
    );
  }
}
