import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';
import 'package:housing_platform_mobile/core/services/report_service.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import '../../../core/widgets/action_buttons.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/market_model.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../bids/screens/bid_form_screen.dart';
import '../../bids/widgets/bid_widgets.dart';
import '../../orders/widgets/order_widgets.dart' show InlineError, ensureSignedIn;
import '../widgets/tender_card.dart';
import 'listing_detail_screen.dart' show FactRows;
import 'organization_detail_screen.dart';

/// A tender: scope, dates, who may bid, documents, questions, and the way in to bidding.
/// The main button follows what the server says the reader may do: submit a bid, update it,
/// or read it; a reader who may not bid sees why.
class TenderDetailScreen extends ConsumerStatefulWidget {
  final String reference;
  final Tender? initial;
  const TenderDetailScreen({super.key, required this.reference, this.initial});

  @override
  ConsumerState<TenderDetailScreen> createState() => _TenderDetailScreenState();
}

class _TenderDetailScreenState extends ConsumerState<TenderDetailScreen> {
  Tender? _tender;
  String? _error;

  /// True once the server has answered for this reader. A tender handed over from a list does
  /// not say who may bid.
  bool _fresh = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _tender = widget.initial;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final fresh = await ref.read(marketServiceProvider).tender(widget.reference);
      if (mounted) {
        setState(() {
          _tender = fresh;
          _fresh = true;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _fresh = false;
          _error = 'Could not load this tender.';
        });
      }
    }
  }

  Future<void> _openBid(Tender t) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => BidFormScreen(reference: t.reference)));
    if (mounted) _load();
  }

  /// The sign-in door for a visitor; the tender is read again as the person who signed in.
  Future<void> _signIn() async {
    if (await ensureSignedIn(context, ref) && mounted) _load();
  }

  /// The page's main action, from what the server allows.
  List<Widget> _actions(Tender t) {
    final e = _fresh ? t.eligibility : null;
    if (e == null) {
      return [PrimaryAction(key: const Key('tender-bid-button'), label: 'Submit a bid', icon: LucideIcons.gavel, loading: _loading, onPressed: null)];
    }
    if (e.canBid) {
      return [
        PrimaryAction(
          key: const Key('tender-bid-button'),
          label: t.myBid?.live == true ? 'Update my bid' : 'Submit a bid',
          icon: LucideIcons.gavel,
          onPressed: () => _openBid(t),
        ),
      ];
    }
    if (t.myBid != null) {
      return [PrimaryAction(key: const Key('tender-bid-button'), label: 'View my bid', icon: LucideIcons.fileText, onPressed: () => _openBid(t))];
    }
    return [
      if (!e.signedIn) SecondaryAction(key: const Key('tender-sign-in'), label: 'Sign in to bid', icon: LucideIcons.logIn, onPressed: _signIn),
      const PrimaryAction(key: Key('tender-bid-button'), label: 'Submit a bid', icon: LucideIcons.gavel, onPressed: null),
    ];
  }

  String get _webUrl => '${ApiConfig.baseOrigin}/marketplace/tenders/${widget.reference}';

  static String _day(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tender = _tender;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (tender != null)
            IconButton(
              tooltip: trn('Share'),
              icon: const Icon(LucideIcons.share2, size: 20),
              onPressed: () => Share.share('${tender.title}\n$_webUrl'),
            ),
          if (tender != null) ReportAction(target: ReportTarget.tender, targetId: tender.reference, title: tender.title),
        ],
      ),
      body: tender == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : _body(context, tender),
      bottomNavigationBar: tender == null ? null : BottomActionBar(children: _actions(tender)),
    );
  }

  /// "Can you bid?": the checklist, the reader's own bid when there is one, and the website link.
  Widget _bidding(Tender t) {
    final e = _fresh ? t.eligibility : null;
    final bid = _fresh ? t.myBid : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (e != null)
          EligibilityChecklist(tender: t, eligibility: e)
        else if (_error != null) ...[
          const InlineError('Could not check whether you can bid. Check your connection and try again.'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(key: const Key('tender-retry'), onPressed: _load, icon: const Icon(LucideIcons.refreshCw, size: 18), label: const Text('Retry')),
          ),
        ] else if (!_fresh)
          const Text('Checking whether you can bid.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
        if (bid != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('Your bid', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
              const SizedBox(width: 8),
              BidStatusChip(bid.status),
              if (bid.unsealed && bid.totalAmount != null) ...[
                const SizedBox(width: 8),
                Expanded(child: Text(bid.amountLabel, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
              ],
            ],
          ),
        ],
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('tender-web-button'),
            onPressed: () => launchUrl(Uri.parse(_webUrl), mode: LaunchMode.externalApplication),
            icon: const Icon(LucideIcons.externalLink, size: 16),
            label: const Text('Open on the website'),
          ),
        ),
      ],
    );
  }

  Widget _questions(Tender t) {
    final canAsk = _fresh && t.eligibility?.canBid == true && t.status == 'OPEN';
    final closed = t.questionsDeadline != null && DateTime.now().isAfter(t.questionsDeadline!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Published answers are visible to every bidder.', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        if (t.questions.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('No questions yet.', style: TextStyle(color: AppTheme.textSecondary)),
          ),
        for (final q in t.questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(q.question, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                if (q.mine || q.askedAt != null)
                  Text([if (q.askedAt != null) _day(q.askedAt!), if (q.mine) 'your question'].join(' · '),
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                const SizedBox(height: 2),
                if (q.answer != null)
                  Text(q.answer!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.4))
                else
                  const Text("Awaiting the developer's answer",
                      style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppTheme.textSecondary)),
              ],
            ),
          ),
        if (canAsk && closed)
          Text('Questions closed on ${_day(t.questionsDeadline!)}.', style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary))
        else if (canAsk)
          AskQuestionForm(tenderId: t.id, onAsked: (fresh) => setState(() => _tender = fresh)),
      ],
    );
  }

  Widget _body(BuildContext context, Tender t) {
    final (bg, fg) = tenderStatusColors(t.status);
    final deadline = t.deadlineLabel();
    final dates = <String, String>{
      if (t.publishedAt != null) 'Published': _day(t.publishedAt!),
      if (t.questionsDeadline != null) 'Questions close': _day(t.questionsDeadline!),
      if (t.submissionDeadline != null) 'Bids close': _day(t.submissionDeadline!),
      if (t.openingAt != null) 'Bid opening': _day(t.openingAt!),
      if (t.expectedAwardAt != null) 'Expected award': _day(t.expectedAwardAt!),
    };
    final terms = <String, String>{
      'Budget': t.budgetVisible ? t.budgetLabel : 'Undisclosed',
      'Evaluation': t.evaluationMethod == 'WEIGHTED' ? 'Weighted score' : 'Lowest price',
      if (t.eligibleOrgTypes.isNotEmpty) 'Who may bid': t.eligibleOrgTypes.map(organizationTypeLabel).join(', '),
      'Verification needed': switch (t.minVerification) { 'FULL' => 'Fully verified', 'HALF' => 'Half verified', _ => 'None' },
      if (t.siteLocation != null) 'Site': t.siteLocation!,
      if (t.region != null) 'Region': t.region!,
      // Bids stay sealed until the opening, so the count is shown only afterwards.
      if (t.openedAt != null) 'Bids received': '${t.bidCount}',
      if (t.awardedTo != null) 'Awarded to': t.awardedTo!,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(
          children: [
            Text(t.reference, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
            const SizedBox(width: 8),
            TagChip(t.statusLabel, background: bg, foreground: fg),
            if (t.visibility == 'INVITED') ...[
              const SizedBox(width: 6),
              const TagChip('Invited', background: Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Text(t.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.textPrimary, height: 1.2)),
        const SizedBox(height: 6),
        Text(
          [tr(t.categoryName), if (deadline != null) deadline].where((e) => e.isNotEmpty).join(' · '),
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 16),
        Material(
          color: AppTheme.surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            side: const BorderSide(color: AppTheme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: t.developer.id.isEmpty
                ? null
                : () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: t.developer.id))),
            leading: CompanyLogo(name: t.developer.name, logoUrl: t.developer.logoUrl, size: 44),
            title: Row(
              children: [
                Flexible(
                    child: Text(t.developer.name, style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                if (t.developer.verified) ...[
                  const SizedBox(width: 4),
                  const Icon(LucideIcons.badgeCheck, size: 16, color: AppTheme.verifiedBadgeBlue),
                ],
              ],
            ),
            subtitle: const Text('Posted by'),
            trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
          ),
        ),
        _section('Can you bid?', _bidding(t)),
        if (t.scope != null) _section('Scope', Text(t.scope!, style: const TextStyle(color: AppTheme.textPrimary, height: 1.5))),
        _section('Terms', FactRows(terms)),
        if (dates.isNotEmpty) _section('Dates', FactRows(dates)),
        if (t.requiredDocuments.isNotEmpty)
          _section(
            'Documents a bidder must provide',
            Wrap(spacing: 6, runSpacing: 6, children: [for (final d in t.requiredDocuments) TagChip(d)]),
          ),
        if (t.documents.isNotEmpty)
          _section(
            'Tender documents',
            Column(
              children: [
                for (final d in t.documents)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(LucideIcons.fileText, color: AppTheme.primaryColor),
                    title: Text(d.name),
                    trailing: const Icon(LucideIcons.externalLink, size: 16),
                    onTap: () => launchUrl(Uri.parse(mediaUrl(d.url) ?? d.url), mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
          ),
        _section('Questions and answers', _questions(t)),
      ],
    );
  }

  Widget _section(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
