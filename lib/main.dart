import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/diagnostics/app_debug.dart';
import 'core/i18n/expo_dates.dart';
import 'core/i18n/i18n.dart';
import 'core/theme/theme.dart';
import 'features/marketplace/screens/root_screen.dart';
import 'features/splash/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final language = await loadSavedLanguage(LanguageStore());
  await loadSavedExpoDates(ExpoDatesStore());
  // Testing builds only: collects what fails, for an admin to read while debugging is on.
  await AppDebug.start();
  collectUncaughtErrors();
  runApp(
    ProviderScope(
      overrides: [initialLanguageProvider.overrideWithValue(language)],
      child: const HousingPlatformMobileApp(),
    ),
  );
}

class HousingPlatformMobileApp extends ConsumerWidget {
  const HousingPlatformMobileApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    // The Expo's dates are a setting on the server: asked for once, here.
    ref.watch(expoDatesProvider);
    return MaterialApp(
      // A new key rebuilds every screen in the new language; after the splash it reopens on Home.
      key: ValueKey(language),
      title: 'Ethio Build Connect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: appStarted ? const RootScreen() : const SplashScreen(),
    );
  }
}
