import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/legal_links.dart';
import '../widgets/company_choice.dart';

/// A brand-new Google/Apple account picks its workspace role before it starts (the website's
/// `/workspace/onboarding`). A buyer goes straight in; a company role (realtor, banker, supplier)
/// is set on the account and the person finishes registering or joining their company on the
/// website, as the rest of the app does for company setup.
class OnboardingRoleScreen extends ConsumerStatefulWidget {
  const OnboardingRoleScreen({super.key});

  @override
  ConsumerState<OnboardingRoleScreen> createState() => _OnboardingRoleScreenState();
}

class _Role {
  final String value;
  final String label;
  final IconData icon;
  final String desc;
  const _Role(this.value, this.label, this.icon, this.desc);
}

const _roles = <_Role>[
  _Role('BUYER', 'Buyer', LucideIcons.shoppingBag, 'Browse and buy properties, products and services.'),
  _Role('REALTOR', 'Real Estate Agent', LucideIcons.building2, 'List and sell real estate as an agent or a company.'),
  _Role('BANKER', 'Banker', LucideIcons.landmark, 'Offer mortgages and financing to home buyers.'),
  _Role('SUPPLIER', 'Supplier', LucideIcons.truck, 'Sell building materials, services or contracting work.'),
];

class _OnboardingRoleScreenState extends ConsumerState<OnboardingRoleScreen> {
  String _role = '';
  // For a company role: join a company already on the platform, or register a new one.
  String _orgMode = 'existing';
  String? _organizationId;
  bool _busy = false;

  bool get _isCompanyRole => companyRoles.contains(_role);

  void _selectRole(String value) {
    setState(() {
      _role = value;
      _organizationId = null;
    });
  }

  Future<void> _submit() async {
    if (_role.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose how you will use Ethio Build Connect.'), backgroundColor: AppTheme.error),
      );
      return;
    }
    // A buyer is already a buyer after sign-in; nothing to change.
    if (_role == 'BUYER') {
      Navigator.of(context).pop();
      return;
    }
    if (_orgMode == 'existing' && (_organizationId == null || _organizationId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose your company.'), backgroundColor: AppTheme.error),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).chooseRole(_role, organizationId: _orgMode == 'existing' ? _organizationId : null);
      // Joining an existing company is done; a new company is registered on the website, as
      // everywhere else in the app.
      if (_orgMode == 'new') {
        await launchUrl(Uri.parse(LegalPages.webPage('/register-company')), mode: LaunchMode.externalApplication);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ref.read(authProvider.notifier).clearError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.error),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.violet50,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, automaticallyImplyLeading: false),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowPill('Your account'),
              const SizedBox(height: 12),
              Text('How will you use Ethio Build Connect?', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text(
                'Choose your role so we can set up the right workspace. Our team can change this for you later.',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              for (final r in _roles) _roleCard(r),
              if (_isCompanyRole)
                CompanyChoice(
                  role: _role,
                  mode: _orgMode,
                  organizationId: _organizationId,
                  enabled: !_busy,
                  onChanged: (mode, id) => setState(() {
                    _orgMode = mode;
                    _organizationId = id;
                  }),
                ),
              const SizedBox(height: 22),
              ElevatedButton(
                key: const Key('onboarding-continue'),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roleCard(_Role r) {
    final selected = _role == r.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: Key('role-${r.value}'),
        borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
        onTap: _busy ? null : () => _selectRole(r.value),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
            border: Border.all(color: selected ? AppTheme.primaryColor : AppTheme.borderColor, width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.primaryColor : AppTheme.violet100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(r.icon, size: 20, color: selected ? Colors.white : AppTheme.primaryColorDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppTheme.textPrimary)),
                    const SizedBox(height: 2),
                    Text(r.desc, style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary, height: 1.3)),
                  ],
                ),
              ),
              if (selected) const Icon(LucideIcons.circleCheck, size: 20, color: AppTheme.primaryColor),
            ],
          ),
        ),
      ),
    );
  }
}
