import 'package:flutter/material.dart';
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
import '../widgets/tender_card.dart';
import 'listing_detail_screen.dart' show FactRows;
import 'organization_detail_screen.dart';

/// A tender, to read: scope, dates, who may bid, documents and answered questions.
/// Bidding is done on the website, where a company's documents and team are at hand.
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

  @override
  void initState() {
    super.initState();
    _tender = widget.initial;
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final fresh = await ref.read(marketServiceProvider).tender(widget.reference);
      if (mounted) setState(() => _tender = fresh);
    } catch (_) {
      if (mounted && _tender == null) setState(() => _error = 'Could not load this tender.');
    }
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
              tooltip: 'Share',
              icon: const Icon(LucideIcons.share2, size: 20),
              onPressed: () => Share.share('${tender.title}\n$_webUrl'),
            ),
        ],
      ),
      body: tender == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : _body(context, tender),
      bottomNavigationBar: tender == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: ElevatedButton.icon(
                key: const Key('tender-web-button'),
                onPressed: () => launchUrl(Uri.parse(_webUrl), mode: LaunchMode.externalApplication),
                icon: const Icon(LucideIcons.externalLink, size: 18),
                label: Text(tender.acceptingBids ? 'Bid on the website' : 'Open on the website'),
              ),
            ),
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
    final answered = t.questions.where((q) => q.answer != null).toList();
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
          [t.categoryName, if (deadline != null) deadline].where((e) => e.isNotEmpty).join(' · '),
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
        if (answered.isNotEmpty)
          _section(
            'Questions and answers',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final q in answered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(q.question, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                        const SizedBox(height: 2),
                        Text(q.answer!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.4)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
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
