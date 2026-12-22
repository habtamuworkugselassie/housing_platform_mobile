import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../network/api_exceptions.dart';
import '../services/report_service.dart';
import '../theme/theme.dart';
import 'action_buttons.dart';

/// Opens "Report" as a bottom sheet: a reason, optional details, and a confirmation. Returns true
/// when a report was sent. No account is needed.
Future<bool> showReportSheet(
  BuildContext context, {
  required ReportTarget target,
  required String targetId,
  required String title,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: (_) => ReportForm(target: target, targetId: targetId, title: title),
  );
  return sent == true;
}

/// The flag button for a page's top bar.
class ReportAction extends StatelessWidget {
  final ReportTarget target;
  final String targetId;
  final String title;
  final Color? color;
  const ReportAction({super.key, required this.target, required this.targetId, required this.title, this.color});

  @override
  Widget build(BuildContext context) => IconButton(
        key: const Key('report-action'),
        tooltip: trn('Report'),
        icon: Icon(LucideIcons.flag, size: 20, color: color),
        onPressed: () => showReportSheet(context, target: target, targetId: targetId, title: title),
      );
}

class ReportForm extends ConsumerStatefulWidget {
  final ReportTarget target;
  final String targetId;
  final String title;
  const ReportForm({super.key, required this.target, required this.targetId, required this.title});

  @override
  ConsumerState<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<ReportForm> {
  final _details = TextEditingController();
  String? _reason;
  bool _attempted = false;
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _attempted = true;
      _error = null;
    });
    final reason = _reason;
    if (reason == null) return;
    // "Something else" with nothing written leaves the admin with a name and no fault.
    if (reason == 'OTHER' && _details.text.trim().isEmpty) {
      setState(() => _error = 'Write what is wrong, so our team knows what to look at.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(reportServiceProvider).send(
            target: widget.target,
            targetId: widget.targetId,
            title: widget.title,
            reason: reason,
            details: _details.text,
          );
      // Out of this person's sight at once; an administrator decides for everyone else.
      ref.read(hiddenContentProvider.notifier).hide(widget.target, widget.targetId);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            e is ApiException && e.message.isNotEmpty ? e.message : 'Could not send your report. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + inset),
        child: _sent ? _sentView(context) : _formView(context),
      ),
    );
  }

  Widget _sentView(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          const Icon(LucideIcons.circleCheck, color: AppTheme.success, size: 48),
          const SizedBox(height: 12),
          const Text('Report sent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 6),
          const Text(
            'Thank you. Our team reviews every report within 24 hours and removes what breaks the rules.',
            key: Key('report-sent'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 16),
          PrimaryAction(label: 'Done', onPressed: () => Navigator.pop(context, true)),
        ],
      );

  Widget _formView(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Report', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          Text(widget.title,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 12),
          const Text('What is wrong with it?', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
          const SizedBox(height: 4),
          for (final entry in reportReasons.entries)
            InkWell(
              key: Key('report-reason-${entry.key}'),
              borderRadius: BorderRadius.circular(12),
              onTap: _busy ? null : () => setState(() => _reason = entry.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Icon(
                    _reason == entry.key ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    size: 22,
                    color: _reason == entry.key ? AppTheme.primaryColor : AppTheme.textMuted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(entry.value, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15))),
                ]),
              ),
            ),
          if (_attempted && _reason == null)
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('Choose a reason.', key: Key('report-reason-error'), style: TextStyle(color: AppTheme.error, fontSize: 13)),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('report-details'),
            controller: _details,
            maxLines: 3,
            maxLength: 2000,
            decoration: InputDecoration(
              labelText: _reason == 'OTHER' ? trn('What is wrong?') : trn('Details (optional)'),
              alignLabelWithHint: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(_error!, key: const Key('report-error'), style: const TextStyle(color: AppTheme.error, fontSize: 13)),
          ],
          const SizedBox(height: 12),
          PrimaryAction(key: const Key('report-send'), label: 'Send report', icon: LucideIcons.flag, loading: _busy, onPressed: _send),
        ],
      );
}
