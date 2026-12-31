import '../company/company_profile_screen.dart';
import '../../auth/screens/onboarding_role_screen.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/market_model.dart';
import '../../../core/models/order_model.dart';
import '../../../core/models/seller_model.dart';
import '../../../core/widgets/legal_links.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/services/join_request_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../widgets/workspace_widgets.dart';
import '../workspace_access.dart';
import '../workspace_groups.dart';
import '../workspace_providers.dart';
import 'seller_listing_form_screen.dart';
import 'seller_listings_screen.dart';
import 'seller_orders_screen.dart';
import 'seller_quotes_screen.dart';

const _intro = {
  PortalKind.developer: 'Your properties, buyers, tenders and construction projects in one place.',
  PortalKind.supplier: 'Your catalogue, quote requests, orders and tender invitations in one place.',
  PortalKind.builder: 'Your services, quote requests, tender invitations and projects in one place.',
  PortalKind.bank: 'Your credit products, financing offers and loan applications in one place.',
  PortalKind.insurance: 'Your services, quote requests and tender invitations in one place.',
  PortalKind.media: 'Your services, quote requests and expo presence in one place.',
  PortalKind.other: 'Everything your company does on Ethio Build Connect, in one place.',
  PortalKind.none: 'Everything your account can do on Ethio Build Connect, in one place.',
};

/// The company's home: who it is, the numbers that need watching, what is waiting on it, and a
/// tile for every workspace screen this account may open (see `workspace_groups.dart`).
class WorkspaceScreen extends ConsumerStatefulWidget {
  const WorkspaceScreen({super.key});

