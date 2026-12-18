import 'package:housing_platform_mobile/core/services/report_service.dart';
import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/media_helper.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/live_broadcast_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/custom_back_button.dart';
import 'go_live_screen.dart';
import 'live_viewer_screen.dart';
import '../../../core/widgets/brand.dart';

/// Public wall of currently-live streams, with a shortcut to start your own.
class LiveBroadcastsScreen extends ConsumerStatefulWidget {
  /// Hidden when the screen is used as a root bottom-nav tab.
  final bool showBackButton;

  const LiveBroadcastsScreen({Key? key, this.showBackButton = true}) : super(key: key);

  @override
  ConsumerState<LiveBroadcastsScreen> createState() => _LiveBroadcastsScreenState();
}

class _LiveBroadcastsScreenState extends ConsumerState<LiveBroadcastsScreen> {
  bool _loading = true;
  String? _error;
  List<LiveBroadcast> _live = [];
  List<LiveBroadcast> _replays = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = ref.read(liveServiceProvider);
      final list = await service.listLive();
      if (mounted) setState(() => _live = list);
      // Replays are an extra: when they cannot be read the live list still shows.
      try {
        final replays = await service.listReplays();
        if (mounted) setState(() => _replays = replays);
      } catch (_) {}
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goLive() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const GoLiveScreen()))
        .then((_) => _load());
  }

  void _watch(LiveBroadcast b) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => LiveViewerScreen(broadcast: b)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: widget.showBackButton
          ? AppBar(
              leading: const CustomBackButton(),
              backgroundColor: AppTheme.scaffoldBackgroundColor,
              elevation: 0,
            )
          : null,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _goLive,
        backgroundColor: AppTheme.goldBright,
        foregroundColor: AppTheme.brandDeep,
        icon: const Icon(LucideIcons.radio),
        label: const Text('Go live'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, widget.showBackButton ? 0 : 12, 16, 12),
              child: SectionHeader(
                // Short on purpose: on the tab, the language, saved and account buttons float over
                // the top right of this line.
                eyebrow: 'Expo',
                title: 'Live now',
                subtitle: 'Watch exhibitors and organizers broadcasting from the floor, or go live from your own booth.',
                action: !widget.showBackButton
                    ? null
                    : IconButton.filledTonal(
                  onPressed: _loading ? null : _load,
                  icon: const Icon(LucideIcons.refreshCw, size: 18),
                  style: IconButton.styleFrom(backgroundColor: AppTheme.violet50, foregroundColor: AppTheme.primaryColorDark),
                  tooltip: trn('Refresh'),
                ),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _emptyState(
        icon: LucideIcons.wifiOff,
        title: 'Could not load live streams',
        subtitle: _error!,
      );
    }
    // Broadcasts this person reported are gone from their wall.
    final hidden = ref.watch(hiddenContentProvider);
    bool shown(LiveBroadcast b) => !hidden.contains(HiddenContentNotifier.keyOf(ReportTarget.liveBroadcast, b.id));
    final live = _live.where(shown).toList();
    final replays = _replays.where(shown).toList();
    if (live.isEmpty && replays.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            _emptyState(
              icon: LucideIcons.video,
              title: 'No live streams right now',
              subtitle: 'Check back during the exhibition, or start your own broadcast.',
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (live.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Nobody is live right now. Watch a replay below, or start your own broadcast.',
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
          for (final b in live) Padding(padding: const EdgeInsets.only(bottom: 12), child: _liveCard(b)),
          if (replays.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(top: 8, bottom: 10),
              child: Text('Replays', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            ),
            for (final b in replays) Padding(padding: const EdgeInsets.only(bottom: 12), child: _replayCard(b)),
          ],
        ],
      ),
    );
  }

  /// A recording opens in the phone's video player or browser.
  Widget _replayCard(LiveBroadcast b) {
    return InkWell(
      key: Key('replay-${b.id}'),
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      onTap: () => launchUrl(Uri.parse(mediaUrl(b.recordingUrl) ?? b.recordingUrl!), mode: LaunchMode.externalApplication),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.cardDecoration,
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(color: AppTheme.violet50, shape: BoxShape.circle),
              child: const Icon(LucideIcons.circlePlay, color: AppTheme.primaryColorDark),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    [b.broadcasterName, if (b.companyName != null) b.companyName].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.externalLink, size: 18, color: AppTheme.textSecondary),
            IconButton(
              key: Key('report-replay-${b.id}'),
              tooltip: trn('Report'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.flag, size: 18, color: AppTheme.textSecondary),
              // The same form as everywhere else; a reported replay leaves this person's list.
              onPressed: () => showReportSheet(context, target: ReportTarget.liveBroadcast, targetId: b.id, title: b.title),
            ),
          ],
        ),
      ),
    );
  }

  Widget _liveCard(LiveBroadcast b) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      onTap: () => _watch(b),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.cardDecoration,
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppTheme.brandDeep,
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.play, color: AppTheme.goldBright),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.circle, size: 6, color: Color(0xFFDC2626)),
                            SizedBox(width: 5),
                            Text('LIVE',
                                style: TextStyle(color: Color(0xFFB91C1C), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
                          ],
                        ),
                      ),
                      if (b.broadcasterRole != null) ...[
                        const SizedBox(width: 8),
                        Text(_roleLabel(b.broadcasterRole!),
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(b.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    [b.broadcasterName, if (b.companyName != null) b.companyName].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(LucideIcons.chevronRight, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  String _roleLabel(String role) {
    switch (role.toUpperCase()) {
      case 'EXHIBITOR':
        return 'Exhibitor';
      case 'ORGANIZER':
        return 'Organizer';
      default:
        return 'Visitor';
    }
  }

  Widget _emptyState({required IconData icon, required String title, required String subtitle}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: AppTheme.violet50, shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: AppTheme.primaryColorDark),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
