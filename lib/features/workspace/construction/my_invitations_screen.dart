import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/providers/construction_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'project_detail_screen.dart';

/// Construction projects of other companies the signed-in person is invited to (a subcontractor,
/// a consultant, the client): they accept or decline, and a project joined opens from here.
class MyInvitationsScreen extends ConsumerStatefulWidget {
  const MyInvitationsScreen({super.key});

  @override
  ConsumerState<MyInvitationsScreen> createState() => _MyInvitationsScreenState();
}

class _MyInvitationsScreenState extends ConsumerState<MyInvitationsScreen> {
  List<ProjectInvitation>? _rows;
  bool _busy = false;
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
      final rows = await ref.read(constructionServiceProvider).myInvitations();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load your invitations.'));
    }
  }

  Future<void> _answer(ProjectInvitation i, bool accept) async {
    if (!accept) {
      final sure = await showActionSheet<bool>(
        context,
        key: const Key('invitation-decline-sheet'),
        title: 'Decline the invitation?',
        help: i.projectName,
        submitLabel: 'Decline',
        danger: true,
        submit: (_) async => true,
      );
      if (sure != true) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(constructionServiceProvider).answerInvitation(i.id, accept: accept);
      if (mounted) setState(() => _notice = accept ? tr('You take part in {1} now.').replaceAll('{1}', i.projectName) : tr('Invitation declined.'));
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not answer the invitation.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(leading: const CustomBackButton(), title: const Text('Projects shared with me'), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
      body: rows == null
          ? (_error != null ? LoadErrorView(message: _error, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  const Text(
                      'Construction projects of other companies you are invited to, as a subcontractor, a consultant or the client. Accept to take part; what you can do there depends on your role.',
                      style: TextStyle(color: AppTheme.textSecondary)),
                  const SizedBox(height: 12),
                  if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
                  if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
                  if (rows.isEmpty)
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text('No one has invited you to a project.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)))
                  else
                    for (final i in rows)
                      InkWell(
                        key: Key('invitation-${i.id}'),
                        onTap: i.waiting ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: i.projectId))),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: workspaceCard(),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(i.projectName, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                            const SizedBox(height: 2),
                            Text(
                              [
                                tr(enumLabel(i.role)),
                                if (i.companyName != null) i.companyName!,
                                if (i.invitedByName != null) tr('Invited by {1}').replaceAll('{1}', i.invitedByName!),
                              ].join(' · '),
                              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                            ),
                            const SizedBox(height: 6),
                            TagChip(i.waiting ? 'Waiting for your answer' : 'Taking part'),
                            if (i.waiting) ...[
                              const SizedBox(height: 10),
                              Row(children: [
                                Expanded(
                                    child: PrimaryAction(
                                        key: Key('invitation-accept-${i.id}'), label: 'Accept', icon: LucideIcons.check, onPressed: _busy ? null : () => _answer(i, true))),
                                const SizedBox(width: 10),
                                Expanded(
                                    child: SecondaryAction(
                                        key: Key('invitation-decline-${i.id}'),
                                        label: 'Decline',
                                        icon: LucideIcons.x,
                                        danger: true,
                                        onPressed: _busy ? null : () => _answer(i, false))),
                              ]),
                            ],
                          ]),
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}