  @override
  ConsumerState<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends ConsumerState<WorkspaceScreen> {
  List<MarketListing>? _listings;
  List<QuoteRequest>? _quotes;
  SellerOrderStats? _stats;
  bool _loadingSell = false;
  bool _sellLoadedFor = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSell());
  }

  /// The Sell figures, read quietly: a figure that cannot be read is left out, as on the website.
  Future<void> _loadSell() async {
    final access = ref.read(workspaceAccessProvider);
    if (access == null || !access.showSell) return;
    _sellLoadedFor = true;
    setState(() => _loadingSell = true);
    final s = ref.read(sellerServiceProvider);
    Future<T?> quiet<T>(Future<T> f) => f.then<T?>((v) => v).catchError((Object _) => null);
    final results = await Future.wait<Object?>([quiet(s.listings()), quiet(s.quotes()), quiet(s.stats())]);
    if (!mounted) return;
    setState(() {
      _listings = results[0] as List<MarketListing>?;
      _quotes = results[1] as List<QuoteRequest>?;
      _stats = results[2] as SellerOrderStats?;
      _loadingSell = false;
    });
  }

  Future<void> _refresh() async {
    // Also asks whether a join request is still pending: an approval opens the workspace.
    ref.invalidate(myJoinRequestProvider);
    ref.invalidate(myOrganizationProvider);
    await ref.read(myOrganizationProvider.future).catchError((Object _) => null);
    await _loadSell();
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _loadSell();
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(workspaceAccessProvider);
    final orgState = ref.watch(myOrganizationProvider);
    // A seller role can arrive after the first frame (the organization's type changes the groups,
    // never the right to sell), so the Sell figures load once it is known.
    if (access != null && access.showSell && !_sellLoadedFor) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_sellLoadedFor) _loadSell();
      });
    }
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Company workspace'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: access == null
          ? const EmptyView(icon: LucideIcons.lock, message: 'Sign in to open your company workspace.')
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  _header(access, orgState),
                  if (ref.watch(myJoinRequestProvider).valueOrNull != null) ...[
                    const SizedBox(height: 12),
                    _pendingBanner(ref.watch(myJoinRequestProvider).valueOrNull!),
                  ],
                  if (orgState.hasError) ...[
                    const SizedBox(height: 10),
                    InlineError(failureText(orgState.error!, 'Could not load your company. Pull down to try again.')),
                  ],
                  if (!orgState.isLoading && !orgState.hasError && orgState.valueOrNull == null) ...[
                    const SizedBox(height: 12),
                    _noCompany(),
                  ],
                  ..._kpis(access),
                  ..._attention(access, orgState.valueOrNull),
                  for (final g in visibleWorkspaceGroups(access)) ...[
                    SectionTitle(g.title(access)),
                    TileGrid(children: [for (final i in g.items) _tile(i)]),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _header(WorkspaceAccess access, AsyncValue<MyOrganization?> orgState) {
    final org = orgState.valueOrNull;
    final first = ref.watch(authProvider).user?.firstName ?? '';
    return Container(
      key: const Key('workspace-header'),
      padding: const EdgeInsets.all(16),
      decoration: workspaceCard(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          org != null
              ? CompanyLogo(name: org.name, logoUrl: org.logoUrl, size: 60)
              : Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(13)),
                  child: const Icon(LucideIcons.store, color: AppTheme.primaryColor),
                ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('YOUR WORKSPACE',
                    style: TextStyle(fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark)),
                const SizedBox(height: 2),
                Text(org?.name ?? (first.isEmpty ? 'Hello' : '${tr('Hello')} $first'),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                if (orgState.isLoading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                if (org != null) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (org.type != null)
                      Text(organizationTypeLabel(org.type), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                    org.approved
                        ? const TagChip('Approved', key: Key('org-status'), background: Color(0xFFD1FAE5), foreground: Color(0xFF047857))
                        : const TagChip('Under review', key: Key('org-status'), background: Color(0xFFFEF3C7), foreground: AppTheme.goldText),
                    if (org.sponsorshipType != null)
                      TagChip(_sponsorChip(org.sponsorshipType!), background: AppTheme.goldBright, foreground: AppTheme.brandDeep),
                    if (org.verificationLevel == 'FULL')
                      const TagChip('Verified', background: Color(0xFFDBEAFE), foreground: Color(0xFF1D4ED8)),
                  ]),
                ],
                const SizedBox(height: 6),
                Text(org == null ? _intro[PortalKind.none]! : _intro[access.kind]!,
                    style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _noCompany() => Container(
        key: const Key('workspace-no-company'),
        padding: const EdgeInsets.all(14),
        decoration: workspaceCard(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Register a company to sell, bid on tenders or post tenders. Buying and ordering works with any account.',
              style: TextStyle(color: AppTheme.textSecondary, height: 1.35)),
          const SizedBox(height: 10),
          SecondaryAction(
            label: 'Register your company on the website',
            icon: LucideIcons.externalLink,
            onPressed: () => launchUrl(Uri.parse(LegalPages.webPage('/register-company')), mode: LaunchMode.externalApplication),
          ),
        ]),
      );

  /// Waiting for the company's admin to approve this account: browse only, nothing can change.
  Widget _pendingBanner(JoinRequest r) {
    return Container(
      key: const Key('workspace-pending-banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
        border: Border.all(color: const Color(0xFFF2C94C)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(LucideIcons.hourglass, size: 18, color: AppTheme.goldText),
            SizedBox(width: 8),
            Expanded(
              child: Text('Your request to join this company is waiting for approval.',
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF8A6D00), height: 1.35)),
            ),
          ]),
          if (r.organizationName != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: Text(r.organizationName!, style: const TextStyle(fontSize: 13, color: Color(0xFF8A6D00), fontWeight: FontWeight.w600)),
            ),
          ],
          const Padding(
            padding: EdgeInsets.only(left: 26, top: 4),
            child: Text("You can look around the workspace but not make changes until the company's admin approves you.",
                style: TextStyle(fontSize: 12.5, color: Color(0xFF8A6D00), height: 1.35)),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('withdraw-join'),
              onPressed: () => _withdraw(r),
              child: const Text('Withdraw request'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _withdraw(JoinRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: const Text('Withdraw your request to join this company?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Withdraw request')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(joinRequestServiceProvider).withdraw(r.id);
      // The server made the account a buyer again with no company: take the new role, then let it
      // choose a role or another company, as the website does.
      await ref.read(authProvider.notifier).reloadAccount();
      ref.invalidate(myJoinRequestProvider);
      ref.invalidate(myOrganizationProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your request was withdrawn.')));
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OnboardingRoleScreen()));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.error),
      );
    }
  }

  int get _published => _listings?.where((l) => l.status == 'PUBLISHED').length ?? 0;
  int get _inReview => _listings?.where((l) => l.status == 'PENDING_REVIEW').length ?? 0;
  int get _openQuotes => _quotes?.where((q) => q.status == 'OPEN').length ?? 0;
  int get _ordersToAct => (_stats?.placed ?? 0) + (_stats?.paid ?? 0);

  /// The website's tiles for this slice (listings, quote requests, orders), per organization kind.
  List<Widget> _kpis(WorkspaceAccess a) {
    if (!a.showSell) return const [];
    String v(int n) => _loadingSell ? '…' : '$n';
    final listings = KpiTile(
      key: const Key('kpi-listings'),
      icon: LucideIcons.tag,
      label: 'Published listings',
      value: v(_published),
      sub: _inReview > 0 ? '$_inReview awaiting admin review' : 'Live on the marketplace',
      warn: _inReview > 0,
      onTap: () => _push(const SellerListingsScreen()),
    );
    final quotes = KpiTile(
      key: const Key('kpi-quotes'),
      icon: LucideIcons.fileText,
      label: 'Quote requests',
      value: v(_openQuotes),
      sub: _openQuotes > 0 ? 'Waiting for your quote' : 'None open',
      warn: _openQuotes > 0,
      onTap: () => _push(const SellerQuotesScreen()),
    );
    final orders = KpiTile(
      key: const Key('kpi-orders'),
      icon: LucideIcons.shoppingBag,
      label: 'Orders to act on',
      value: v(_ordersToAct),
      sub: _stats == null ? null : '${_stats!.dispatched} on the way',
      warn: _ordersToAct > 0,
      onTap: () => _push(const SellerOrdersScreen()),
    );
    final tiles = switch (a.kind) {
      PortalKind.developer => [quotes],
      PortalKind.bank => <Widget>[],
      PortalKind.builder || PortalKind.insurance || PortalKind.media || PortalKind.other => [listings, quotes],
      _ => [listings, quotes, if (a.showSellerOrders) orders],
    };
    if (tiles.isEmpty) return const [];
    return [const SizedBox(height: 14), TileGrid(children: tiles)];
  }

  List<Widget> _attention(WorkspaceAccess a, MyOrganization? org) {
    final rows = <Widget>[];
    if (org != null && !org.approved) {
      rows.add(AttentionRow(
          key: const Key('attention-review'),
          icon: LucideIcons.hourglass,
          warn: true,
          label: 'Your company is under review; complete the profile so it goes live faster',
          onTap: () => _push(const CompanyProfileScreen())));
    }
    if (org != null && org.logoUrl == null) {
      rows.add(AttentionRow(
          key: const Key('attention-logo'), icon: LucideIcons.image, label: 'Add a company logo', onTap: () => _push(const CompanyProfileScreen())));
    }
    if (org != null && org.description == null) {
      rows.add(AttentionRow(
          key: const Key('attention-description'),
          icon: LucideIcons.notebookPen,
          label: 'Write a short company description',
          onTap: () => _push(const CompanyProfileScreen())));
    }
    if (a.showSell && !_loadingSell) {
      if (_openQuotes > 0) {
        rows.add(AttentionRow(
            key: const Key('attention-quotes'),
            icon: LucideIcons.fileText,
            warn: true,
            label: '$_openQuotes quote requests waiting for a reply',
            onTap: () => _push(const SellerQuotesScreen())));
      }
      if (a.showSellerOrders && (_stats?.placed ?? 0) > 0) {
        rows.add(AttentionRow(
            key: const Key('attention-placed'),
            icon: LucideIcons.packagePlus,
            warn: true,
            label: '${_stats!.placed} new orders to accept',
            onTap: () => _push(const SellerOrdersScreen())));
      }
      if (a.showSellerOrders && (_stats?.paid ?? 0) > 0) {
        rows.add(AttentionRow(
            key: const Key('attention-paid'),
            icon: LucideIcons.truck,
            warn: true,
            label: '${_stats!.paid} paid orders to dispatch',
            onTap: () => _push(const SellerOrdersScreen())));
      }
      if (_inReview > 0) {
        rows.add(AttentionRow(
            icon: LucideIcons.clipboardCheck, label: '$_inReview listings awaiting admin review', onTap: () => _push(const SellerListingsScreen())));
      }
      if (a.kind != PortalKind.developer && _listings != null && _listings!.isEmpty) {
        rows.add(AttentionRow(
            key: const Key('attention-first-listing'),
            icon: LucideIcons.circlePlus,
            label: 'Add your first product or service',
            onTap: () => _push(const SellerListingFormScreen())));
      }
    }
    return [
      const SectionTitle('Needs your attention'),
      Container(
        key: const Key('workspace-attention'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: workspaceCard(),
        child: rows.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Nothing waiting on you. Nice.', style: TextStyle(color: AppTheme.textSecondary)),
              )
            : Column(children: [
                for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: 1, color: AppTheme.borderColor), r],
              ]),
      ),
    ];
  }

  Widget _tile(WorkspaceItem item) {
    return Material(
      color: AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppTheme.borderColor)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('ws-${item.id}'),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: item.builder));
          if (mounted) _loadSell();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(item.icon, color: AppTheme.primaryColor, size: 22),
              const SizedBox(height: 8),
              Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
              const SizedBox(height: 2),
              Text(item.description, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sponsor badge, one sentence per tier so each is translated whole.
String _sponsorChip(String type) => switch (type.toUpperCase()) {
      'EXCLUSIVE' => 'Exclusive sponsor',
      'PLATINUM' || 'PREMIUM' => 'Platinum sponsor',
      'GOLD' => 'Gold sponsor',
      'SILVER' => 'Silver sponsor',
      'BRONZE' => 'Bronze sponsor',
      _ => 'Sponsor',
    };
