import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';

import '../../../core/models/live_broadcast_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';

/// The reasons a viewer can give, with the value the server expects.
const reportReasons = <String, String>{
  'INAPPROPRIATE': 'Offensive or sexual content',
  'HARASSMENT': 'Harassment or hate',
  'SCAM_OR_FRAUD': 'A scam or misleading offer',
  'ILLEGAL': 'Something illegal or dangerous',
  'OTHER': 'Something else',
};

/// Opens the form for reporting a broadcast or a replay to Ethio Build Connect.
Future<void> showReportBroadcastSheet(BuildContext context, LiveBroadcast broadcast) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => ReportBroadcastSheet(broadcast: broadcast),
  );
}

class ReportBroadcastSheet extends ConsumerStatefulWidget {
  final LiveBroadcast broadcast;

  const ReportBroadcastSheet({Key? key, required this.broadcast}) : super(key: key);

  @override
  ConsumerState<ReportBroadcastSheet> createState() => _ReportBroadcastSheetState();
}

class _ReportBroadcastSheetState extends ConsumerState<ReportBroadcastSheet> {
  final _details = TextEditingController();
  String? _reason;
  String? _error;
  bool _sending = false;
  bool _sent = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final details = _details.text.trim();
    if (_reason == null) {
      setState(() => _error = 'Choose a reason.');
      return;
    }
    if (_reason == 'OTHER' && details.isEmpty) {
      setState(() => _error = 'Tell us what is wrong with this broadcast.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(liveServiceProvider).reportBroadcast(widget.broadcast.id, reason: _reason!, details: details);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: _sent ? _thanks(context) : _form(context),
        ),
      ),
    );
  }

  Widget _thanks(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Thank you. Your report was sent.',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
        const SizedBox(height: 8),
        const Text('Our team reviews every report and removes broadcasts that break the rules.',
            style: TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 20),
        ElevatedButton(
          key: const Key('report-done'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _form(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Report this broadcast',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
        const SizedBox(height: 4),
        Text(widget.broadcast.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 8),
        for (final entry in reportReasons.entries)
          RadioListTile<String>(
            key: Key('report-reason-${entry.key}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: entry.key,
            groupValue: _reason,
            onChanged: _sending ? null : (v) => setState(() => _reason = v),
            title: Text(entry.value, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15)),
          ),
        const SizedBox(height: 4),
        TextField(
          key: const Key('report-details'),
          controller: _details,
          maxLines: 3,
          maxLength: 1000,
          enabled: !_sending,
          decoration: InputDecoration(hintText: trn('What did you see? (optional)')),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(_error!, key: const Key('report-error'), style: const TextStyle(color: AppTheme.error)),
        ],
        const SizedBox(height: 12),
        ElevatedButton(
          key: const Key('report-send'),
          onPressed: _sending ? null : _send,
          child: Text(_sending ? 'Sending…' : 'Send report'),
        ),
      ],
    );
  }
}
