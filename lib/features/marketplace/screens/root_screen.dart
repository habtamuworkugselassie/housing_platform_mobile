import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/custom_bottom_nav.dart';
import '../../../core/providers/root_tab_provider.dart';
import 'home_screen.dart';
import 'marketplace_tab_screen.dart';
import '../../directory/screens/directory_screen.dart';
import '../../exhibition/screens/live_broadcasts_screen.dart';
import '../../../core/widgets/account_button.dart';
import '../../agent/agent_chat_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/update/app_update.dart';
import '../../../core/providers/auth_provider.dart';
import '../../auth/screens/auth_screen.dart';

class RootScreen extends ConsumerStatefulWidget {
  const RootScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends ConsumerState<RootScreen> {
  bool _updatePrompted = false;

  @override
  void initState() {
    super.initState();
    appStarted = true;
    // Sideload update check: once per launch, after the first frame so it never delays startup.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final update = await ref.read(appUpdateProvider.future);
      if (!mounted || _updatePrompted || update == null) return;
      _updatePrompted = true;
      await maybeShowUpdateSheet(context, update);
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(rootTabIndexProvider);
    final showLogin = ref.watch(rootLoginProvider) && !ref.watch(authProvider).isAuthenticated;
    // Signing in (here, by Google, or through the phone code screens) puts the tab back.
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.isAuthenticated && ref.read(rootLoginProvider)) ref.read(rootLoginProvider.notifier).state = false;
    });

    // The order is RootTab's. Signing in changes nothing here: the account is the floating button.
    const List<Widget> activeScreens = [
      HomeScreen(),
      MarketplaceTabScreen(),
      DirectoryScreen(),
      LiveBroadcastsScreen(showBackButton: false),
    ];

    final safeIndex = currentIndex >= activeScreens.length ? 0 : currentIndex;

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: safeIndex, children: activeScreens),
          if (showLogin) const Positioned.fill(child: AuthScreen(embedded: true)),
          // Bottom right of every tab, above the bottom bar: the chat with Selam, the same for
          // everyone. On Live it sits above that tab's own "Go live" button.
          if (!showLogin)
            Positioned(
              right: 16,
              bottom: safeIndex == RootTab.live ? 84 : 16,
              child: const AgentLauncher(),
            ),
          // Top right of every tab: saved properties, then "Sign in" or the account menu. Over the
          // sign-in page only the language button stays.
          Positioned(
            top: 0,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: showLogin
                      ? const [LanguageButton()]
                      : const [LanguageButton(), SizedBox(width: 8), SavedButton(), SizedBox(width: 8), AccountButton()],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: safeIndex,
        onTap: (index) {
          ref.read(rootLoginProvider.notifier).state = false;
          ref.read(rootTabIndexProvider.notifier).state = index;
        },
      ),
    );
  }
}
