import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/reservation_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/reservation_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/phone_number.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/widgets/order_widgets.dart';

/// A reservation's status, found by its reference and the email it was made with: what was
/// reserved, the amounts, the agreement, and paying the deposit or the balance online.
///
/// Opened without a reference it shows the reservation this phone last opened, or asks for one.
/// The checkout opens in the browser; when the app comes back the status is read again.
class ReservationStatusScreen extends ConsumerStatefulWidget {
  final String? reference;
  final String? email;

  /// Opens a page outside the app (checkout, agreement); replaced in tests.
  final Future<bool> Function(Uri url)? openUrl;
  const ReservationStatusScreen({super.key, this.reference, this.email, this.openUrl});

  @override
  ConsumerState<ReservationStatusScreen> createState() => _ReservationStatusScreenState();
}

class _ReservationStatusScreenState extends ConsumerState<ReservationStatusScreen> with WidgetsBindingObserver {
  final _reference = TextEditingController();
  final _email = TextEditingController();

  /// Reading what this phone remembers, before anything is shown.
  bool _checking = true;
  bool _attempted = false;
  bool _loading = false;
  String? _lookupError;

  ReservationStatus? _status;

  /// The email the shown reservation was opened with; it identifies the sponsor on every call.
  String _openedEmail = '';
  String _method = reservationPaymentMethods.keys.first;
  bool _paying = false;
  String? _payError;
  String? _refreshError;
  bool _checkoutOpen = false;

