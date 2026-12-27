import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as m show Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/auth/screens/auth_screen.dart';
import '../../features/bids/screens/my_bids_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/orders/screens/my_orders_screen.dart';
import '../../features/orders/screens/my_quotes_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/purchase/screens/my_purchase_orders_screen.dart';
import '../../features/saved/saved_properties_screen.dart';
import '../../features/workspace/screens/workspace_screen.dart';
import '../../features/workspace/workspace_providers.dart';
import '../providers/auth_provider.dart';
import '../providers/saved_properties_provider.dart';
import '../services/notification_service.dart';
import '../theme/theme.dart';

/// The account button that floats at the top right of every tab.
///
/// The bottom bar is the same four tabs for everyone; signing in adds nothing to it. A signed-in
/// person gets their initial here, which opens their account menu; a visitor gets "Sign in".
class AccountButton extends ConsumerWidget {
  const AccountButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    if (!auth.isAuthenticated) {
      return Material(
        color: AppTheme.violet50,
        shape: const StadiumBorder(side: BorderSide(color: AppTheme.violet100)),
        elevation: 2,
        shadowColor: Colors.black26,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('account-sign-in'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen())),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(LucideIcons.circleUser, size: 18, color: AppTheme.primaryColorDark),
              SizedBox(width: 6),
              Text('Sign in', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.primaryColorDark)),
            ]),
          ),
        ),
      );
    }
    final first = auth.user?.firstName ?? '';
    return Semantics(
      button: true,
      label: 'My account',
      child: Material(
        color: AppTheme.brandPanel,
        shape: const CircleBorder(side: BorderSide(color: AppTheme.goldBright, width: 2)),
        elevation: 3,
        shadowColor: Colors.black38,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('account-button'),
          onTap: () => showAccountMenu(context),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Center(
              child: Text(first.isNotEmpty ? first[0].toUpperCase() : 'U',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white, fontSize: 16)),
            ),
          ),
        ),
      ),
    );
  }
}

/// The signed-in person's places: profile, orders, quotes, property purchase orders.
Future<void> showAccountMenu(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // The menu grows with what the account can do; on a short phone it scrolls instead of being cut.
    isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
    backgroundColor: AppTheme.surfaceColor,
    builder: (sheet) => Consumer(
      builder: (context, ref, _) {
        final user = ref.watch(authProvider).user;
        final access = ref.watch(workspaceAccessProvider);
        final workspace = access?.canOpenWorkspace ?? false;
        // Bidding is for companies that can bid on tenders, as in the workspace: a buyer does not
        // see it (it would only say the account is not linked to an organization).
        final bidder = access?.bidder ?? false;
        final buyer = access?.buyer ?? false;
        void open(Widget screen) {
          Navigator.pop(sheet);
          Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (user != null && (user.fullName.isNotEmpty || user.email.isNotEmpty))
                  ListTile(
                    title: Text(user.fullName.isEmpty ? 'My account' : user.fullName, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: user.email.isEmpty ? null : Text(user.email),
                  ),
                if (workspace)
                  _item(const Key('menu-workspace'), LucideIcons.building2, 'Company workspace', () => open(const WorkspaceScreen())),
                _item(const Key('menu-profile'), LucideIcons.user, 'Profile', () => open(const ProfileScreen())),
                _notificationsItem(ref, () => open(const NotificationsScreen())),
                _item(const Key('menu-orders'), LucideIcons.package, 'My orders', () => open(const MyOrdersScreen())),
                _item(const Key('menu-quotes'), LucideIcons.fileText, 'My quotes', () => open(const MyQuotesScreen())),
                if (bidder) _item(const Key('menu-bids'), LucideIcons.gavel, 'My bids', () => open(const MyBidsScreen())),
                // Buying a property is for buyer accounts, as on the website: the server refuses the
                // list to a company account, which only saw "Access denied" here.
                if (buyer)
                  _item(const Key('menu-purchase-orders'), LucideIcons.fileSignature, 'My purchase orders',
                      () => open(const MyPurchaseOrdersScreen())),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// "Notifications", with how many are unread.
Widget _notificationsItem(WidgetRef ref, VoidCallback onTap) {
  final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
  return ListTile(
    key: const Key('menu-notifications'),
    leading: const Icon(LucideIcons.bell, color: AppTheme.primaryColor, size: 20),
    title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w600)),
    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
      if (unread > 0)
        Container(
          key: const Key('menu-notifications-count'),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: AppTheme.error, borderRadius: BorderRadius.circular(999)),
          child: m.Text('$unread', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
      const SizedBox(width: 6),
      const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
    ]),
    onTap: onTap,
  );
}

Widget _item(Key key, IconData icon, String label, VoidCallback onTap) => ListTile(
      key: key,
      leading: Icon(icon, color: AppTheme.primaryColor, size: 20),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
      onTap: onTap,
    );

/// The floating heart beside the account button: the saved properties, with how many there are.
/// It is there for everyone, because saving needs no account.
class SavedButton extends ConsumerWidget {
  const SavedButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(savedPropertiesProvider).length;
    return Semantics(
      button: true,
      label: count == 0 ? 'Saved properties' : 'Saved properties, $count',
      child: Material(
        color: AppTheme.surfaceColor,
        shape: const CircleBorder(side: BorderSide(color: AppTheme.borderColor)),
        elevation: 2,
        shadowColor: Colors.black26,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('saved-button'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedPropertiesScreen())),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(count > 0 ? Icons.favorite : LucideIcons.heart, size: 19, color: count > 0 ? AppTheme.error : AppTheme.textPrimary),
                if (count > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 15),
                      height: 15,
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppTheme.brandDeep, borderRadius: BorderRadius.circular(999)),
                      child: Text('$count', style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The floating language switch, as the website's EN / አማ: one tap changes the language.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    final next = language == AppLanguage.amharic ? AppLanguage.english : AppLanguage.amharic;
    return Semantics(
      button: true,
      label: 'Language: ${AppLanguage.names[language]}. Tap for ${AppLanguage.names[next]}.',
      child: Material(
        color: AppTheme.surfaceColor,
        shape: const StadiumBorder(side: BorderSide(color: AppTheme.borderColor)),
        elevation: 2,
        shadowColor: Colors.black26,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('language-button'),
          onTap: () => ref.read(languageProvider.notifier).set(next),
          child: SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(LucideIcons.globe, size: 16, color: AppTheme.textPrimary),
                const SizedBox(width: 5),
                // The language's own name is never translated.
                m.Text(language == AppLanguage.amharic ? 'አማ' : 'EN',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
