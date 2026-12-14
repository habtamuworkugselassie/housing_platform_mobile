import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../network/api_exceptions.dart';
import '../providers/auth_provider.dart';
import '../providers/market_provider.dart';
import '../theme/theme.dart';
import '../utils/phone_number.dart';

/// Opens the visitor enquiry form as a bottom sheet. Exactly one of the three ids says what the
/// question is about. No account is needed; a signed-in visitor's details are filled in.
Future<void> showEnquirySheet(
  BuildContext context, {
  required String subject,
  String? listingId,
  String? propertyId,
  String? organizationId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.surfaceColor,
    builder: (_) => EnquiryForm(subject: subject, listingId: listingId, propertyId: propertyId, organizationId: organizationId),
  );
}

class EnquiryForm extends ConsumerStatefulWidget {
  final String subject;
  final String? listingId;
  final String? propertyId;
  final String? organizationId;
  const EnquiryForm({super.key, required this.subject, this.listingId, this.propertyId, this.organizationId});

  @override
  ConsumerState<EnquiryForm> createState() => _EnquiryFormState();
}

class _EnquiryFormState extends ConsumerState<EnquiryForm> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();
  bool _attempted = false;
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) {
      _name.text = user.fullName;
      _email.text = user.email;
      _phone.text = user.phoneNumber ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _nameError => _name.text.trim().length < 2 ? 'Enter your name.' : null;
  String? get _emailError =>
      _email.text.trim().isNotEmpty && PhoneNumber.isValidEmail(_email.text) ? null : 'Enter a valid email.';
  String? get _messageError => _message.text.trim().length < 5 ? 'Write your question.' : null;

  Future<void> _send() async {
    setState(() {
      _attempted = true;
      _error = null;
    });
    if (_nameError != null || _emailError != null || _messageError != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(marketServiceProvider).sendEnquiry(
            listingId: widget.listingId,
            propertyId: widget.propertyId,
            organizationId: widget.organizationId,
            name: _name.text.trim(),
            email: _email.text.trim(),
            phoneNumber: _phone.text.trim(),
            message: _message.text.trim(),
          );
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            e is ApiException && e.message.isNotEmpty ? e.message : 'Could not send your enquiry. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label, String? error) => InputDecoration(
        labelText: label,
        errorText: _attempted ? error : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
      );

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

  Widget _sentView(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        const Icon(LucideIcons.circleCheck, color: AppTheme.success, size: 48),
        const SizedBox(height: 12),
        const Text('Enquiry sent', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
        const SizedBox(height: 6),
        const Text(
          'The company has your question and will reply to the email you gave.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))),
      ],
    );
  }

  Widget _formView(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Send an enquiry', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
        const SizedBox(height: 4),
        Text(widget.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 16),
        TextField(key: const Key('enquiry-name'), controller: _name, decoration: _field('Your name', _nameError)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('enquiry-email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: _field('Email', _emailError),
        ),
        const SizedBox(height: 12),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: _field('Phone (optional)', null)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('enquiry-message'),
          controller: _message,
          minLines: 3,
          maxLines: 6,
          maxLength: 4000,
          decoration: _field('Your question', _messageError),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Container(
            key: const Key('enquiry-error'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(12)),
            child: Text(_error!, style: const TextStyle(color: AppTheme.error, fontSize: 13)),
          ),
        ],
        const SizedBox(height: 12),
        ElevatedButton(
          key: const Key('enquiry-send'),
          onPressed: _busy ? null : _send,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Send enquiry'),
        ),
      ],
    );
  }
}
