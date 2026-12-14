import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/bid_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/bid_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../orders/widgets/order_widgets.dart';

/// What the server said, or [fallback] when it said nothing a person can read.
String bidFailure(Object e, String fallback) {
  if (e is! ApiException || e.message.isEmpty) return fallback;
  // The API client prefixes a refusal (403) with this.
  const denied = 'Access denied: ';
  return e.message.startsWith(denied) ? e.message.substring(denied.length) : e.message;
}

String bidDay(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Colours of a bid status.
class BidStatusChip extends StatelessWidget {
  final String status;
  const BidStatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'SUBMITTED' || 'AWARDED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'SHORTLISTED' => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      'REJECTED' || 'WITHDRAWN' => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
      _ => (AppTheme.violet100, AppTheme.primaryColorDark),
    };
    return TagChip(bidStatusLabel(status), background: bg, foreground: fg);
  }
}

/// "Can you bid?": what the tender asks of a bidder, ticked where the reader meets it, and the
/// server's reason when they may not bid.
class EligibilityChecklist extends StatelessWidget {
  final Tender tender;
  final BidEligibility eligibility;
  const EligibilityChecklist({super.key, required this.tender, required this.eligibility});

  @override
  Widget build(BuildContext context) {
    final reason = eligibility.canBid ? null : eligibility.reason;
    return Container(
      key: const Key('bid-eligibility'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, ok) in bidChecklist(tender, eligibility))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Semantics(
                label: '$label: ${ok ? 'yes' : 'no'}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked,
                        key: Key('check-$label-${ok ? 'yes' : 'no'}'), size: 18, color: ok ? AppTheme.success : AppTheme.textMuted),
                    const SizedBox(width: 8),
                    Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary))),
                  ],
                ),
              ),
            ),
          if (reason != null) ...[
            const SizedBox(height: 4),
            Text(reason, key: const Key('bid-reason'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary)),
          ],
        ],
      ),
    );
  }
}

/// A bidder's question to the developer of an open tender. A failure is shown here and what was
/// typed is kept; on success [onAsked] gets the tender with the question in it.
class AskQuestionForm extends ConsumerStatefulWidget {
  final String tenderId;
  final ValueChanged<Tender> onAsked;
  const AskQuestionForm({super.key, required this.tenderId, required this.onAsked});

  @override
  ConsumerState<AskQuestionForm> createState() => _AskQuestionFormState();
}

class _AskQuestionFormState extends ConsumerState<AskQuestionForm> {
  final _question = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _sent = false;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_question.text.trim().isEmpty) {
      setState(() => _error = 'Write your question.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _sent = false;
    });
    try {
      final tender = await ref.read(bidServiceProvider).ask(widget.tenderId, _question.text);
      if (!mounted) return;
      _question.clear();
      setState(() {
        _busy = false;
        _sent = true;
      });
      widget.onAsked(tender);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = bidFailure(e, 'Could not send your question. Please try again.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('question-input'),
          controller: _question,
          minLines: 2,
          maxLines: 4,
          decoration: orderField('Ask the developer a question about this tender'),
        ),
        if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
        if (_sent) ...[
          const SizedBox(height: 10),
          const Text('Question sent.', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
        ],
        const SizedBox(height: 10),
        SecondaryAction(key: const Key('question-send'), label: _busy ? 'Sending' : 'Ask', onPressed: _busy ? null : _ask),
      ],
    );
  }
}
