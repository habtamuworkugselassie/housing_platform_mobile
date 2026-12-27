import '../../../core/diagnostics/app_debug.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/auth_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart' show SignInWithAppleButton;

/// The sign-in services, followed by an OR divider: "Continue with Apple" (iPhone and iPad) and
/// "Continue with Google". One widget for every place the app signs someone in (the sign-in
/// screen and the first step of an order).
///
/// Apple's button comes first and is as large as Google's: App Review requires Sign in with
/// Apple wherever an iOS app offers another sign-in service, shown at least as prominently.
///
/// Renders nothing where neither is available, so the caller's form stands alone. A failure is
/// shown under the buttons; a dismissed account picker is not a failure.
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

  /// One sign-in attempt: [exchange] returns null when the person dismissed the provider's sheet.
  Future<void> _run(Future<AuthResponse?> Function(AuthNotifier notifier) exchange, String failed) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final notifier = ref.read(authProvider.notifier);
      final AuthResponse? auth;
      try {
        auth = await exchange(notifier);
      } finally {
        // The failure is shown here, under the buttons; do not also raise it as a screen-level error.
        notifier.clearError();
      }
      if (auth != null && mounted) widget.onSignedIn(auth);
    } catch (e, stack) {
      // What the phone itself refused (a signing key Google does not know is "sign_in_failed, 10")
      // never reaches the server, so it is noted for the app's debugging: the person only sees
      // "did not complete".
      if (e is! ApiException) _note(e, stack);
      if (!mounted) return;
      setState(() => _error = e is ApiException && e.message.isNotEmpty ? e.message : failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Notes a refusal with the name and signing key this copy of the app was installed with.
  /// Google matches exactly those two against an Android client, so when it answers
  /// "sign_in_failed, 10" this is what has to be registered, whatever a console says.
  Future<void> _note(Object error, StackTrace stack) async {
    var installed = '';
    try {
      final info = await PackageInfo.fromPlatform();
      installed = ' [installed as ${info.packageName}, signing key ${info.buildSignature}]';
    } catch (_) {
      // The refusal is still noted, without what it was installed as.
    }
    AppDebug.instance?.record(AppFailure.app('$error$installed', stack));
  }

  Future<void> _signInWithGoogle() => _run((notifier) async {
        final idToken = await ref.read(googleAuthGatewayProvider).obtainIdToken();
        return idToken == null ? null : notifier.loginWithGoogle(idToken);
      }, 'Google sign-in did not complete. Please try again.');

  Future<void> _signInWithApple() => _run((notifier) async {
        final credential = await ref.read(appleAuthGatewayProvider).obtainCredential();
        return credential == null ? null : notifier.loginWithApple(credential);
      }, 'Sign in with Apple did not complete. Please try again.');

  @override
  Widget build(BuildContext context) {
    final google = ref.read(googleAuthGatewayProvider).isAvailable;
    final apple = ref.read(appleAuthGatewayProvider).isAvailable;
    if (!google && !apple) return const SizedBox.shrink();
    final off = _busy || !widget.enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (apple) ...[
          // Apple's own button (logo, wording and colours follow its guidelines), in the app's pill shape.
          Opacity(
            opacity: off ? 0.6 : 1,
            child: SignInWithAppleButton(
              key: const Key('apple-button'),
              text: 'Continue with Apple',
              height: 54,
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              onPressed: off ? () {} : _signInWithApple,
            ),
          ),
          if (google) const SizedBox(height: 12),
        ],
        if (google)
          OutlinedButton.icon(
            key: const Key('google-button'),
            onPressed: off ? null : _signInWithGoogle,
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
