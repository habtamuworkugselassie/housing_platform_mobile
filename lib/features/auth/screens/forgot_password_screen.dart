import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/custom_back_button.dart';

/// The website's forgot-password page: the server emails a reset link, and the link opens the
/// website's reset page. The same answer is shown whether or not the address has an account.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = tr('Valid email is required'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _sent = false;
    });
    try {
      await ref.read(authServiceProvider).forgotPassword(email);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.violet50,
      appBar: AppBar(leading: const CustomBackButton(), backgroundColor: Colors.transparent, elevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowPill('Your account'),
              const SizedBox(height: 12),
              Text('Forgot password', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text("Enter your email and we'll send you a link to reset your password.",
                  style: TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.4)),
              const SizedBox(height: 20),
              TextField(
                key: const Key('forgot-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: trn('Email address'),
                  prefixIcon: const Icon(LucideIcons.mail, color: AppTheme.textSecondary),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, key: const Key('forgot-error'), style: const TextStyle(color: AppTheme.error)),
              ],
              if (_sent) ...[
                const SizedBox(height: 12),
                const Text(
                  "If an account exists for that email, we've sent a password reset link. Check your inbox and spam folder.",
                  key: Key('forgot-sent'),
                  style: TextStyle(color: Color(0xFF047857), height: 1.4),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                key: const Key('forgot-send'),
                onPressed: _busy ? null : _send,
                child: Text(_busy ? 'Sending…' : 'Send reset link'),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Back to login')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
