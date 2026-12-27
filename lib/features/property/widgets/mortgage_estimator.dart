import 'package:flutter/material.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/models/building_model.dart';
import '../../../core/utils/financing_math.dart';

/// An estimate of the monthly instalment for a property, built from the bank financing offers the
/// server already returns for the listing — real interest rate, tenure and loan-to-value — so no
/// rate is invented here. The maths is the shared [FinancingMath] helper; the bank still sets the
/// final terms, which the note says. Mirrors the website's estimator.
class MortgageEstimator extends StatefulWidget {
  final double price;
  final List<FinancingOffer> offers;
  const MortgageEstimator({super.key, required this.price, required this.offers});

  @override
  State<MortgageEstimator> createState() => _MortgageEstimatorState();
}

class _MortgageEstimatorState extends State<MortgageEstimator> {
  int _index = 0;
  double? _downPct;
  int? _tenure;

  // An offer is usable for an estimate when it names a rate. A zero rate is valid (interest-free).
  List<FinancingOffer> get _usable => widget.offers.where((o) => o.interestRate != null).toList();

  @override
  Widget build(BuildContext context) {
    final usable = _usable;
    if (widget.price <= 0 || usable.isEmpty) return const SizedBox.shrink();

    final primary = Theme.of(context).colorScheme.primary;
    final offer = usable[_index.clamp(0, usable.length - 1)];
    final rate = offer.interestRate ?? 0;
    final ltv = (offer.loanToValue ?? 0.8).clamp(0.0, 1.0);
    final maxTenure = (offer.maxTenureMonths ?? 240) < 12 ? 12 : (offer.maxTenureMonths ?? 240);
    final maxFinanced = widget.price * ltv;
    final minDownPct = (((widget.price - maxFinanced) / widget.price) * 100).ceil().clamp(0, 100);

    final effDownPct = (_downPct ?? minDownPct.toDouble()).clamp(minDownPct.toDouble(), 100.0);
    final effTenure = (_tenure ?? maxTenure).clamp(12, maxTenure);
    final downPayment = widget.price * effDownPct / 100;
    final financed = (widget.price - downPayment).clamp(0.0, maxFinanced);
    final installment = FinancingMath.monthlyInstallment(financed, rate, effTenure);

    return Container(
      key: const Key('mortgage-estimator'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Mortgage'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: primary)),
          const SizedBox(height: 2),
          Text(tr('Estimate your monthly payment'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
          const SizedBox(height: 12),

          if (usable.length > 1)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < usable.length; i++)
                  ChoiceChip(
                    label: Text(usable[i].productName.isEmpty ? tr('Financing offer') : usable[i].productName),
                    selected: i == _index,
                    onSelected: (_) => setState(() {
                      _index = i;
                      _downPct = null;
                      _tenure = null;
                    }),
                  ),
              ],
            ),
          if (usable.length > 1) const SizedBox(height: 12),

          // Down payment
          _labelRow(tr('Down payment'), '$effDownPct%'.replaceFirst('.0%', '%')),
          if (minDownPct < 100)
            Slider(
              value: effDownPct,
              min: minDownPct.toDouble(),
              max: 100,
              activeColor: primary,
              onChanged: (v) => setState(() => _downPct = v.roundToDouble()),
            )
          else
            const SizedBox(height: 8),
          Text(FinancingMath.formatMoney(downPayment, currency: 'ETB'),
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          const SizedBox(height: 14),

          // Repayment period
          _labelRow(tr('Repayment period'), '${(effTenure / 12).round()} ${tr('years')}'),
          if (maxTenure > 12)
            Slider(
              value: effTenure.toDouble(),
              min: 12,
              max: maxTenure.toDouble(),
              divisions: ((maxTenure - 12) / 12).round().clamp(1, 1000),
              activeColor: primary,
              onChanged: (v) => setState(() => _tenure = (v / 12).round() * 12),
            )
          else
            const SizedBox(height: 8),
          Text('${tr('Interest rate')} ${_trimRate(rate)}%',
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          const SizedBox(height: 16),

          // Result
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Estimated monthly payment'),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: primary)),
                const SizedBox(height: 4),
                Text(FinancingMath.formatMoney(installment, currency: 'ETB'),
                    key: const Key('mortgage-monthly'),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
                const SizedBox(height: 4),
                Text('${tr('Financed amount')} ${FinancingMath.formatMoney(financed, currency: 'ETB')}',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF4B5563))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(tr('This is an estimate. The bank sets the final rate and terms.'),
              style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }

  Widget _labelRow(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
        ],
      );

  static String _trimRate(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}
