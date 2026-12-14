import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/compare_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/providers/compare_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../screens/compare_screen.dart';

/// The bar that appears once a listing is picked for comparison: how many are picked, Clear and
/// Compare. A pick that was refused (a fifth one, or another category) is explained here.
class CompareTray extends ConsumerWidget {
  const CompareTray({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tray = ref.watch(compareTrayProvider);
    if (tray.items.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const Key('compare-tray'),
      decoration: const BoxDecoration(
        color: AppTheme.violet50,
        border: Border(top: BorderSide(color: AppTheme.violet100, width: 1.5)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tray.notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(tray.notice!, key: const Key('compare-notice'), style: const TextStyle(fontSize: 12, color: AppTheme.goldText, fontWeight: FontWeight.w600)),
            ),
          Row(
            children: [
              const Icon(LucideIcons.gitCompare, size: 18, color: AppTheme.primaryColorDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tray.canCompare ? '${tray.items.length} of $compareLimit selected' : '${tray.items.length} of $compareLimit selected. Pick one more.',
                  key: const Key('compare-count'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                ),
              ),
              TextButton(key: const Key('compare-clear'), onPressed: ref.read(compareTrayProvider.notifier).clear, child: const Text('Clear')),
              const SizedBox(width: 4),
              SizedBox(
                width: 120,
                child: PrimaryAction(
                  key: const Key('compare-go'),
                  label: 'Compare',
                  onPressed: tray.canCompare
                      ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => CompareScreen(ids: tray.ids)))
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The "Compare" tick on a product or service card.
class CompareToggle extends ConsumerWidget {
  final MarketListing listing;
  const CompareToggle({super.key, required this.listing});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picked = ref.watch(compareTrayProvider.select((t) => t.has(listing.id)));
    final color = picked ? AppTheme.primaryColorDark : AppTheme.textSecondary;
    return Semantics(
      button: true,
      checked: picked,
      label: picked ? 'Remove from compare' : 'Add to compare',
      excludeSemantics: true,
      child: InkWell(
        key: Key('compare-${listing.id}'),
        borderRadius: BorderRadius.circular(999),
        onTap: () => ref.read(compareTrayProvider.notifier).toggle(listing),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(picked ? LucideIcons.squareCheck : LucideIcons.square, size: 16, color: color),
              const SizedBox(width: 6),
              Text('Compare', style: TextStyle(fontSize: 12, fontWeight: picked ? FontWeight.w700 : FontWeight.w600, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
