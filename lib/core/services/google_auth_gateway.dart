import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/google_config.dart';

/// Thin wrapper over `google_sign_in` so screens and tests never touch the plugin directly.
///
/// The ID token is requested with the web client id as `serverClientId`, which makes its audience
/// the same value the backend verifies. Returns null when the user dismissed the account picker.
class GoogleAuthGateway {
  GoogleSignIn? _client;

  /// Android always; iPhone once its own OAuth client is set ([GoogleConfig.iosClientId]),
  /// because the plugin fails on iOS without one.
  bool get isAvailable {
    if (!GoogleConfig.isConfigured || kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.android) return true;
    return defaultTargetPlatform == TargetPlatform.iOS && GoogleConfig.iosClientId.isNotEmpty;
  }

  GoogleSignIn _signIn() => _client ??= GoogleSignIn(
        scopes: const ['email', 'profile'],
        // iOS signs in with its own client; the token is still addressed to the web client.
        clientId: defaultTargetPlatform == TargetPlatform.iOS ? GoogleConfig.iosClientId : null,
        serverClientId: GoogleConfig.webClientId,
      );

  Future<String?> obtainIdToken() async {
    if (!isAvailable) {
      throw StateError('Google sign-in is not configured (GOOGLE_WEB_CLIENT_ID)');
    }
    final account = await _signIn().signIn();
    if (account == null) return null;
    final auth = await account.authentication;
    return auth.idToken;
  }

  Future<void> signOut() async {
    try {
      await _client?.signOut();
    } catch (_) {
      // Nothing to do: the platform session is already gone.
    }
  }
}
