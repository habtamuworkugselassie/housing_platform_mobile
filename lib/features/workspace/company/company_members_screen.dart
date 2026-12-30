import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/services/join_request_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';

/// The company admin's queue of people asking to join. Approve someone to give them full access;
/// until then they are read-only. Mirrors the website's `/workspace/company/members`. The server
/// decides who may approve (a real-estate super agent or the primary contact); a non-admin gets a
/// 403 and sees a plain message.
class CompanyMembersScreen extends ConsumerStatefulWidget {
  const CompanyMembersScreen({super.key});

  @override
  ConsumerState<CompanyMembersScreen> createState() => _CompanyMembersScreenState();
}

class _CompanyMembersScreenState extends ConsumerState<CompanyMembersScreen> {
  List<JoinRequest>? _requests;
  bool _loading = true;
  bool _forbidden = false;
  bool _selfPending = false;
  String? _error;
  String? _orgId;
  final _acting = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _forbidden = false;
    });
    try {
      // If the viewer is themselves waiting to be approved, they cannot review others.
      final mine = await ref.read(joinRequestServiceProvider).mine();
      if (mine != null) {
        if (mounted) setState(() => _selfPending = true);
        return;
      }
      final org = await ref.read(myOrganizationProvider.future);
      _orgId = org?.id;
      if (_orgId == null || _orgId!.isEmpty) {
        if (mounted) setState(() => _forbidden = true);
        return;
      }
      final rows = await ref.read(joinRequestServiceProvider).listForCompany(_orgId!);
      if (mounted) setState(() => _requests = rows);
    } catch (e) {
      final status = _statusOf(e);
      if (mounted) {
        setState(() {
          if (status == 403) {
            _forbidden = true;
          } else {
            _error = e.toString().replaceFirst('Exception: ', '');
          }
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? _statusOf(Object e) {
    final s = e.toString();
    if (s.contains('403')) return 403;
    try {
      final dynamic d = e;
      return d.response?.statusCode as int?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _approve(JoinRequest r) async {
    if (_orgId == null) return;
    setState(() => _acting.add(r.id));
    try {
      await ref.read(joinRequestServiceProvider).approve(_orgId!, r.id);
      if (mounted) setState(() => _requests = _requests?.where((x) => x.id != r.id).toList());
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _acting.remove(r.id));
    }
  }

  Future<void> _decline(JoinRequest r) async {
    if (_orgId == null) return;
    final note = await _askNote();
    if (note == null) return; // cancelled
    setState(() => _acting.add(r.id));
    try {
      await ref.read(joinRequestServiceProvider).reject(_orgId!, r.id, note: note.isEmpty ? null : note);
      if (mounted) setState(() => _requests = _requests?.where((x) => x.id != r.id).toList());
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _acting.remove(r.id));
    }
  }

  Future<String?> _askNote() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline this request?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('The person is removed from your company. You can add a short reason.'),
          const SizedBox(height: 10),
          TextField(
            key: const Key('decline-note'),
            controller: controller,
            maxLines: 3,
            maxLength: 2000,
            decoration: InputDecoration(labelText: tr('Reason (optional)'), border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Decline')),
        ],
      ),
    );
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('Team members'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_selfPending) {
      return const EmptyView(
        key: Key('members-self-pending'),
        icon: LucideIcons.hourglass,
        message: 'Your own request to join this company is still waiting for approval, so you cannot review other requests yet.',
      );
    }
    if (_forbidden) {
      return const EmptyView(key: Key('members-forbidden'), icon: LucideIcons.lock, message: "Only your company's admin can review requests to join.");
    }
    if (_error != null) return LoadErrorView(message: _error, onRetry: _load);
    final rows = _requests ?? const [];
    if (rows.isEmpty) {
      return const EmptyView(key: Key('members-empty'), icon: LucideIcons.users, message: 'No one is waiting to join right now.');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        itemCount: rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _card(rows[i]),
      ),
    );
  }

  Widget _card(JoinRequest r) {
    final busy = _acting.contains(r.id);
    return Container(
      key: Key('join-${r.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.applicantName ?? r.applicantEmail ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppTheme.textPrimary)),
          if (r.applicantEmail != null) ...[
            const SizedBox(height: 2),
            Text(r.applicantEmail!, style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary)),
          ],
          const SizedBox(height: 4),
          Text(_roleLabel(r.requestedRole), style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
              key: Key('join-reject-${r.id}'),
              onPressed: busy ? null : () => _decline(r),
              style: TextButton.styleFrom(foregroundColor: AppTheme.error),
              child: const Text('Decline'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              key: Key('join-approve-${r.id}'),
              onPressed: busy ? null : () => _approve(r),
              child: busy
                  ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Approve'),
            ),
          ]),
        ],
      ),
    );
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'REALTOR':
        return tr('Real estate agent');
      case 'BANKER':
        return tr('Banker');
      case 'SUPPLIER':
        return tr('Supplier');
      default:
        return role ?? '';
    }
  }
}
