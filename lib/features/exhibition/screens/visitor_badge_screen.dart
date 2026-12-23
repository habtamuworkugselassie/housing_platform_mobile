import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/expo_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/phone_number.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/sized_image.dart';

/// The free expo visitor badge. A phone that already registered opens straight on its badge;
/// otherwise the short registration form comes first. The badge's QR code is scanned at the door.
class VisitorBadgeScreen extends ConsumerStatefulWidget {
  const VisitorBadgeScreen({super.key});

  @override
  ConsumerState<VisitorBadgeScreen> createState() => _VisitorBadgeScreenState();
}

class _VisitorBadgeScreenState extends ConsumerState<VisitorBadgeScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _organization = TextEditingController();
  final _interests = TextEditingController();
  String _type = 'HOMEBUYER';
  VisitorBadge? _badge;
  bool _checking = true;
  bool _attempted = false;
  bool _busy = false;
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
    _restore();
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _organization, _interests]) {
      c.dispose();
    }
    super.dispose();
  }

  /// A badge saved on this phone is read again, so a check-in or a cancellation shows.
  Future<void> _restore() async {
    final code = await ref.read(visitorBadgeStoreProvider).read();
    if (code != null) {
      try {
        final badge = await ref.read(exhibitionServiceProvider).getBadge(code);
        if (mounted) setState(() => _badge = badge);
      } catch (_) {
        // Not readable now: the form is shown, and registering the same email returns the badge.
      }
    }
    if (mounted) setState(() => _checking = false);
  }

  String? get _nameError => _name.text.trim().length < 2 ? 'Enter your full name.' : null;
  String? get _emailError =>
      _email.text.trim().isNotEmpty && PhoneNumber.isValidEmail(_email.text) ? null : 'Enter a valid email; the badge is sent to it.';

  Future<void> _register() async {
    setState(() {
      _attempted = true;
      _error = null;
    });
    if (_nameError != null || _emailError != null) return;
    setState(() => _busy = true);
    try {
      final badge = await ref.read(exhibitionServiceProvider).registerVisitor(
            fullName: _name.text,
            email: _email.text,
            phone: _phone.text,
            organization: _organization.text,
            visitorType: _type,
            interests: _interests.text,
          );
      await ref.read(visitorBadgeStoreProvider).save(badge.code);
      if (mounted) setState(() => _badge = badge);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not register. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label, [String? error]) => InputDecoration(
        labelText: trn(label),
        errorText: trn(_attempted ? error : null),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _checking
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: _badge != null ? _badgeView(_badge!) : _formView(),
            ),
    );
  }

  List<Widget> _badgeView(VisitorBadge b) => [
        const SectionHeader(
          eyebrow: 'Expo 2027',
          title: 'Your visitor badge',
          subtitle: '{{expo_dates}} · Addis Convention Center',
        ),
        const SizedBox(height: 20),
        Container(
          key: const Key('visitor-badge'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            children: [
              Text(b.fullName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              const SizedBox(height: 4),
              Text([b.typeLabel, if (b.organization != null) b.organization!].join(' · '),
                  textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
              const SizedBox(height: 16),
              AspectRatio(
                aspectRatio: 1,
                child: b.cancelled
                    ? const Center(child: Icon(LucideIcons.ban, size: 64, color: AppTheme.textMuted))
                    : netImage(
                        b.qrUrl,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Text('The QR code could not be loaded. Your code below works at the door too.',
                              textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary)),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              SelectableText(b.code,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2, color: AppTheme.primaryColorDark)),
              const SizedBox(height: 8),
              Text(
                b.cancelled
                    ? 'This badge was cancelled. Contact the organizers.'
                    : b.checkedIn
                        ? 'Checked in. Welcome to the expo.'
                        : 'Show this code at the entrance. Entry is free.',
                textAlign: TextAlign.center,
                style: TextStyle(color: b.cancelled ? AppTheme.error : AppTheme.textSecondary),
              ),
            ],
          ),
        ),
        if (b.alreadyRegistered)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('This email was already registered, so here is the badge it already had.',
                textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          ),
        const SizedBox(height: 12),
        const Text('A copy was sent to your email.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
      ];

  List<Widget> _formView() => [
        const SectionHeader(
          eyebrow: 'Expo 2027',
          title: 'Free visitor badge',
          subtitle: 'Register once. Your QR badge opens here and is sent to your email.',
        ),
        const SizedBox(height: 20),
        TextField(key: const Key('visitor-name'), controller: _name, decoration: _field('Full name', _nameError)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('visitor-email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: _field('Email', _emailError),
        ),
        const SizedBox(height: 12),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: _field('Phone (optional)')),
        const SizedBox(height: 12),
        TextField(controller: _organization, decoration: _field('Company or organization (optional)')),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const Key('visitor-type'),
          value: _type,
          isExpanded: true,
          decoration: _field('I am visiting as'),
          items: [for (final e in visitorTypes.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() => _type = v ?? _type),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _interests,
          minLines: 2,
          maxLines: 4,
          maxLength: 1000,
          decoration: _field('What are you looking for? (optional)'),
        ),
        if (_error != null)
          Container(
            key: const Key('visitor-error'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(12)),
            child: Text(_error!, style: const TextStyle(color: AppTheme.error, fontSize: 13)),
          ),
        GoldButton(key: const Key('visitor-submit'), label: 'Get my badge', expand: true, loading: _busy, onPressed: _busy ? null : _register),
      ];
}
