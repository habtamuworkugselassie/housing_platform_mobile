import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';

import '../../../core/models/reservation_model.dart';
import '../../../core/theme/theme.dart';

/// The hall's booths as tappable tiles, grouped by block, showing which are free, held or sold.
/// The rules are the website's floor plan's: only the package's booth types, at most [maxSelect]
/// booths, and together they may not be worth more than the package ([budget]).
class BoothPicker extends StatelessWidget {
  final List<Booth> booths;
  final List<String> selected;
  final int maxSelect;
  final List<String> allowedTypes;
  final double budget;

  /// Booths the sponsor's own reservation holds: pickable although the plan shows them held.
  final List<String> own;
  final ValueChanged<List<String>>? onChanged;

  /// Told why a tap changed nothing, so the form can say it.
  final ValueChanged<String>? onRefused;

  /// A visitor's read-only hall map: the same plan, but nothing is pickable and no package filters
  /// it, so every booth shows its own type and status. Matches the website's public floor plan.
  final bool readOnly;

  /// On the read-only plan, tapping a booth a confirmed exhibitor holds opens that company.
  final ValueChanged<Booth>? onReveal;

  /// The booth whose exhibitor is open, so the plan rings it.
  final String? focusedCode;

  const BoothPicker({
    super.key,
    required this.booths,
    this.selected = const [],
    this.maxSelect = 0,
    this.allowedTypes = const [],
    this.budget = 0,
    this.own = const [],
    this.onChanged,
    this.onRefused,
    this.readOnly = false,
    this.onReveal,
    this.focusedCode,
  });

  static const _held = Color(0xFFFCD34D);
  static const _sold = Color(0xFF9CA3AF);
  static const _typeColours = {
    'STANDARD': (Color(0xFFFFFFFF), Color(0xFFC4B5FD)),
    'CORNER': (Color(0xFFE0F2FE), Color(0xFF0284C7)),
    'PREMIUM': (Color(0xFFFFF7ED), Color(0xFFD97706)),
  };

  bool _isSelected(Booth b) => selected.contains(b.code);
  bool _isOwn(Booth b) => own.contains(b.code);

  /// A booth of a type the package does not carry, or dearer than the whole package. On a visitor's
  /// read-only plan there is no package, so every booth is eligible.
  bool _eligible(Booth b) => readOnly || (allowedTypes.contains(b.boothType) && !(budget > 0 && b.priceEtb > budget));

  bool _canPick(Booth b) => !readOnly && (_isSelected(b) || (_eligible(b) && (b.available || _isOwn(b))));

  void _toggle(Booth b) {
    if (readOnly) return;
    if (_isSelected(b)) return onChanged?.call(selected.where((c) => c != b.code).toList());
    if (!_eligible(b)) return onRefused?.call('${b.code} is not included in this package.');
    if (!b.available && !_isOwn(b)) return onRefused?.call('${b.code} is ${(boothStatusLabels[b.status] ?? 'taken').toLowerCase()}.');
    var next = [...selected, b.code];
    if (maxSelect > 0 && next.length > maxSelect) {
      // One-booth packages swap the pick instead of refusing it.
      if (maxSelect != 1) return onRefused?.call('This package includes $maxSelect booths. Unpick one to choose ${b.code}.');
      next = [b.code];
    }
    if (budget > 0 && boothsWorth(booths, next) > budget) {
      return onRefused?.call('${b.code} would take the booths past the package price.');
    }
    onChanged?.call(next);
  }

  static String _blockTitle(String block) => block == 'P' ? 'Along the walls' : 'Block $block';

  @override
  Widget build(BuildContext context) {
    final blocks = <String, List<Booth>>{};
    for (final b in booths) {
      blocks.putIfAbsent(b.block, () => []).add(b);
    }
    final names = blocks.keys.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final name in names) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              '${_blockTitle(name)} · ${blocks[name]!.where((b) => b.available).length} of ${blocks[name]!.length} free',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final b in blocks[name]!..sort((a, c) => a.code.compareTo(c.code))) _tile(b)],
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            if (!readOnly) _legend('Your pick', AppTheme.primaryColorDark, AppTheme.primaryColorDark),
            _legend('Held', _held, _held),
            _legend('Sold', _sold, _sold),
            if (!readOnly) _legend('Not in this package', const Color(0xFFF3F4F6), AppTheme.borderColor),
            for (final type in _typeColours.keys) _legend(_typeLabel(type), _typeColours[type]!.$1, _typeColours[type]!.$2),
          ],
        ),
      ],
    );
  }

  /// "Corner · 400,000 ETB": the type with its lowest price on the plan.
  String _typeLabel(String type) {
    final prices = booths.where((b) => b.boothType == type && b.priceEtb > 0).map((b) => b.priceEtb);
    final label = boothTypeLabels[type] ?? type;
    return prices.isEmpty ? label : '$label · ${reservationMoney(prices.reduce((a, b) => a < b ? a : b))}';
  }

  Widget _legend(String label, Color fill, Color border) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(3), border: Border.all(color: border, width: 1.5)),
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
        ],
      );

  Widget _tile(Booth b) {
    final picked = _isSelected(b);
    final (typeFill, typeBorder) = _typeColours[b.boothType] ?? _typeColours['STANDARD']!;
    final Color fill;
    var text = AppTheme.brandDeep;
    if (picked) {
      fill = AppTheme.primaryColorDark;
      text = Colors.white;
    } else if (b.status == 'SOLD') {
      fill = _sold;
      text = Colors.white;
    } else if (b.status == 'HELD' && !_isOwn(b)) {
      fill = _held;
    } else if (b.status == 'BLOCKED') {
      fill = AppTheme.borderColor;
      text = AppTheme.textMuted;
    } else if (!_eligible(b)) {
      fill = const Color(0xFFF3F4F6);
      text = AppTheme.textMuted;
    } else {
      fill = typeFill;
    }
    final canReveal = readOnly && b.exhibitorName != null && onReveal != null;
    final focused = focusedCode != null && focusedCode == b.code;
    final state = picked
        ? 'picked'
        : (b.exhibitorName ?? (_isOwn(b) ? 'yours' : (boothStatusLabels[b.status] ?? b.status).toLowerCase()));
    return Semantics(
      button: !readOnly || canReveal,
      selected: picked,
      enabled: readOnly ? canReveal : _canPick(b),
      label: '${b.code}, ${boothTypeLabels[b.boothType] ?? b.boothType}, $state',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('booth-${b.code}'),
        onTap: readOnly ? (canReveal ? () => onReveal!(b) : null) : () => _toggle(b),
        child: Container(
          width: 54,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: focused
                  ? AppTheme.primaryColorDark
                  : (picked ? AppTheme.brandPanel : (_eligible(b) || !b.available ? typeBorder : AppTheme.borderColor)),
              width: focused ? 3 : (picked || b.boothType != 'STANDARD' ? 2 : 1),
            ),
          ),
          child: Text(b.code, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: text)),
        ),
      ),
    );
  }
}
