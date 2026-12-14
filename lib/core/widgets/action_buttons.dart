import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';

import '../theme/theme.dart';

/// The app's two action buttons, so every page's actions look the same.
///
/// [PrimaryAction] is the one thing the page asks for: gold, as the hero's call to action.
/// [SecondaryAction] is the alternative beside or under it: white with a violet outline.

class PrimaryAction extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  const PrimaryAction({super.key, required this.label, this.icon, required this.onPressed, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: enabled ? const LinearGradient(colors: [AppTheme.goldLight, AppTheme.goldBright, AppTheme.gold]) : null,
          color: enabled ? null : const Color(0xFFE5E7EB),
          boxShadow: enabled
              ? [BoxShadow(color: AppTheme.gold.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            child: Center(
              child: loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.brandDeep))
                  : _content(enabled ? AppTheme.brandDeep : AppTheme.textMuted),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Color color) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 8)],
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color, letterSpacing: -0.1)),
            ),
          ],
        ),
      );
}

class SecondaryAction extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Red, for an action that undoes something (cancel an order).
  final bool danger;
  const SecondaryAction({super.key, required this.label, this.icon, required this.onPressed, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = !enabled ? AppTheme.textMuted : (danger ? AppTheme.error : AppTheme.primaryColorDark);
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: Material(
        color: danger ? const Color(0xFFFEF2F2) : AppTheme.violet50,
        shape: StadiumBorder(side: BorderSide(color: danger ? const Color(0xFFFECACA) : AppTheme.violet100, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 18, color: color), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color, letterSpacing: -0.1)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bar at the bottom of a page that holds its actions, side by side.
class BottomActionBar extends StatelessWidget {
  final List<Widget> children;
  const BottomActionBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 20, offset: const Offset(0, -6))],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: child),
            ],
          ],
        ),
      ),
    );
  }
}

/// One choice among a few, as a card: icon, title, a line of explanation, and a tick when chosen.
class ChoiceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const ChoiceCard({super.key, required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.violet50 : AppTheme.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? AppTheme.primaryColor : AppTheme.borderColor, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: selected ? AppTheme.primaryColor : AppTheme.violet50, shape: BoxShape.circle),
                  child: Icon(icon, size: 18, color: selected ? Colors.white : AppTheme.primaryColorDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.3)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selected ? AppTheme.primaryColor : AppTheme.textMuted, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
