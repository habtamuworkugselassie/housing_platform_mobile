import '../../../core/widgets/legal_links.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../orders/screens/my_orders_screen.dart';
import '../../orders/screens/my_quotes_screen.dart';
import '../../purchase/screens/my_purchase_orders_screen.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../../core/models/user_profile_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/profile_provider.dart';
import '../../../core/providers/root_tab_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/network/media_helper.dart';
import '../screens/edit_profile_screen.dart';
import 'password_screen.dart';
import 'payment_preferences_screen.dart';
import '../../../core/widgets/sized_image.dart';

/// Profile screen: view profile, edit, logout. Opened from the account button's menu.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;

    if (!isAuthenticated) {
      // Signed out here (a session that ended): a way back and a way in, never a dead end.
      return Scaffold(
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        appBar: AppBar(leading: const CustomBackButton(), backgroundColor: AppTheme.scaffoldBackgroundColor, elevation: 0),
        bottomNavigationBar: BottomActionBar(children: [
          PrimaryAction(
            key: const Key('profile-sign-in'),
            label: 'Sign in',
            icon: LucideIcons.logIn,
            onPressed: () {
              ref.read(rootLoginProvider.notifier).state = true;
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ]),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.user, size: 64, color: AppTheme.textSecondary),
                const SizedBox(height: 16),
                Text(
                  'Sign in to view your profile',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: SafeArea(
        child: profileAsync.when(
          data: (profile) {
            if (profile == null) {
              return const Center(child: Text('Unable to load profile', style: TextStyle(color: AppTheme.textSecondary)));
            }
            return _ProfileContent(profile: profile);
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(color: AppTheme.primaryColor),
            ),
          ),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.alertCircle, size: 48, color: AppTheme.error),
                  const SizedBox(height: 16),
                  Text(
                    'Failed to load profile',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.textPrimary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    err.toString().replaceFirst(RegExp(r'^Exception:?\s*'), ''),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileContent extends ConsumerWidget {
  final UserProfile profile;

  const _ProfileContent({required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProfileHeader(profile: profile),
          const SizedBox(height: 24),
          _AccountCard(profile: profile),
          const SizedBox(height: 24),
          _ProfileGroup(title: 'My activity', rows: [
            _ProfileRow(
              key: const Key('profile-orders'),
              icon: LucideIcons.package,
              label: 'My orders',
              hint: 'Products you ordered',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyOrdersScreen())),
            ),
            _ProfileRow(
              key: const Key('profile-quotes'),
              icon: LucideIcons.fileText,
              label: 'My quotes',
              hint: 'Prices sellers answered with',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyQuotesScreen())),
            ),
            _ProfileRow(
              key: const Key('my-purchase-orders'),
              icon: LucideIcons.fileSignature,
              label: 'My purchase orders',
              hint: 'Properties you are buying',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyPurchaseOrdersScreen())),
            ),
          ]),
          const SizedBox(height: 16),
          _ProfileGroup(title: 'Settings', rows: [
            _ProfileRow(
              key: const Key('profile-edit'),
              icon: LucideIcons.userPen,
              label: 'Edit profile',
              hint: 'Name, phone and photo',
              onPressed: () async {
                final updated = await Navigator.of(context).push<UserProfile>(
                  MaterialPageRoute(builder: (_) => EditProfileScreen(initialProfile: profile)),
                );
                if (updated != null && context.mounted) {
                  ref.read(authProvider.notifier).updateUserFromProfile(updated);
                  ref.invalidate(profileProvider);
                }
              },
            ),
            _ProfileRow(
              key: const Key('profile-password'),
              icon: LucideIcons.keyRound,
              label: profile.hasPassword ? 'Change password' : 'Set a password',
              onPressed: () => _openAndRefresh(context, ref, PasswordScreen(profile: profile)),
            ),
            _ProfileRow(
              key: const Key('profile-payment'),
              icon: LucideIcons.wallet,
              label: 'Payment method',
              hint: 'Preselected when you pay',
              onPressed: () => _openAndRefresh(context, ref, PaymentPreferencesScreen(profile: profile)),
            ),
          ]),
          const SizedBox(height: 16),
          _ProfileGroup(title: 'About', rows: [
            _ProfileRow(
              key: const Key('profile-terms'),
              icon: LucideIcons.fileText,
              label: 'Terms of use',
              onPressed: () => LegalPages.open(LegalPages.terms),
            ),
            _ProfileRow(
              key: const Key('profile-privacy'),
              icon: LucideIcons.shieldCheck,
              label: 'Privacy policy',
              onPressed: () => LegalPages.open(LegalPages.privacy),
            ),
            _ProfileRow(
              key: const Key('profile-support'),
              icon: LucideIcons.lifeBuoy,
              label: 'Contact support',
              hint: LegalPages.supportEmail,
              onPressed: LegalPages.emailSupport,
            ),
          ]),
          const SizedBox(height: 24),
          SecondaryAction(
            key: const Key('profile-logout'),
            label: 'Log out',
            icon: LucideIcons.logOut,
            danger: true,
            onPressed: () => _handleLogout(context, ref),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _handleDeleteAccount(context, ref),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.error,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text('Delete my account'),
          ),
          const SizedBox(height: 24),
          const Center(child: AppVersionLabel()),
        ],
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceColor,
        title: const Text('Logout', style: TextStyle(color: AppTheme.textPrimary)),
        content: const Text(
          'Are you sure you want to sign out?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await ref.read(authProvider.notifier).logout();
      if (context.mounted) {
        ref.read(rootLoginProvider.notifier).state = true;
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  Future<void> _handleDeleteAccount(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceColor,
        title: const Text('Delete account', style: TextStyle(color: AppTheme.textPrimary)),
        content: const Text(
          'This permanently deletes your account and personal data, and cannot be undone. Continue?',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(userServiceProvider).deleteAccount();
      await ref.read(authProvider.notifier).logout();
      if (context.mounted) {
        ref.read(rootLoginProvider.notifier).state = true;
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not delete your account: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    }
  }
}

class _ProfileHeader extends ConsumerWidget {
  final UserProfile profile;

  const _ProfileHeader({required this.profile});

  Future<void> _pickAndUploadImage(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uploading profile picture...')),
      );
      try {
        final userService = ref.read(userServiceProvider);
        final updatedProfile = await userService.uploadProfileImage(File(pickedFile.path));
        if (context.mounted) {
          ref.read(authProvider.notifier).updateUserFromProfile(updatedProfile);
          ref.invalidate(profileProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile picture updated successfully!'), backgroundColor: AppTheme.success),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to upload image: $e'), backgroundColor: AppTheme.error),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = profile.firstName.isNotEmpty
        ? profile.firstName[0].toUpperCase()
        : (profile.email.isNotEmpty ? profile.email[0].toUpperCase() : 'U');
        
    final imageUrl = mediaUrl(profile.profileImageUrl);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _pickAndUploadImage(context, ref),
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: AppTheme.primaryColor,
                  backgroundImage: imageUrl != null && imageUrl.isNotEmpty ? sizedNetworkImage(imageUrl) : null,
                  child: imageUrl == null || imageUrl.isEmpty ? Text(
                    initial,
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
                  ) : null,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: const Icon(LucideIcons.camera, size: 14, color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                if (profile.email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    profile.email,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  final UserProfile profile;

  const _AccountCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.user, size: 20, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text(
                'Account',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _RowLabel(label: 'Full name', value: profile.fullName),
          _RowLabel(label: 'Email', value: profile.email.isNotEmpty ? profile.email : '—'),
          _RowLabel(label: 'Phone', value: profile.phoneNumber ?? '—'),
          _RowLabel(
            label: 'Account type',
            value: profile.roles.isNotEmpty ? profile.roles.join(', ') : '—',
          ),
          if (profile.isBuyer)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(LucideIcons.badgeCheck, size: 16, color: AppTheme.verifiedBadgeBlue),
                  const SizedBox(width: 6),
                  Text(
                    'Buyer account',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.verifiedBadgeBlue),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _openAndRefresh(BuildContext context, WidgetRef ref, Widget screen) async {
  final updated = await Navigator.of(context).push<UserProfile>(MaterialPageRoute(builder: (_) => screen));
  if (updated != null && context.mounted) ref.invalidate(profileProvider);
}

/// A titled card of rows, the way a phone's settings are grouped.
class _ProfileGroup extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _ProfileGroup({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(tr(title).toUpperCase(),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: AppTheme.textSecondary)),
        ),
        Material(
          color: AppTheme.surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            side: const BorderSide(color: AppTheme.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 68, color: AppTheme.borderColor),
                row,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? hint;
  final VoidCallback onPressed;
  const _ProfileRow({super.key, required this.icon, required this.label, this.hint, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onPressed,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(color: AppTheme.violet50, shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: AppTheme.primaryColorDark),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
      subtitle: hint == null ? null : Text(hint!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      trailing: const Icon(LucideIcons.chevronRight, size: 18, color: AppTheme.textSecondary),
    );
  }
}

class _RowLabel extends StatelessWidget {
  final String label;
  final String value;

  const _RowLabel({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
