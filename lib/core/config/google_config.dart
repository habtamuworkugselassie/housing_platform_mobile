/// "Sign in with Google" configuration.
///
/// The app requests an ID token whose audience is the **web** OAuth client id, the same value the
/// backend verifies (`GOOGLE_OAUTH_CLIENT_ID`) and the web frontend uses (`VITE_GOOGLE_CLIENT_ID`).
/// Android additionally needs an Android OAuth client (package name + SHA-1) in the same Google
/// project; iOS needs `GIDClientID` and the reversed-client-id URL scheme in Info.plist.
///
/// The web client id is public (it is in the web page too), so it is the default here. Another
/// Google project can be used with:
///   flutter build apk --dart-define=GOOGLE_WEB_CLIENT_ID=xxxx.apps.googleusercontent.com
class GoogleConfig {
  GoogleConfig._();

  static const String webClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '206754264893-5a744d6jfq3h6n6hhhs3ghtita301l0l.apps.googleusercontent.com',
  );

  /// The iOS OAuth client (Google Cloud > Credentials > iOS, bundle id
  /// com.ethiobuildconnect.housingplatformapp). Empty until it exists; while empty the Google
  /// button is not shown on iPhone. Its reversed form must also be a URL scheme in
  /// ios/Runner/Info.plist (CFBundleURLTypes), or Google cannot return to the app.
  static const String iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID', defaultValue: '');

  static bool get isConfigured => webClientId.isNotEmpty;
}
