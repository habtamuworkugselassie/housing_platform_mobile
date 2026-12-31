import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/banking_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/banking_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'banking_widgets.dart';

/// The bank's credit products: list, add, edit and delete.
class CreditProductsScreen extends ConsumerStatefulWidget {
  final String bankId;
  const CreditProductsScreen({super.key, required this.bankId});

  @override
  ConsumerState<CreditProductsScreen> createState() => _CreditProductsScreenState();
}

class _CreditProductsScreenState extends ConsumerState<CreditProductsScreen> {
  List<CreditProduct>? _rows;
  String? _loadError;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final rows = await ref.read(bankingServiceProvider).creditProducts(widget.bankId);
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the credit products.'));
    }
  }

  Future<void> _open([CreditProduct? product]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CreditProductFormScreen(bankId: widget.bankId, product: product)),
    );
    if (saved == true && mounted) {
      setState(() => _notice = product == null ? 'Credit product added.' : 'Credit product saved.');
      _load();
    }
  }

  Future<void> _delete(CreditProduct p) async {
    final done = await showActionSheet<bool>(
      context,
      title: 'Delete "${p.name}"?',
      help: 'Buyers can no longer apply for it. This cannot be undone.',
      submitLabel: 'Delete the product',
      danger: true,
      fallbackError: 'Could not delete the credit product.',
      submit: (_) async {
        await ref.read(bankingServiceProvider).deleteCreditProduct(widget.bankId, p.id);
        return true;
      },
    );
    if (done == true && mounted) {
      setState(() {
        _rows = [for (final r in _rows ?? const <CreditProduct>[]) if (r.id != p.id) r];
        _notice = 'Credit product deleted.';
      });
    }
  }

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Credit products'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      floatingActionButton: rows == null || _readOnly
          ? null
          : FloatingActionButton.extended(
              key: const Key('credit-product-add'),
              onPressed: () => _open(),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Add a product'),
            ),
      body: _loadError != null && rows == null
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : rows == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 12)],
                      // The rows stay when they cannot be read again; the reader is told they may be out of date.
                      if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                      if (rows.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 80),
                          child: EmptyView(icon: LucideIcons.landmark, message: 'No credit products yet. Add your first one.'),
                        )
                      else
                        for (final p in rows) _row(p),
                    ],
                  ),
                ),
    );
  }

  Widget _row(CreditProduct p) {
    return Container(
      key: Key('credit-product-${p.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
            if (p.status != null) ...[const SizedBox(width: 8), BankingStatusChip(p.status!)],
          ]),
          if (p.description != null) ...[
            const SizedBox(height: 4),
            Text(p.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
          ],
          const SizedBox(height: 10),
          FactRows({
            'Type': creditProductTypeLabel(p.productType),
            'Interest rate': '${marketMoneyQty(p.interestRate)}%',
            'Loan amount': '${orderMoney(p.minLoanAmount, p.currency)} – ${orderMoney(p.maxLoanAmount, p.currency)}',
            'Tenure': '${p.minTenureMonths} – ${p.maxTenureMonths} months',
          }),
          if (!_readOnly) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: SecondaryAction(key: Key('credit-product-edit-${p.id}'), label: 'Edit', icon: LucideIcons.pencil, onPressed: () => _open(p))),
              const SizedBox(width: 10),
              Expanded(
                  child: SecondaryAction(
                      key: Key('credit-product-delete-${p.id}'), label: 'Delete', icon: LucideIcons.trash2, danger: true, onPressed: () => _delete(p))),
            ]),
          ],
        ],
      ),
    );
  }
}

/// Adds or edits a credit product, with the website's fields and defaults. Returns true when saved.
class CreditProductFormScreen extends ConsumerStatefulWidget {
  final String bankId;
  final CreditProduct? product;
  const CreditProductFormScreen({super.key, required this.bankId, this.product});

  @override
  ConsumerState<CreditProductFormScreen> createState() => _CreditProductFormScreenState();
}

