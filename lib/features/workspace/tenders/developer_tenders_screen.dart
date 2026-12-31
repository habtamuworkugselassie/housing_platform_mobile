import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/developer_tender_model.dart';
import '../../../core/providers/developer_tender_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../marketplace/widgets/tender_card.dart' show tenderStatusColors;
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../widgets/workspace_widgets.dart';
import 'developer_tender_detail_screen.dart';
import 'developer_tender_form_screen.dart';

/// A tender's status in the colours of the tender board; a draft is grey.
class DeveloperTenderStatusChip extends StatelessWidget {
  final String status;
  const DeveloperTenderStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tenderStatusColors(status);
    return TagChip(tenderStatusLabel(status), background: bg, foreground: fg);
  }
}

/// The developer's tenders: each with its deadline, invitations and bids. A tender opens in its
/// detail screen; "Post a tender" opens the form.
class DeveloperTendersScreen extends ConsumerStatefulWidget {
  const DeveloperTendersScreen({super.key});

  @override
  ConsumerState<DeveloperTendersScreen> createState() => _DeveloperTendersScreenState();
}

class _DeveloperTendersScreenState extends ConsumerState<DeveloperTendersScreen> {
  List<DeveloperTender>? _rows;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(developerTenderServiceProvider).mine();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      // A company that is not an approved developer is refused; the server says why.
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your tenders.'));
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('My tenders'),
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
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      const Text('Post tenders, follow invitations and bids, evaluate and award.',
                          style: TextStyle(color: AppTheme.textSecondary, height: 1.35)),
                      const SizedBox(height: 12),
                      // The rows stay when they cannot be read again; the reader is told they may be out of date.
                      if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                      if (!readOnly) ...[
                        PrimaryAction(
                          key: const Key('tender-new'),
                          label: 'Post a tender',
                          icon: LucideIcons.plus,
                          onPressed: () => _open(const DeveloperTenderFormScreen()),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (rows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 24),
                          child: EmptyView(
                            icon: LucideIcons.gavel,
                            message: 'No tenders yet.\nPost your first tender; eligible contractors are invited the moment it opens.',
                          ),
                        )
                      else
                        for (final t in rows) _row(t),
                    ],
                  ),
                ),
    );
  }

  Widget _row(DeveloperTender t) {
    final deadline = t.submissionDeadline;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(),
      child: InkWell(
        key: Key('tender-${t.id}'),
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        onTap: () => _open(DeveloperTenderDetailScreen(tenderId: t.id, initial: t)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(t.reference, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
                ),
                DeveloperTenderStatusChip(t.status),
              ]),
              const SizedBox(height: 6),
              Text(t.title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              if (t.categoryName.isNotEmpty) Text(t.categoryName, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: _fact('Deadline', deadline == null ? '—' : shortDay(deadline))),
                Expanded(child: _fact('Invited', '${t.invitationCount}')),
                Expanded(child: _fact('Bids', '${t.bidCount}')),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fact(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
      ]);
}
