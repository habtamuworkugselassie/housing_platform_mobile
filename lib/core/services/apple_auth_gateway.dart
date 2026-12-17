import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// What Apple hands the app when someone signs in with their Apple ID.
class AppleCredential {
  final String identityToken;
  final String? authorizationCode;

  /// Apple shares the name only the first time a person signs in to the app.
  final String? givenName;
  final String? familyName;
  const AppleCredential({required this.identityToken, this.authorizationCode, this.givenName, this.familyName});

  Map<String, dynamic> toJson() => {
        'identityToken': identityToken,
        if (authorizationCode != null) 'authorizationCode': authorizationCode,
        if (givenName != null) 'givenName': givenName,
        if (familyName != null) 'familyName': familyName,
      };
}

/// Thin wrapper over `sign_in_with_apple` so screens and tests never touch the plugin directly.
///
/// iPhone and iPad only: App Review requires Sign in with Apple wherever an iOS app offers
/// another sign-in service (Google). Returns null when the person dismissed Apple's sheet.
class AppleAuthGateway {
  bool get isAvailable => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<AppleCredential?> obtainCredential() async {
    if (!isAvailable) throw StateError('Sign in with Apple is offered on iPhone and iPad only');
    try {
      final c = await SignInWithApple.getAppleIDCredential(
        scopes: const [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
      );
      final token = c.identityToken;
      if (token == null || token.isEmpty) throw StateError('Apple returned no identity token');
      return AppleCredential(
        identityToken: token,
        authorizationCode: c.authorizationCode,
        givenName: c.givenName,
        familyName: c.familyName,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
}
