import '../../orders/widgets/order_widgets.dart';
import '../../../core/network/api_exceptions.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/bid_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/providers/bid_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart' show SectionTitle;
import '../../marketplace/screens/tender_detail_screen.dart';
import '../../marketplace/widgets/tender_card.dart';
import '../widgets/bid_widgets.dart';
import 'bid_form_screen.dart';

/// A company's tenders: those it was invited to, and the bids it has made.
class MyBidsScreen extends ConsumerStatefulWidget {
  const MyBidsScreen({super.key});

  @override
  ConsumerState<MyBidsScreen> createState() => _MyBidsScreenState();
}

class _MyBidsScreenState extends ConsumerState<MyBidsScreen> {
  List<Tender>? _invited;
  List<Bid>? _bids;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final service = ref.read(bidServiceProvider);
      final invitedCall = service.invitations(), bidsCall = service.mine();
      // Future.wait hands over the server's own failure, which says why an account is refused.
      await Future.wait([invitedCall, bidsCall]);
      final invited = await invitedCall, bids = await bidsCall;
      if (mounted) {
        setState(() {
          _invited = invited;
          _bids = bids;
        });
      }
    } catch (e) {
      // An account with no company is refused here; the server's sentence says so.
      if (mounted) setState(() => _error = bidFailure(e, 'Could not load your bids.'));
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  String? _declining;
  String? _declineError;

  /// Says no to an invitation, after asking; the tender leaves the invited list.
  Future<void> _decline(Tender t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Decline this invitation?'),
        content: Text('${t.developer.name} will see that you are not bidding on "${t.title}".'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep it')),
          TextButton(key: const Key('decline-yes'), onPressed: () => Navigator.pop(dialog, true), child: const Text('Decline')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _declining = t.id;
      _declineError = null;
    });
    try {
      await ref.read(bidServiceProvider).decline(t.id);
      if (mounted) await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _declineError = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not decline the invitation.');
      }
    } finally {
      if (mounted) setState(() => _declining = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invited = _invited, bids = _bids;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My bids'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _error != null
          ? LoadErrorView(message: _error, onRetry: _load)
          : invited == null || bids == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: invited.isEmpty && bids.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 120),
                          EmptyView(
                              icon: LucideIcons.gavel,
                              message: 'No invitations and no bids yet.\nOpen tenders are under Marketplace, Tenders.'),
                        ])
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          children: [
                            const SectionTitle('Invited tenders'),
                            if (invited.isEmpty)
                              const Text('No invitations yet.', style: TextStyle(color: AppTheme.textSecondary)),
                            if (_declineError != null) ...[InlineError(_declineError!), const SizedBox(height: 10)],
                            for (final t in invited)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    TenderCard(tender: t, onTap: () => _open(TenderDetailScreen(reference: t.reference, initial: t))),
                                    // Waiting for the company admin's approval: shown, nothing can be changed.
                                    if (t.status == 'OPEN' && t.myBid == null && ref.watch(myJoinRequestProvider).valueOrNull == null)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          key: Key('decline-${t.id}'),
                                          onPressed: _declining == t.id ? null : () => _decline(t),
                                          child: const Text('Not interested'),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            const SectionTitle('My bids'),
                            if (bids.isEmpty)
                              const Text('You have not bid on a tender yet.', style: TextStyle(color: AppTheme.textSecondary)),
                            for (final b in bids)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Material(
                                  color: AppTheme.surfaceColor,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                                    side: const BorderSide(color: AppTheme.borderColor),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    key: Key('bid-${b.id}'),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    onTap: () => _open(BidFormScreen(reference: b.tenderReference)),
                                    title: Text(b.tenderTitle,
                                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Text(
                                        '${[b.tenderReference, if (b.updatedAt != null) 'updated ${bidDay(b.updatedAt!)}'].join(' · ')}\n${b.amountLabel}'),
                                    isThreeLine: true,
                                    trailing: BidStatusChip(b.status),
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
    );
  }
}
