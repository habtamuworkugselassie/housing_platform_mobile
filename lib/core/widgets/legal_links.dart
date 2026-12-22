import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../network/api_config.dart';
import '../theme/theme.dart';

/// The website's legal pages, which the app links to rather than copies.
class LegalPages {
  LegalPages._();
  static String get terms => webPage('/terms');
  static String get privacy => webPage('/privacy');

  /// A page of the website in the reader's language: Amharic pages are under `/am`.
  static String webPage(String path) =>
      '${ApiConfig.baseOrigin}${currentLanguage == AppLanguage.amharic ? '/am' : ''}$path';
  static const supportEmail = 'ethiobuildconnectexpo@gmail.com';

  static Future<void> open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      // No browser on this device; nothing to open it with.
    }
  }

  static Future<void> emailSupport() async {
    try {
      await launchUrl(Uri.parse('mailto:$supportEmail?subject=Ethio%20Build%20Connect%20app'));
    } catch (_) {
      // No mail app set up.
    }
  }
}

/// "By continuing you agree to our Terms of use and Privacy policy", with both as links. Shown
/// wherever an account is created or opened, as both app stores expect.
class LegalAgreementNote extends StatefulWidget {
  const LegalAgreementNote({super.key});

  @override
  State<LegalAgreementNote> createState() => _LegalAgreementNoteState();
}

class _LegalAgreementNoteState extends State<LegalAgreementNote> {
  late final _terms = TapGestureRecognizer()..onTap = () => LegalPages.open(LegalPages.terms);
  late final _privacy = TapGestureRecognizer()..onTap = () => LegalPages.open(LegalPages.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w700);
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 12, height: 1.45, color: AppTheme.textSecondary),
        children: [
          TextSpan(text: trn('By continuing you agree to our')),
          const TextSpan(text: ' '),
          TextSpan(text: trn('Terms of use'), style: link, recognizer: _terms),
          const TextSpan(text: ' '),
          TextSpan(text: trn('and')),
          const TextSpan(text: ' '),
          TextSpan(text: trn('Privacy policy'), style: link, recognizer: _privacy),
          const TextSpan(text: '.'),
        ],
      ),
      key: const Key('legal-agreement'),
      textAlign: TextAlign.center,
    );
  }
}

/// "Ethio Build Connect 1.3.0": which version this is, for a person describing a problem to support.
class AppVersionLabel extends StatefulWidget {
  const AppVersionLabel({super.key});

  @override
  State<AppVersionLabel> createState() => _AppVersionLabelState();
}

class _AppVersionLabelState extends State<AppVersionLabel> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _version = info.version);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) => Text(
        _version.isEmpty ? 'Ethio Build Connect' : 'Ethio Build Connect $_version',
        key: const Key('app-version'),
        style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
      );
}
