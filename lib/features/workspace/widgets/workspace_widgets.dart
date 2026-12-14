import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/network/api_exceptions.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../orders/widgets/order_widgets.dart';

/// The server's message when it gave one, otherwise [fallback].
String failureText(Object error, String fallback) => error is ApiException && error.message.isNotEmpty ? error.message : fallback;

/// The card every workspace list row and panel sits on.
BoxDecoration workspaceCard({bool highlighted = false}) => BoxDecoration(
      color: AppTheme.surfaceColor,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      border: Border.all(color: highlighted ? AppTheme.primaryColor : AppTheme.borderColor, width: highlighted ? 1.5 : 1),
    );

/// A number with what it counts, e.g. "3 / Quote requests / Waiting for your quote". Tapping it
/// opens what it counts, or (on a list) filters by it.
class KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;
  final String? sub;
  final bool warn;
  final bool selected;
  final VoidCallback? onTap;
  const KpiTile({super.key, required this.label, required this.value, this.icon, this.sub, this.warn = false, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? AppTheme.primaryColor : AppTheme.borderColor, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                if (icon != null) ...[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(color: AppTheme.violet50, borderRadius: BorderRadius.circular(10)),
                    child: Icon(icon, size: 16, color: AppTheme.primaryColorDark),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.primaryColorDark)),
                ),
              ]),
              const SizedBox(height: 4),
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: warn ? FontWeight.w700 : FontWeight.w400,
                        color: warn ? AppTheme.goldText : AppTheme.textMuted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tiles two to a row.
class TileGrid extends StatelessWidget {
  final List<Widget> children;
  const TileGrid({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A listing's status in the colours the website uses.
class ListingStatusChip extends StatelessWidget {
  final String status;
  const ListingStatusChip(this.status, {super.key});

  static String label(String status) => const {
        'DRAFT': 'Draft',
        'PENDING_REVIEW': 'In review',
        'PUBLISHED': 'Published',
        'PAUSED': 'Paused',
        'ARCHIVED': 'Archived',
      }[status] ??
      status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'PUBLISHED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'PENDING_REVIEW' => (const Color(0xFFFEF3C7), AppTheme.goldText),
      'ARCHIVED' => (const Color(0xFFFEF2F2), AppTheme.error),
      _ => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
    };
    return TagChip(label(status), background: bg, foreground: fg);
  }
}

/// A green line confirming what just happened.
class InlineNotice extends StatelessWidget {
  final String message;
  const InlineNotice(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(12)),
        child: Text(message, style: const TextStyle(color: Color(0xFF065F46), fontSize: 13, fontWeight: FontWeight.w600)),
      );
}

/// Asks for the note or reason that goes with an action, in a sheet, and runs the action from
/// there. A failure is shown inside the sheet and what was typed stays; on success the sheet
/// closes and returns what the action returned.
///
/// With no [fieldLabel] the sheet only explains and confirms.
Future<T?> showActionSheet<T>(
  BuildContext context, {
  required String title,
  String? help,
  String? fieldLabel,
  bool fieldRequired = false,
  required String submitLabel,
  bool danger = false,
  required Future<T> Function(String text) submit,
  String fallbackError = 'Could not do this. Please try again.',
  Key? key,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: (_) => _ActionSheet<T>(
      key: key,
      title: title,
      help: help,
      fieldLabel: fieldLabel,
      fieldRequired: fieldRequired,
      submitLabel: submitLabel,
      danger: danger,
      submit: submit,
      fallbackError: fallbackError,
    ),
  );
}

class _ActionSheet<T> extends StatefulWidget {
  final String title;
  final String? help;
  final String? fieldLabel;
  final bool fieldRequired;
  final String submitLabel;
  final bool danger;
  final Future<T> Function(String text) submit;
  final String fallbackError;
  const _ActionSheet({
    super.key,
    required this.title,
    this.help,
    this.fieldLabel,
    required this.fieldRequired,
    required this.submitLabel,
    required this.danger,
    required this.submit,
    required this.fallbackError,
  });

  @override
  State<_ActionSheet<T>> createState() => _ActionSheetState<T>();
}

class _ActionSheetState<T> extends State<_ActionSheet<T>> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _fieldError;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (widget.fieldLabel != null && widget.fieldRequired && _text.text.trim().isEmpty) {
      setState(() => _fieldError = 'Please fill this in.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fieldError = null;
    });
    try {
      final result = await widget.submit(_text.text.trim());
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, widget.fallbackError));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            if (widget.help != null) ...[
              const SizedBox(height: 6),
              Text(widget.help!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.35)),
            ],
            if (widget.fieldLabel != null) ...[
              const SizedBox(height: 14),
              TextField(
                key: const Key('action-sheet-text'),
                controller: _text,
                minLines: 2,
                maxLines: 5,
                maxLength: 2000,
                enabled: !_busy,
                decoration: orderField(widget.fieldRequired ? '${widget.fieldLabel} *' : widget.fieldLabel!, error: _fieldError),
              ),
            ],
            if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
            const SizedBox(height: 14),
            widget.danger
                ? SecondaryAction(
                    key: const Key('action-sheet-submit'),
                    label: _busy ? 'Please wait…' : widget.submitLabel,
                    danger: true,
                    onPressed: _busy ? null : _go,
                  )
                : PrimaryAction(
                    key: const Key('action-sheet-submit'),
                    label: widget.submitLabel,
                    loading: _busy,
                    onPressed: _go,
                  ),
          ],
        ),
      ),
    );
  }
}

/// The yyyy-mm-dd the server's dates use.
String isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "14 Dec 2026".
String shortDay(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// A number typed by a person: "1,200.5" and "1200.5" are both 1200.5; empty is null.
double? parseAmount(String text) {
  final t = text.replaceAll(',', '').trim();
  return t.isEmpty ? null : double.tryParse(t);
}

int? parseWhole(String text) {
  final t = text.trim();
  return t.isEmpty ? null : int.tryParse(t);
}

/// An icon row in "Needs your attention".
class AttentionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool warn;
  final VoidCallback? onTap;
  const AttentionRow({super.key, required this.icon, required this.label, this.warn = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Icon(icon, size: 20, color: warn ? AppTheme.gold : AppTheme.primaryColor),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary))),
          if (onTap != null) const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
        ]),
      ),
    );
  }
}
