import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/directory_categories.dart';
import '../../../core/models/organization_model.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/theme.dart';

/// The company roles: an account with one of these joins or registers a company.
const companyRoles = {'REALTOR', 'BANKER', 'SUPPLIER'};

/// "Your company" for a company role, as on the website's register form and onboarding page: join
/// an approved company already on the platform ([mode] `existing`, with [organizationId]) or
/// register a new one (`new`). The parent holds the choice; this loads the companies the role can
/// join and reports every change through [onChanged].
class CompanyChoice extends ConsumerStatefulWidget {
  final String role;
  final String mode;
  final String? organizationId;
  final bool enabled;
  final void Function(String mode, String? organizationId) onChanged;

  const CompanyChoice({
    super.key,
    required this.role,
    required this.mode,
    required this.organizationId,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  ConsumerState<CompanyChoice> createState() => _CompanyChoiceState();
}

class _CompanyChoiceState extends ConsumerState<CompanyChoice> {
  List<OrganizationModel> _orgs = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.mode == 'existing') _load();
  }

  @override
  void didUpdateWidget(CompanyChoice old) {
    super.didUpdateWidget(old);
    if (old.role != widget.role) {
      _orgs = const [];
      if (widget.mode == 'existing') _load();
    }
  }

  /// The approved companies this role can join (every type whose staff share its portal).
  Future<void> _load() async {
    final role = widget.role;
    final types = companyTypesForRole(role);
    if (types.isEmpty) return;
    setState(() => _loading = true);
    try {
      final service = ref.read(organizationServiceProvider);
      final lists = await Future.wait(types.map((t) async {
        try {
          return await service.getMarketplaceOrganizations(t);
        } catch (_) {
          return const <OrganizationModel>[];
        }
      }));
      final all = lists.expand((l) => l).toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      // The role may have changed while this was loading.
      if (mounted && role == widget.role) setState(() => _orgs = all);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.mode == 'existing';
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.violet100,
        borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your company', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppTheme.textPrimary)),
          const SizedBox(height: 8),
          _modeRow('existing', 'Join a company that is already on Ethio Build Connect'),
          _modeRow('new', 'Register a new company'),
          const SizedBox(height: 8),
          // What joining vs creating means for the account, so the choice is clear before signing up.
          Text(
            existing
                ? 'The company\'s admin approves your request. Until then your access is read-only.'
                : 'You get full access right away and your company is reviewed by an administrator before it appears in the directory.',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 8),
          if (existing)
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Loading companies…', style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary)))
            else if (_orgs.isEmpty)
              const Text('No company of this kind is on the platform yet. Choose "Register a new company".',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary, height: 1.4))
            else
              DropdownButtonFormField<String>(
                key: const Key('org-select'),
                initialValue: widget.organizationId,
                isExpanded: true,
                decoration: InputDecoration(labelText: trn('Company'), border: const OutlineInputBorder(), filled: true, fillColor: AppTheme.surfaceColor),
                items: [
                  for (final o in _orgs) DropdownMenuItem(value: o.id, child: Text(o.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: widget.enabled ? (v) => widget.onChanged('existing', v) : null,
              ),
        ],
      ),
    );
  }

  Widget _modeRow(String value, String label) {
    final selected = widget.mode == value;
    return InkWell(
      key: Key('org-mode-$value'),
      onTap: !widget.enabled
          ? null
          : () {
              widget.onChanged(value, null);
              if (value == 'existing' && _orgs.isEmpty) _load();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                size: 20, color: selected ? AppTheme.primaryColor : AppTheme.textMuted),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5, color: AppTheme.textPrimary))),
          ],
        ),
      ),
    );
  }
}
