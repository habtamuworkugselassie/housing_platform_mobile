import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../network/media_helper.dart';
import '../theme/theme.dart';
import 'sized_image.dart';

/// The pieces every browse screen shares: search field, filter chips, and the loading,
/// empty and failed states.

class BrowseSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  const BrowseSearchField({super.key, required this.controller, required this.hint, this.onSubmitted, this.onChanged});

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: c, width: w));
    return TextField(
      controller: controller,
      onSubmitted: onSubmitted,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: trn(hint),
        filled: true,
        fillColor: AppTheme.surfaceColor,
        prefixIcon: const Icon(LucideIcons.search, color: AppTheme.textSecondary, size: 20),
        border: border(AppTheme.borderColor),
        enabledBorder: border(AppTheme.borderColor),
        focusedBorder: border(AppTheme.primaryColor, 2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    );
  }
}

/// A horizontal row of single-choice pills, controlled by the parent. The selected pill is
/// scrolled into view, so a choice near the edge is never left half hidden.
class PillChoices<T> extends StatefulWidget {
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;
  const PillChoices({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  State<PillChoices<T>> createState() => _PillChoicesState<T>();
}

class _PillChoicesState<T> extends State<PillChoices<T>> {
  final _selectedKey = GlobalKey();

  @override
  void didUpdateWidget(PillChoices<T> old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _selectedKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(ctx, alignment: 0.5, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        child: Row(
          children: [
            for (final (i, value) in widget.values.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              _pill(value),
            ],
          ],
        ),
      ),
    );
  }

  Widget _pill(T value) {
    final active = value == widget.selected;
    return Semantics(
      key: active ? _selectedKey : null,
      button: true,
      selected: active,
      child: GestureDetector(
        onTap: () => widget.onSelected(value),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? AppTheme.primaryColor : AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? AppTheme.primaryColor : AppTheme.borderColor),
          ),
          child: Text(
            widget.label(value),
            style: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? Colors.white : AppTheme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class LoadErrorView extends StatelessWidget {
  final String? message;
  final VoidCallback onRetry;
  const LoadErrorView({super.key, this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.circleAlert, size: 44, color: AppTheme.error),
            const SizedBox(height: 14),
            Text(
              message == null || message!.isEmpty ? 'Could not load this. Check your connection and try again.' : message!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextButton.icon(onPressed: onRetry, icon: const Icon(LucideIcons.refreshCw, size: 18), label: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final IconData icon;
  final String message;
  const EmptyView({super.key, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppTheme.textMuted),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// A company logo, or its initial on a violet tile when there is none.
class CompanyLogo extends StatelessWidget {
  final String name;
  final String? logoUrl;
  final double size;
  const CompanyLogo({super.key, required this.name, this.logoUrl, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final url = mediaUrl(logoUrl);
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(size * 0.22)),
      child: Text(
        name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?',
        style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
      ),
    );
    if (url == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Container(
        color: Colors.white,
        child: netImage(url, width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => placeholder),
      ),
    );
  }
}

/// A small rounded label, e.g. "Product", "Open", "Sample".
class TagChip extends StatelessWidget {
  final String text;
  final Color background;
  final Color foreground;
  const TagChip(this.text, {super.key, this.background = AppTheme.violet50, this.foreground = AppTheme.primaryColorDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: foreground)),
    );
  }
}