class _CreditProductFormScreenState extends ConsumerState<CreditProductFormScreen> {
  late final CreditProduct? _p = widget.product;
  late final _name = TextEditingController(text: _p?.name ?? '');
  late final _description = TextEditingController(text: _p?.description ?? '');
  late final _rate = TextEditingController(text: _p == null ? '' : marketMoneyQty(_p!.interestRate));
  late final _minTenure = TextEditingController(text: '${_p?.minTenureMonths ?? 12}');
  late final _maxTenure = TextEditingController(text: '${_p?.maxTenureMonths ?? 360}');
  late final _ltv = TextEditingController(text: marketMoneyQty(_p?.maxLoanToValueRatio ?? 0.8));
  late final _minAmount = TextEditingController(text: _p == null ? '' : marketMoneyQty(_p!.minLoanAmount));
  late final _maxAmount = TextEditingController(text: _p == null ? '' : marketMoneyQty(_p!.maxLoanAmount));
  late final _fee = TextEditingController(text: _p?.processingFee == null ? '' : marketMoneyQty(_p!.processingFee!));
  late final _penalty = TextEditingController(text: _p?.prepaymentPenalty == null ? '' : marketMoneyQty(_p!.prepaymentPenalty!));
  late final _criteria = TextEditingController(text: _p?.eligibilityCriteria ?? '');
  late String _type = _p?.productType ?? 'HOME_PURCHASE';
  late String _currency = _p?.currency ?? 'ETB';
  final Map<String, String?> _errors = {};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _description, _rate, _minTenure, _maxTenure, _ltv, _minAmount, _maxAmount, _fee, _penalty, _criteria]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final rate = parseAmount(_rate.text);
    final minT = parseWhole(_minTenure.text);
    final maxT = parseWhole(_maxTenure.text);
    final ltv = parseAmount(_ltv.text);
    final minA = parseAmount(_minAmount.text);
    final maxA = parseAmount(_maxAmount.text);
    final fee = _fee.text.trim().isEmpty ? 0.0 : parseAmount(_fee.text);
    final penalty = _penalty.text.trim().isEmpty ? 0.0 : parseAmount(_penalty.text);
    setState(() {
      _errors
        ..clear()
        ..['name'] = _name.text.trim().isEmpty ? 'Enter a name.' : null
        ..['rate'] = rate == null || rate < 0 || rate > 100 ? 'Enter a rate from 0 to 100.' : null
        ..['minTenure'] = minT == null || minT < 1 ? 'At least 1 month.' : null
        ..['maxTenure'] = maxT == null || maxT < 1
            ? 'At least 1 month.'
            : (minT != null && maxT < minT ? 'Not below the minimum.' : null)
        ..['ltv'] = ltv == null || ltv < 0 || ltv > 1 ? 'Enter a ratio from 0 to 1, e.g. 0.8.' : null
        ..['minAmount'] = minA == null || minA < 0 ? 'Enter an amount.' : null
        ..['maxAmount'] = maxA == null || maxA <= 0
            ? 'Enter an amount above 0.'
            : (minA != null && maxA < minA ? 'Not below the minimum.' : null)
        ..['fee'] = fee == null || fee < 0 ? 'Enter 0 or more.' : null
        ..['penalty'] = penalty == null || penalty < 0 ? 'Enter 0 or more.' : null;
      _errors.removeWhere((_, v) => v == null);
      _error = _errors.isEmpty ? null : 'Please check the fields marked in red.';
    });
    if (_errors.isNotEmpty) return;
    final body = CreditProductRequest(
      name: _name.text.trim(),
      description: _description.text.trim(),
      productType: _type,
      interestRate: rate!,
      minTenureMonths: minT!,
      maxTenureMonths: maxT!,
      maxLoanToValueRatio: ltv!,
      minLoanAmount: minA!,
      maxLoanAmount: maxA!,
      currency: _currency,
      processingFee: fee!,
      prepaymentPenalty: penalty!,
      eligibilityCriteria: _criteria.text.trim(),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final service = ref.read(bankingServiceProvider);
      if (_p == null) {
        await service.createCreditProduct(widget.bankId, body);
      } else {
        await service.updateCreditProduct(widget.bankId, _p!.id, body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the credit product. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String key, TextEditingController c, String label, {bool number = false, bool decimal = true, String? suffix, int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('cp-$key'),
        controller: c,
        enabled: !_saving,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 2,
        keyboardType: number ? TextInputType.numberWithOptions(decimal: decimal) : null,
        decoration: orderField(label, error: _errors[key], suffix: suffix),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(_p == null ? 'New credit product' : 'Edit credit product'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _field('name', _name, 'Product name *'),
          _field('description', _description, 'Description', lines: 2),
          DropdownButtonFormField<String>(
            key: const Key('cp-type'),
            initialValue: _type,
            isExpanded: true,
            decoration: orderField('Product type *'),
            items: [for (final t in creditProductTypes) DropdownMenuItem(value: t, child: Text(creditProductTypeLabel(t)))],
            onChanged: _saving ? null : (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: 12),
          _field('rate', _rate, 'Interest rate *', number: true, suffix: '%'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _field('minTenure', _minTenure, 'Min tenure *', number: true, decimal: false, suffix: 'months')),
            const SizedBox(width: 10),
            Expanded(child: _field('maxTenure', _maxTenure, 'Max tenure *', number: true, decimal: false, suffix: 'months')),
          ]),
          _field('ltv', _ltv, 'Max loan-to-value ratio (0 to 1) *', number: true),
          const SectionTitle('Loan amount'),
          DropdownButtonFormField<String>(
            key: const Key('cp-currency'),
            initialValue: _currency,
            decoration: orderField('Currency'),
            items: const [DropdownMenuItem(value: 'ETB', child: Text('ETB')), DropdownMenuItem(value: 'USD', child: Text('USD'))],
            onChanged: _saving ? null : (v) => setState(() => _currency = v ?? _currency),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _field('minAmount', _minAmount, 'Minimum *', number: true)),
            const SizedBox(width: 10),
            Expanded(child: _field('maxAmount', _maxAmount, 'Maximum *', number: true)),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _field('fee', _fee, 'Processing fee', number: true)),
            const SizedBox(width: 10),
            Expanded(child: _field('penalty', _penalty, 'Prepayment penalty', number: true)),
          ]),
          _field('criteria', _criteria, 'Eligibility criteria', lines: 3),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
          BottomActionBar(children: [
            PrimaryAction(key: const Key('cp-save'), label: _p == null ? 'Add the product' : 'Save', loading: _saving, onPressed: readOnly ? null : _save),
          ]),
        ],
      ),
    );
  }
}
