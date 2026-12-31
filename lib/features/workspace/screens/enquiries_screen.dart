import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/services/enquiry_service.dart';
import '../../../core/services/report_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart' show callNumber;
import '../../../core/widgets/report_sheet.dart';
import '../../orders/widgets/order_widgets.dart' show InlineError;
import '../widgets/workspace_widgets.dart';

String _statusLabel(String s) => s == 'NEW' ? 'New' : (s == 'CONTACTED' ? 'Answered' : 'Closed');

/// Enquiries: the ones the company received (it replies and marks them), or, with [mine], the
/// ones the signed-in person sent. Pull down to refresh.
class EnquiriesScreen extends ConsumerStatefulWidget {
  final bool mine;
  const EnquiriesScreen({super.key, this.mine = false});

  @override
  ConsumerState<EnquiriesScreen> createState() => _EnquiriesScreenState();
}

class _EnquiriesScreenState extends ConsumerState<EnquiriesScreen> {
  List<Enquiry>? _rows;
  String? _error;
  String? _busy;

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final service = ref.read(enquiryServiceProvider);
      final rows = widget.mine ? await service.mine() : await service.received();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the enquiries.'));
    }
  }

  Future<void> _mark(Enquiry e, String status) async {
    setState(() {
      _busy = e.id;
      _error = null;
    });
    try {
      final saved = await ref.read(enquiryServiceProvider).setStatus(e.id, status);
      if (mounted) setState(() => _rows = [for (final r in _rows ?? const <Enquiry>[]) r.id == saved.id ? saved : r]);
    } catch (err) {
      if (mounted) setState(() => _error = failureText(err, 'Could not update the enquiry.'));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _mail(String email) async {
    try {
      await launchUrl(Uri(scheme: 'mailto', path: email));
    } catch (_) {
      // No mail app: the address is on the screen to copy.
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(widget.mine ? 'My enquiries' : 'Enquiries'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: rows == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  Text(
                    widget.mine
                        ? 'What you asked companies about while signed in. A company replies to your email or phone.'
                        : 'What people asked from your pages. Each one was also emailed to your company.',
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: EmptyView(
                        icon: LucideIcons.mailQuestion,
                        message: widget.mine ? 'You have not sent an enquiry while signed in yet.' : 'No enquiries yet.',
                      ),
                    )
                  else
                    for (final e in rows) _card(e),
                ],
              ),
            ),
    );
  }

  Widget _card(Enquiry e) {
    final answered = e.status != 'NEW';
    return Container(
      key: Key('enquiry-${e.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(highlighted: !widget.mine && !answered),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(e.subject, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              ),
              const SizedBox(width: 8),
              TagChip(
                _statusLabel(e.status),
                key: Key('enquiry-status-${e.id}'),
                background: answered ? const Color(0xFFE5E7EB) : const Color(0xFFFEF3C7),
                foreground: answered ? AppTheme.textSecondary : const Color(0xFF92400E),
              ),
            ],
          ),
          if (widget.mine && e.companyName.isNotEmpty && e.companyName != e.subject)
            Text(e.companyName, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
          if (e.createdAt != null)
            Text(shortDay(e.createdAt!.toLocal()), style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
          const SizedBox(height: 8),
          Text(e.message, style: const TextStyle(color: AppTheme.textPrimary, height: 1.35)),
          const SizedBox(height: 10),
          if (widget.mine)
            Text(
              answered
                  ? 'The company marked it as answered. Check your email or phone for its reply.'
                  : 'The company has not marked it as answered yet. It replies to your email or phone.',
              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            )
          else ...[
            Text(e.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  key: Key('enquiry-mail-${e.id}'),
                  onPressed: () => _mail(e.email),
                  icon: const Icon(LucideIcons.mail, size: 16),
                  label: Text(e.email),
                ),
                if (e.phone != null)
                  TextButton.icon(
                    key: Key('enquiry-call-${e.id}'),
                    onPressed: () => callNumber(e.phone!),
                    icon: const Icon(LucideIcons.phone, size: 16),
                    label: Text(e.phone!),
                  ),
              ],
            ),
            if (!_readOnly)
              Wrap(
                spacing: 8,
                children: [
                  if (e.status == 'NEW')
                    FilledButton(
                      key: Key('enquiry-answered-${e.id}'),
                      onPressed: _busy == e.id ? null : () => _mark(e, 'CONTACTED'),
                      child: const Text('Mark as answered'),
                    ),
                  if (e.status != 'CLOSED')
                    OutlinedButton(
                      key: Key('enquiry-close-${e.id}'),
                      onPressed: _busy == e.id ? null : () => _mark(e, 'CLOSED'),
                      child: const Text('Close'),
                    )
                  else
                    OutlinedButton(
                      key: Key('enquiry-reopen-${e.id}'),
                      onPressed: _busy == e.id ? null : () => _mark(e, 'NEW'),
                      child: const Text('Reopen'),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

/// What customers wrote about the company and its properties. The company cannot remove a
/// review; it reports one, like anyone else.
class ReceivedReviewsScreen extends ConsumerStatefulWidget {
  const ReceivedReviewsScreen({super.key});

  @override
  ConsumerState<ReceivedReviewsScreen> createState() => _ReceivedReviewsScreenState();
}

class _ReceivedReviewsScreenState extends ConsumerState<ReceivedReviewsScreen> {
  List<ReceivedReview>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await ref.read(enquiryServiceProvider).reviews();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the reviews.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Reviews'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: rows == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const Text(
                    'What customers wrote about your company and your properties. Everyone can read them on your public pages.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                  if (rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: EmptyView(icon: LucideIcons.star, message: 'No reviews yet.'),
                    )
                  else
                    for (final r in rows)
                      Container(
                        key: Key('review-${r.id}'),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: workspaceCard(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(r.userName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                                ),
                                for (var i = 0; i < 5; i++)
                                  Icon(Icons.star_rounded, size: 16, color: i < r.rating ? AppTheme.gold : AppTheme.borderColor),
                                if (ref.watch(myJoinRequestProvider).valueOrNull == null)
                                  ReportAction(target: ReportTarget.review, targetId: r.id, title: r.comment.isEmpty ? r.userName : r.comment),
                              ],
                            ),
                            Text(
                              r.propertyTitle ?? 'About your company',
                              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                            if (r.comment.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(r.comment, style: const TextStyle(color: AppTheme.textPrimary, height: 1.35)),
                            ],
                          ],
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}
