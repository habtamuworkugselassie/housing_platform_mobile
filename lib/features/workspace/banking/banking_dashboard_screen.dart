import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/banking_model.dart';
import '../../../core/providers/banking_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../widgets/workspace_widgets.dart';
import 'banking_widgets.dart';
import 'credit_products_screen.dart';
import 'financing_offers_screen.dart';
import 'loan_applications_screen.dart';

/// The bank's home: who it is, how many credit products and offers it has, and the way to each
/// banking screen. Editing the bank's profile and documents stays on the website for now.
class BankingDashboardScreen extends ConsumerStatefulWidget {
  const BankingDashboardScreen({super.key});

  @override
  ConsumerState<BankingDashboardScreen> createState() => _BankingDashboardScreenState();
}

class _BankingDashboardScreenState extends ConsumerState<BankingDashboardScreen> {
  BankProfile? _bank;
  List<CreditProduct> _products = const [];
  List<FinancingOffer> _offers = const [];
  String? _loadError;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _loading = true;
    });
    try {
      final service = ref.read(bankingServiceProvider);
      final bank = await service.myBank();
      final results = await Future.wait([service.creditProducts(bank.id), service.financingOffers(bank.id)]);
      if (mounted) {
        setState(() {
          _bank = bank;
          _products = results[0] as List<CreditProduct>;
          _offers = results[1] as List<FinancingOffer>;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load your bank.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _go(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final bank = _bank;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Banking'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: bank == null
          ? (_loading ? const Center(child: CircularProgressIndicator()) : LoadErrorView(message: _loadError, onRetry: _load))
          : RefreshIndicator(onRefresh: _load, child: _body(bank)),
    );
  }

  Widget _body(BankProfile bank) {
    final active = _offers.where((o) => o.status == 'ACTIVE').length;
    final pending = _offers.where((o) => o.status == 'PENDING_APPROVAL').length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(children: [
          CompanyLogo(name: bank.name, logoUrl: bank.logoUrl, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Text(bank.name, key: const Key('bank-name'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          ),
        ]),
        const SizedBox(height: 12),
        FactRows({
          if (bank.status != null) 'Status': bank.status == 'APPROVED' ? 'Approved' : (bank.status == 'PENDING' ? 'Under review' : bank.status!),
          'Email': bank.email ?? '—',
          'Phone': bank.phone ?? '—',
          if (bank.city != null) 'City': bank.city!,
        }),
        if (_loadError != null) ...[const SizedBox(height: 12), LoadErrorView(message: _loadError, onRetry: _load)],
        const SizedBox(height: 16),
        TileGrid(children: [
          KpiTile(
            key: const Key('kpi-credit-products'),
            label: 'Credit products',
            value: '${_products.length}',
            icon: LucideIcons.landmark,
            onTap: () => _go(CreditProductsScreen(bankId: bank.id)),
          ),
          KpiTile(
            key: const Key('kpi-active-offers'),
            label: 'Active offers',
            value: '$active',
            icon: LucideIcons.percent,
            onTap: () => _go(FinancingOffersScreen(bankId: bank.id)),
          ),
          KpiTile(
            key: const Key('kpi-pending-offers'),
            label: 'Offers waiting for approval',
            value: '$pending',
            icon: LucideIcons.hourglass,
            warn: pending > 0,
            onTap: () => _go(FinancingOffersScreen(bankId: bank.id)),
          ),
        ]),
        const SectionTitle('Manage'),
        AttentionRow(
          key: const Key('bank-go-products'),
          icon: LucideIcons.landmark,
          label: 'Credit products',
          onTap: () => _go(CreditProductsScreen(bankId: bank.id)),
        ),
        AttentionRow(
          key: const Key('bank-go-offers'),
          icon: LucideIcons.percent,
          label: 'Financing offers',
          onTap: () => _go(FinancingOffersScreen(bankId: bank.id)),
        ),
        AttentionRow(
          key: const Key('bank-go-loans'),
          icon: LucideIcons.fileCheck,
          label: 'Loan applications',
          onTap: () => _go(const LoanApplicationsScreen()),
        ),
        const SectionTitle('Recent credit products'),
        if (_products.isEmpty)
          const Text('No credit products yet. Add your first one under Credit products.', style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final p in _products.take(5))
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: workspaceCard(),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                    Text('${creditProductTypeLabel(p.productType)} · ${marketMoneyQty(p.interestRate)}% interest',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  ]),
                ),
                if (p.status != null) BankingStatusChip(p.status!),
              ]),
            ),
      ],
    );
  }
}
