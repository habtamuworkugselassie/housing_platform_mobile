import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/custom_back_button.dart';
import 'reservation_status_screen.dart';
import 'reserve_package_screen.dart';

/// The door for sponsors and exhibitors: reserve a package, or open a reservation already made.
class ReservationEntryScreen extends StatelessWidget {
  const ReservationEntryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const SectionHeader(
            eyebrow: 'Expo 2027',
            title: 'Reserve a stand or package',
            subtitle:
                'Sponsors and exhibitors: choose a package and your booths, get the agreement by email, and pay the deposit or the balance from your phone.',
          ),
          const SizedBox(height: 24),
          PrimaryAction(
            key: const Key('reservation-entry-reserve'),
            label: 'Reserve',
            icon: LucideIcons.award,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReservePackageScreen())),
          ),
          const SizedBox(height: 12),
          SecondaryAction(
            key: const Key('reservation-entry-status'),
            label: 'Check my reservation',
            icon: LucideIcons.search,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReservationStatusScreen())),
          ),
          const SizedBox(height: 16),
          const Text(
            'Already reserved? Your status, the agreement and the payment are under "Check my reservation", with the reference from your confirmation email.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
