import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/auth_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';

/// "Continue with Google", followed by an OR divider. One button for every place the app signs
/// someone in (the sign-in screen and the first step of an order).
///
/// Renders nothing where Google sign-in is not available, so the caller's form stands alone.
/// A failure is shown under the button; a dismissed account picker is not a failure.
class GoogleSignInButton extends ConsumerStatefulWidget {
  final ValueChanged<AuthResponse> onSignedIn;
  final bool enabled;
  const GoogleSignInButton({super.key, required this.onSignedIn, this.enabled = true});

  @override
  ConsumerState<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends ConsumerState<GoogleSignInButton> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final idToken = await ref.read(googleAuthGatewayProvider).obtainIdToken();
      if (idToken == null) return; // dismissed
      final notifier = ref.read(authProvider.notifier);
      final AuthResponse auth;
      try {
        auth = await notifier.loginWithGoogle(idToken);
      } finally {
        // The failure is shown here, under the button; do not also raise it as a screen-level error.
        notifier.clearError();
      }
      if (mounted) widget.onSignedIn(auth);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiException && e.message.isNotEmpty
          ? e.message
          : 'Google sign-in did not complete. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.read(googleAuthGatewayProvider).isAvailable) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('google-button'),
          onPressed: _busy || !widget.enabled ? null : _signIn,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.g_mobiledata, size: 26),
          label: const Text('Continue with Google'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.textPrimary,
            side: const BorderSide(color: AppTheme.borderColor),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, key: const Key('google-error'), style: const TextStyle(color: AppTheme.error, fontSize: 13)),
        ],
        const SizedBox(height: 16),
        const Row(children: [
          Expanded(child: Divider()),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('OR', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
          ),
          Expanded(child: Divider()),
        ]),
        const SizedBox(height: 16),
      ],
    );
  }
}
