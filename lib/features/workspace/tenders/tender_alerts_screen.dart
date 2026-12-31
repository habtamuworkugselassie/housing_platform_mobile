import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/developer_tender_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/providers/developer_tender_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';

/// A bidder's automatic invitations, as on the website's bid console: whether the company is
/// invited to matching tenders, and the further categories it wants to hear about.
class TenderAlertsScreen extends ConsumerStatefulWidget {
  const TenderAlertsScreen({super.key});

  @override
  ConsumerState<TenderAlertsScreen> createState() => _TenderAlertsScreenState();
}

class _TenderAlertsScreenState extends ConsumerState<TenderAlertsScreen> {
  List<MarketCategory>? _categories;
  bool _autoInvite = true;
  Set<String> _chosen = {};
  String? _loadError;
  bool _saving = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final service = ref.read(bidSettingsServiceProvider);
    try {
      final prefsCall = service.load(), categoriesCall = service.tenderableCategories();
      await Future.wait([prefsCall, categoriesCall]);
      final prefs = await prefsCall, categories = await categoriesCall;
      if (mounted) {
        setState(() {
          _categories = categories;
          _autoInvite = prefs.autoInvite;
          _chosen = prefs.categoryIds.toSet();
        });
      }
    } catch (e) {
      // An account with no company is refused here; the server's sentence says so.
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your tender alerts.'));
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      final saved = await ref.read(bidSettingsServiceProvider).save(BidPrefs(autoInvite: _autoInvite, categoryIds: _chosen.toList()));
      if (mounted) {
        setState(() {
          _autoInvite = saved.autoInvite;
          _chosen = saved.categoryIds.toSet();
          _notice = 'Preferences saved.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save your preferences.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Tender alerts'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null && categories == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : categories == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    const Text(
                      'You are invited automatically to tenders in the categories you list in. Add more categories or switch invitations off.',
                      style: TextStyle(color: AppTheme.textSecondary, height: 1.35),
                    ),
                    SwitchListTile(
                      key: const Key('alerts-auto-invite'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Invite me automatically to matching tenders'),
                      value: _autoInvite,
                      onChanged: (v) => setState(() => _autoInvite = v),
                    ),
                    const SectionTitle('Also invite me for'),
                    if (categories.isEmpty)
                      const Text('No tender categories yet.', style: TextStyle(color: AppTheme.textSecondary))
                    else
                      Wrap(spacing: 8, runSpacing: 4, children: [
                        for (final c in categories)
                          FilterChip(
                            key: Key('alerts-category-${c.id}'),
                            label: Text(c.name),
                            selected: _chosen.contains(c.id),
                            onSelected: (on) => setState(() => on ? _chosen.add(c.id) : _chosen.remove(c.id)),
                          ),
                      ]),
                  ],
                ),
      bottomNavigationBar: categories == null
          ? null
          : Column(mainAxisSize: MainAxisSize.min, children: [
              if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
              if (_notice != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineNotice(_notice!)),
              BottomActionBar(children: [PrimaryAction(key: const Key('alerts-save'), label: 'Save', loading: _saving, onPressed: readOnly ? null : _save)]),
            ]),
    );
  }
}
