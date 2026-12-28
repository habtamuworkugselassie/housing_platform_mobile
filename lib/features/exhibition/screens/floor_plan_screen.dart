import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/i18n/text.dart';
import '../../../core/models/reservation_model.dart';
import '../../../core/providers/reservation_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../marketplace/screens/organization_detail_screen.dart';
import '../widgets/hall_map.dart';

/// The Expo hall's floor plan for a visitor: the booths, their blocks and the fixtures, read-only
/// (nothing is pickable here). Mirrors the website's public floor plan. A booth a confirmed
/// exhibitor holds carries the company's name, so the plan can be searched and the company opened.
class FloorPlanScreen extends ConsumerStatefulWidget {
  const FloorPlanScreen({super.key});

  @override
  ConsumerState<FloorPlanScreen> createState() => _FloorPlanScreenState();
}

class _FloorPlanScreenState extends ConsumerState<FloorPlanScreen> {
  BoothMapData? _data;
  bool _loading = false;
  bool _failed = false;
  String _query = '';
  String? _focusedCode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final data = await ref.read(reservationServiceProvider).boothMap();
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Booth> get _booths => _data?.booths ?? const [];
  bool get _hasExhibitors => _booths.any((b) => b.exhibitorName != null);

  /// One row per company (a company can hold several booths), for the "who is here" list.
  List<_Exhibitor> get _exhibitors {
    final by = <String, _Exhibitor>{};
    for (final b in _booths) {
      final name = b.exhibitorName;
      if (name == null) continue;
      final key = b.exhibitorSlug ?? name;
      by.putIfAbsent(key, () => _Exhibitor(name, b.exhibitorId, b.exhibitorLogoUrl, [])).codes.add(b.code);
    }
    final out = by.values.toList();
    for (final e in out) {
      e.codes.sort();
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  Booth? get _focused {
    if (_focusedCode == null) return null;
    for (final b in _booths) {
      if (b.code == _focusedCode && b.exhibitorName != null) return b;
    }
    return null;
  }

  void _onSearch(String q) {
    final needle = q.trim().toLowerCase();
    String? first;
    if (needle.isNotEmpty) {
      for (final b in _booths) {
        if ((b.exhibitorName ?? '').toLowerCase().contains(needle)) {
          first = b.code;
          break;
        }
      }
    }
    setState(() {
      _query = q;
      _focusedCode = first;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: const Text('Floor plan')),
      body: _loading && data == null
          ? const Center(child: CircularProgressIndicator())
          : _failed && data == null
              ? LoadErrorView(message: 'Could not load the floor plan.', onRetry: _load)
              : data == null
                  ? const SizedBox.shrink()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                            '${data.availableCount} / ${data.totalCount} ${tr('booths free')}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text('Addis Convention Center', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                          const SizedBox(height: 12),
                          if (_hasExhibitors) ...[
                            TextField(
                              onChanged: _onSearch,
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(LucideIcons.search, size: 18),
                                hintText: tr('Search exhibitors by name'),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(999)),
                              ),
                            ),
                            if (_focused != null) ...[
                              const SizedBox(height: 10),
                              _ExhibitorCard(booth: _focused!, onClose: () => setState(() => _focusedCode = null)),
                            ] else if (_query.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                tr('No exhibitor by that name on the plan.'),
                                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                              ),
                            ],
                            const SizedBox(height: 12),
                          ],
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              height: 360,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFAF9FD),
                                border: Border.all(color: Colors.grey.shade200),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: HallMap(
                                booths: data.booths,
                                focusedCode: _focusedCode,
                                onReveal: (b) => setState(() => _focusedCode = b.code),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              tr('Pinch to zoom, drag to move'),
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                            ),
                          ),
                          if (_hasExhibitors) ...[
                            const SizedBox(height: 16),
                            Text(
                              '${tr('Exhibitors')} (${_exhibitors.length})',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.grey.shade500),
                            ),
                            const SizedBox(height: 6),
                            ..._exhibitors.map(
                              (e) => _ExhibitorRow(
                                exhibitor: e,
                                active: _focusedCode != null && e.codes.contains(_focusedCode),
                                onTap: () => setState(() => _focusedCode = e.codes.first),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
    );
  }
}

/// The opened company: its logo, name, booth and a link to its public page.
class _ExhibitorCard extends StatelessWidget {
  final Booth booth;
  final VoidCallback onClose;
  const _ExhibitorCard({required this.booth, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.violet50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CompanyLogo(name: booth.exhibitorName ?? '', logoUrl: booth.exhibitorLogoUrl, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tr('Exhibiting here')} · ${booth.code}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark),
                ),
                Text(booth.exhibitorName ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                if (booth.exhibitorId != null)
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => OrganizationDetailScreen(organizationId: booth.exhibitorId!)),
                    ),
                    child: Text('${tr('View company page')} →', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.x, size: 18),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// One company in the "who is here" list.
class _Exhibitor {
  final String name;
  final String? id;
  final String? logoUrl;
  final List<String> codes;
  _Exhibitor(this.name, this.id, this.logoUrl, this.codes);
}

/// A row in the exhibitor list: tapping it brings the company's booth into view.
class _ExhibitorRow extends StatelessWidget {
  final _Exhibitor exhibitor;
  final bool active;
  final VoidCallback onTap;
  const _ExhibitorRow({required this.exhibitor, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: active ? AppTheme.violet50 : AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: active ? AppTheme.primaryColor : AppTheme.borderColor, width: active ? 1.4 : 1),
            ),
            child: Row(
              children: [
                CompanyLogo(name: exhibitor.name, logoUrl: exhibitor.logoUrl, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(exhibitor.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final code in exhibitor.codes)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.violet100,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(code, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(LucideIcons.mapPin, size: 16, color: active ? AppTheme.primaryColor : AppTheme.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
