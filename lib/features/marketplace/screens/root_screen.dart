import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/custom_bottom_nav.dart';
import '../../../core/providers/root_tab_provider.dart';
import 'home_screen.dart';
import 'marketplace_tab_screen.dart';
import '../../directory/screens/directory_screen.dart';
import '../../exhibition/screens/live_broadcasts_screen.dart';
import '../../../core/widgets/account_button.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/update/app_update.dart';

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
          // Top right of every tab: saved properties, then "Sign in" or the account menu.
          const Positioned(
            top: 0,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [LanguageButton(), SizedBox(width: 8), SavedButton(), SizedBox(width: 8), AccountButton()]),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavBar(
        currentIndex: safeIndex,
        onTap: (index) => ref.read(rootTabIndexProvider.notifier).state = index,
      ),
    );
  }
}
