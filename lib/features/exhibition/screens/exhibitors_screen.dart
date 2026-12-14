import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/expo_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../marketplace/screens/organization_detail_screen.dart';

/// Confirmed exhibitors and sponsors with their booths: search by name or city, filter by sector.
class ExhibitorsScreen extends ConsumerStatefulWidget {
  const ExhibitorsScreen({super.key});

  @override
  ConsumerState<ExhibitorsScreen> createState() => _ExhibitorsScreenState();
}

class _ExhibitorsScreenState extends ConsumerState<ExhibitorsScreen> {
  final _search = TextEditingController();
  List<ExhibitorCard>? _all;
  String? _error;
  String? _sector; // organization type; null = all
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await ref.read(exhibitionServiceProvider).getExhibitors();
      if (mounted) setState(() => _all = list);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load the exhibitors.');
    }
  }

  List<ExhibitorCard> get _visible {
    final q = _query.trim().toLowerCase();
    return (_all ?? const <ExhibitorCard>[]).where((e) {
      if (_sector != null && e.organizationType != _sector) return false;
      return q.isEmpty || '${e.name} ${e.city ?? ''}'.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final sectors = <String>{for (final e in all ?? const <ExhibitorCard>[]) if (e.organizationType != null) e.organizationType!}.toList();
    final visible = _visible;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _error != null
          ? LoadErrorView(message: _error, onRetry: _load)
          : all == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: SectionHeader(
                          eyebrow: 'Expo 2027',
                          title: 'Exhibitors',
                          subtitle: 'Confirmed companies and where to find them on the floor.',
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: BrowseSearchField(
                          controller: _search,
                          hint: 'Search by name or city...',
                          onChanged: (q) => setState(() => _query = q),
                        ),
                      ),
                      if (sectors.length > 1)
                        PillChoices<String?>(
                          values: [null, ...sectors],
                          selected: _sector,
                          label: (t) => t == null ? 'All' : organizationTypeLabel(t),
                          onSelected: (t) => setState(() => _sector = t),
                        ),
                      const SizedBox(height: 12),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 60),
                          child: EmptyView(
                            icon: LucideIcons.store,
                            message: all.isEmpty ? 'Exhibitors will be listed here as they confirm.' : 'No exhibitor matches your search.',
                          ),
                        )
                      else
                        for (final e in visible)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: Material(
                              color: AppTheme.surfaceColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                                side: const BorderSide(color: AppTheme.borderColor),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                onTap: () => Navigator.push(context,
                                    MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: e.organizationId))),
                                leading: CompanyLogo(name: e.name, logoUrl: e.logoUrl, size: 48),
                                title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text([organizationTypeLabel(e.organizationType), if (e.city != null) e.city!]
                                        .where((x) => x.isNotEmpty)
                                        .join(' · ')),
                                    const SizedBox(height: 4),
                                    Wrap(spacing: 6, runSpacing: 4, children: [
                                      if (e.tierLabel != null)
                                        TagChip(e.tierLabel!, background: AppTheme.goldLight, foreground: AppTheme.goldText),
                                      if (e.boothLabel != null) TagChip(e.boothLabel!),
                                      if (e.sample)
                                        const TagChip('Sample', background: Color(0xFFF3F4F6), foreground: AppTheme.textSecondary),
                                    ]),
                                  ],
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
    );
  }
}