  /// Back from a checkout: say whether the payment has arrived yet.
  bool _returned = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reference.dispose();
    _email.dispose();
    super.dispose();
  }

  /// Back from the provider's checkout in the browser: ask the server what happened.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _checkoutOpen) {
      _checkoutOpen = false;
      _returned = true;
      _refresh(askProvider: true);
    }
  }

  Future<void> _restore() async {
    var reference = widget.reference ?? '';
    var email = widget.email ?? '';
    if (reference.isEmpty || email.isEmpty) {
      final saved = await ref.read(reservationStoreProvider).read();
      if (saved != null) (reference, email) = (saved.reference, saved.email);
    }
    if (!mounted) return;
    _reference.text = reference;
    _email.text = email;
    if (reference.isNotEmpty && email.isNotEmpty) await _find();
    if (mounted) setState(() => _checking = false);
  }

  String? get _referenceError => _reference.text.trim().isEmpty ? 'Enter the reference from your confirmation email.' : null;
  String? get _emailError =>
      _email.text.trim().isNotEmpty && PhoneNumber.isValidEmail(_email.text) ? null : 'Enter the email the reservation was made with.';

  static String _reason(Object e, String fallback) => e is NotFoundException
      ? 'We could not find a reservation for that reference and email.'
      : e is ApiException && e.message.isNotEmpty
          ? e.message
          : fallback;

  /// Opens the reservation typed in the form, and remembers it on this phone.
  Future<void> _find() async {
    setState(() {
      _attempted = true;
      _lookupError = null;
    });
    if (_referenceError != null || _emailError != null) return;
    setState(() => _loading = true);
    final email = _email.text.trim();
    try {
      final status = await ref.read(reservationServiceProvider).status(_reference.text.trim(), email);
      await ref.read(reservationStoreProvider).save(status.reference.isEmpty ? _reference.text.trim() : status.reference, email);
      if (!mounted) return;
      setState(() {
        _status = status;
        _openedEmail = email;
        _returned = false;
        _payError = null;
        _refreshError = null;
      });
    } catch (e) {
      if (mounted) setState(() => _lookupError = _reason(e, 'Could not load the reservation. Check your connection and try again.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Reads the shown reservation again; a failure leaves what is shown and says so.
  Future<void> _refresh({bool askProvider = false}) async {
    final shown = _status;
    if (shown == null) return;
    setState(() {
      _loading = true;
      _refreshError = null;
    });
    try {
      final status = await ref.read(reservationServiceProvider).status(shown.reference, _openedEmail, refresh: askProvider);
      if (mounted) setState(() => _status = status);
    } catch (e) {
      if (mounted) setState(() => _refreshError = _reason(e, 'Could not refresh. Pull down to try again.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _open(Uri url) => (widget.openUrl ?? (Uri u) => launchUrl(u, mode: LaunchMode.externalApplication))(url);

  /// Opens a checkout page in the browser; the status is refreshed when the app comes back.
  Future<void> _openCheckout(String url) async {
    _checkoutOpen = true;
    if (!await _open(Uri.parse(url))) {
      _checkoutOpen = false;
      throw const ApiException('Could not open the payment page.');
    }
  }

  Future<void> _pay(Future<String?> Function() checkoutUrl) async {
    setState(() {
      _paying = true;
      _payError = null;
    });
    try {
      final url = await checkoutUrl();
      if (url == null) throw const ApiException('Online payment is not available for this reservation right now.');
      await _openCheckout(url);
    } catch (e) {
      _checkoutOpen = false;
      if (mounted) setState(() => _payError = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not start the payment.');
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _startCheckout(String purpose) =>
      _pay(() => ref.read(reservationServiceProvider).checkout(_status!.reference, _openedEmail, purpose: purpose, method: _method));

  Future<void> _openAgreement(String lang) async {
    setState(() => _refreshError = null);
    var opened = false;
    try {
      opened = await _open(Uri.parse(reservationAgreementUrl(_status!.reference, _openedEmail, lang: lang)));
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) setState(() => _refreshError = 'Could not open the agreement.');
  }

  void _another() => setState(() {
        _status = null;
        _attempted = false;
        _lookupError = null;
        _reference.clear();
      });

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          if (s != null)
            IconButton(
              key: const Key('reservation-refresh'),
              tooltip: trn('Refresh'),
              onPressed: _loading ? null : () => _refresh(askProvider: true),
              icon: const Icon(LucideIcons.refreshCw, size: 20),
            ),
        ],
      ),
      body: _checking
          ? const Center(child: CircularProgressIndicator())
          : s == null
              ? ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: _lookupView())
              : RefreshIndicator(
                  onRefresh: () => _refresh(askProvider: true),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    children: _statusView(s),
                  ),
                ),
    );
  }

  List<Widget> _lookupView() => [
        const SectionHeader(
          eyebrow: 'Expo 2027',
          title: 'Check my reservation',
          subtitle: 'Enter the reference from your confirmation email and the email address the reservation was made with.',
        ),
        const SizedBox(height: 20),
        TextField(
          key: const Key('reservation-reference'),
          controller: _reference,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          decoration: orderField('Reservation reference', error: _attempted ? _referenceError : null),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('reservation-email'),
          controller: _email,
          autocorrect: false,
          keyboardType: TextInputType.emailAddress,
          decoration: orderField('Email', error: _attempted ? _emailError : null),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        if (_lookupError != null)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: InlineError(_lookupError!, key: const Key('reservation-lookup-error'))),
        PrimaryAction(key: const Key('reservation-find'), label: 'Show my reservation', loading: _loading, onPressed: _loading ? null : _find),
      ];

  static String _date(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  (Color, Color) _statusColours(String status) => switch (status) {
        'PAID' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
        'DEPOSIT_PAID' || 'SIGNED' => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
        'CANCELLED' => (const Color(0xFFE5E7EB), const Color(0xFF374151)),
        _ => (AppTheme.violet100, AppTheme.primaryColorDark),
      };

  Widget _banner(String text, {required bool good, Key? key}) => Container(
        key: key,
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: good ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(12)),
        child: Text(text,
            textAlign: TextAlign.center,
            style: TextStyle(color: good ? const Color(0xFF047857) : const Color(0xFF92400E), fontWeight: FontWeight.w700, fontSize: 13)),
      );

  List<Widget> _statusView(ReservationStatus s) {
    final (chipBg, chipFg) = _statusColours(s.status);
    final justPaid = s.status == 'DEPOSIT_PAID' || s.status == 'PAID';
    const small = TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4);
    return [
      const SectionHeader(eyebrow: 'Expo 2027', title: 'Your reservation'),
      const SizedBox(height: 16),
      if (_loading) const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator(minHeight: 3)),
      if (_refreshError != null)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: InlineError(_refreshError!, key: const Key('reservation-error'))),
      if (_returned && !_loading)
        _banner(
          justPaid ? 'Payment received. Thank you!' : 'We are waiting for the payment provider to confirm. Refresh in a moment.',
          good: justPaid,
          key: const Key('reservation-return-banner'),
        ),
      Container(
        key: const Key('reservation-status'),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: SelectableText(s.reference,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: AppTheme.primaryColorDark)),
                ),
                TagChip(s.statusLabel, key: const Key('reservation-status-chip'), background: chipBg, foreground: chipFg),
              ],
            ),
            const SizedBox(height: 6),
            Text(s.packageName, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            const SizedBox(height: 2),
            Text([s.company, s.contactName].where((v) => v.isNotEmpty).join(' · '), style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
            if (s.boothCodes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('${s.boothCodes.length == 1 ? 'Booth' : 'Booths'} ${s.boothCodes.join(', ')}',
                  style: const TextStyle(color: AppTheme.primaryColorDark, fontWeight: FontWeight.w700)),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      FactRows({
        'Package price': reservationMoney(s.amount, s.currency),
        'Paid': reservationMoney(s.amountPaid, s.currency),
        'Outstanding': reservationMoney(s.outstanding, s.currency),
        if (s.paymentDueAt != null && s.outstanding > 0) 'Payment due': _date(s.paymentDueAt!),
      }),
      if (s.overdue && s.paymentDueAt != null && s.outstanding > 0)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: InlineError('Payment was due on ${_date(s.paymentDueAt!)}. Your place is confirmed as soon as it reaches us.'),
        ),
      if (s.checkoutAvailable)
        ..._payBox(s)
      else if (s.paidInFull)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _banner('Paid in full. Your place is confirmed; see you in {{expo_month}}.', good: true),
        ),
      if (s.payments.isNotEmpty) ...[
        const SectionTitle('Online payments'),
        for (final p in s.payments)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${p.purposeLabel} · ${reservationMoney(p.amount, p.currency)}',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary, fontSize: 13)),
                      Text([p.txRef, if (p.paidAt != null) _date(p.paidAt!)].join(' · '), style: small),
                    ],
                  ),
                ),
                if (p.resumable)
                  TextButton(
                    key: Key('reservation-resume-${p.txRef}'),
                    onPressed: _paying ? null : () => _pay(() async => p.checkoutUrl),
                    child: const Text('Resume'),
                  ),
                TagChip(
                  p.statusLabel,
                  background: p.status == 'PAID'
                      ? const Color(0xFFD1FAE5)
                      : p.status == 'FAILED'
                          ? const Color(0xFFFEE2E2)
                          : const Color(0xFFFEF3C7),
                  foreground: p.status == 'PAID'
                      ? const Color(0xFF047857)
                      : p.status == 'FAILED'
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF92400E),
                ),
              ],
            ),
          ),
      ],
      if (s.bankAccounts.isNotEmpty) ...[
        SectionTitle(s.payee.isEmpty ? 'Pay by bank transfer' : 'Pay to ${s.payee}'),
        FactRows({for (final a in s.bankAccounts) a.bank: a.number}),
        const SizedBox(height: 8),
        const Text('Any one of these accounts. Put your reference in the transfer note. All prices exclude VAT.', style: small),
      ],
      const SectionTitle('Participation agreement'),
      const Text('Filled in with your details and booths. Download, sign and reply to the confirmation email with the signed copy.', style: small),
      const SizedBox(height: 10),
      SecondaryAction(
        key: const Key('reservation-agreement-en'),
        label: 'Download agreement (English)',
        icon: LucideIcons.fileDown,
        onPressed: () => _openAgreement('en'),
      ),
      const SizedBox(height: 8),
      SecondaryAction(
        key: const Key('reservation-agreement-am'),
        label: 'Download agreement (Amharic)',
        icon: LucideIcons.fileDown,
        onPressed: () => _openAgreement('am'),
      ),
      const SizedBox(height: 16),
      Center(
        child: TextButton(key: const Key('reservation-another'), onPressed: _another, child: const Text('Check another reservation')),
      ),
    ];
  }

  List<Widget> _payBox(ReservationStatus s) {
    const small = TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4);
    final methods = reservationPaymentMethods.keys.toList();
    return [
      SectionTitle(s.depositPaid
          ? 'Balance due: ${reservationMoney(s.outstanding, s.currency)}'
          : 'Lock your booths now with a ${reservationMoney(s.depositAmount, s.currency)} deposit'),
      Text(
        s.depositPaid
            ? 'Pay the balance online or by bank transfer to one of the accounts below.'
            : 'Pay the deposit online with telebirr, CBE Birr, M-Pesa, Awash Birr or a card. Your booth hold then no longer expires; the balance is due within 10 working days of signing.',
        style: small,
      ),
      if (s.outstanding > s.onlineMax && s.onlineMax > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Online payments are limited to ${reservationMoney(s.onlineMax, s.currency)} per transaction. Pay in instalments here, or transfer the rest to a bank account below.',
            key: const Key('reservation-online-cap'),
            style: const TextStyle(color: AppTheme.goldText, fontSize: 12, fontWeight: FontWeight.w600, height: 1.4),
          ),
        ),
      const SizedBox(height: 12),
      const Text('Pay with', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
      const SizedBox(height: 8),
      PillChoices<String>(
        values: methods,
        selected: _method,
        label: (m) => reservationPaymentMethods[m]!,
        onSelected: (m) => setState(() => _method = m),
        padding: EdgeInsets.zero,
      ),
      const SizedBox(height: 12),
      if (_payError != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: InlineError(_payError!, key: const Key('reservation-pay-error'))),
      if (!s.depositPaid) ...[
        PrimaryAction(
          key: const Key('reservation-pay-deposit'),
          label: 'Pay deposit · ${reservationMoney(s.depositAmount, s.currency)}',
          loading: _paying,
          onPressed: _paying ? null : () => _startCheckout('DEPOSIT'),
        ),
        const SizedBox(height: 8),
        SecondaryAction(
          key: const Key('reservation-pay-balance'),
          label: 'Pay ${reservationMoney(s.nextOnlineAmount, s.currency)}',
          onPressed: _paying ? null : () => _startCheckout('BALANCE'),
        ),
      ] else
        PrimaryAction(
          key: const Key('reservation-pay-balance'),
          label: 'Pay ${reservationMoney(s.nextOnlineAmount, s.currency)}',
          loading: _paying,
          onPressed: _paying ? null : () => _startCheckout('BALANCE'),
        ),
      const SizedBox(height: 8),
      const Text('Payments are processed by Chapa and open in your browser. All prices exclude VAT.', style: small),
    ];
  }
}
