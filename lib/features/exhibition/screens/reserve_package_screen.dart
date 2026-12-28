import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/reservation_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/reservation_provider.dart';
import '../../../core/services/reservation_service.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/phone_number.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/brand.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/booth_picker.dart';
import 'reservation_status_screen.dart';

/// Reserve a sponsorship package: choose the package, pick its booths, say who the agreement is
/// made out to. An email that already has an open reservation loads it, and the form then
/// updates that reservation instead of creating a second one, as on the website.
class ReservePackageScreen extends ConsumerStatefulWidget {
  const ReservePackageScreen({super.key});

  @override
  ConsumerState<ReservePackageScreen> createState() => _ReservePackageScreenState();
}

class _ReservePackageScreenState extends ConsumerState<ReservePackageScreen> {
  final _company = TextEditingController();
  final _contact = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _tin = TextEditingController();
  final _boothPreference = TextEditingController();
  final _message = TextEditingController();

  List<SponsorshipPackage>? _packages;
  bool _loadFailed = false;
  BoothMapData? _map;
  bool _mapFailed = false;

  SponsorshipPackage? _selected;
  List<String> _booths = [];

  /// Booths of the reservation on file that the chosen package can no longer carry.
  List<String> _dropped = [];
  String? _boothNote;

  /// The reservation this email already holds: the form edits it.
  OpenReservation? _open;

  /// The reservation the server found for the organization when reserving (409).
  ExistingReservation? _conflict;

  Timer? _lookupTimer;
  String _lastLookup = '';
  bool _attempted = false;
  bool _busy = false;
  String? _error;
  ReservationConfirmation? _confirmation;

  ReservationService get _service => ref.read(reservationServiceProvider);

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    if (user != null) {
      _contact.text = user.fullName;
      _email.text = user.email;
      _phone.text = user.phoneNumber ?? '';
    }
    _loadPackages();
    _loadMap();
    _lookup(_email.text);
  }

  @override
  void dispose() {
    _lookupTimer?.cancel();
    for (final c in [_company, _contact, _email, _phone, _tin, _boothPreference, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPackages() async {
    setState(() => _loadFailed = false);
    try {
      final list = await _service.packages();
      if (!mounted) return;
      setState(() {
        _packages = list;
        _matchOpenPackage();
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _loadMap() async {
    setState(() => _mapFailed = false);
    try {
      final map = await _service.boothMap();
      if (!mounted) return;
      setState(() {
        _map = map;
        _applyOwnBooths();
      });
    } catch (_) {
      if (mounted) setState(() => _mapFailed = true);
    }
  }

  bool get _updating => _open != null && _open!.editable;
  bool get _locked => _open != null && !_open!.editable;

  bool get _emailValid => _email.text.trim().isNotEmpty && PhoneNumber.isValidEmail(_email.text);
  String? get _companyError => _company.text.trim().isEmpty ? 'Please enter your company.' : null;
  String? get _contactError => _contact.text.trim().isEmpty ? 'Please enter the contact person.' : null;
  String? get _emailError => _emailValid ? null : 'Please enter a valid email address.';

  /// As soon as the contact email is known, look for the reservation it already has.
  void _onEmailChanged(String value) {
    _lookupTimer?.cancel();
    _lookupTimer = Timer(const Duration(milliseconds: 400), () => _lookup(value));
  }

  Future<void> _lookup(String value) async {
    final email = value.trim().toLowerCase();
    if (email.isEmpty || !PhoneNumber.isValidEmail(email) || email == _lastLookup) return;
    _lastLookup = email;
    try {
      final found = await _service.openReservation(email);
      if (!mounted || found == null || found.reference == _open?.reference) return;
      setState(() => _loadOpen(found));
    } catch (_) {
      // The lookup is a convenience; reserving still reports a reservation on file.
      _lastLookup = '';
    }
  }

  /// Switches to the reservation on file: its package, its booths and its details.
  void _loadOpen(OpenReservation found) {
    _open = found;
    _conflict = null;
    _error = null;
    void fill(TextEditingController c, String? v) {
      if (v != null && v.isNotEmpty) c.text = v;
    }

    fill(_company, found.company);
    fill(_contact, found.contactName);
    fill(_email, found.email);
    fill(_phone, found.phone);
    fill(_tin, found.tin);
    fill(_boothPreference, found.boothPreference);
    fill(_message, found.message);
    _lastLookup = _email.text.trim().toLowerCase();
    _matchOpenPackage();
    _applyOwnBooths();
  }

  void _matchOpenPackage() {
    final match = _packages?.where((p) => p.id == _open?.sponsorshipId).firstOrNull;
    if (match != null) _selected = match;
  }

  /// Starts the pick from the booths the reservation on file holds, keeping those the chosen
  /// package can still carry.
  void _applyOwnBooths() {
    final own = _open?.boothCodes ?? const <String>[];
    final pkg = _selected;
    final map = _map;
    _booths = [];
    _dropped = [];
    _boothNote = null;
    if (own.isEmpty || pkg == null || map == null) return;
    var worth = 0.0;
    for (final code in own) {
      final booth = map.booths.where((b) => b.code == code).firstOrNull;
      final fits = booth != null &&
          pkg.boothTypes.contains(booth.boothType) &&
          _booths.length < pkg.boothsIncluded &&
          !(pkg.basePrice > 0 && worth + booth.priceEtb > pkg.basePrice);
      if (fits) {
        _booths.add(code);
        worth += booth.priceEtb;
      } else {
        _dropped.add(code);
      }
    }
  }

  void _choose(SponsorshipPackage p) {
    if (_selected?.id == p.id) return;
    setState(() {
      _selected = p;
      _error = null;
      _applyOwnBooths();
    });
  }

  ReserveRequest _request() => ReserveRequest(
        sponsorshipId: _selected!.id,
        organizationId: _open?.organizationId,
        company: _company.text,
        contactName: _contact.text,
        email: _email.text,
        phone: _phone.text,
        tin: _tin.text,
        boothPreference: _boothPreference.text,
        message: _message.text,
        boothCodes: _booths,
      );

  static String _reason(Object e, String fallback) => e is ApiException && e.message.isNotEmpty ? e.message : fallback;

  Future<void> _done(ReservationConfirmation c, String fallbackEmail) async {
    await ref.read(reservationStoreProvider).save(c.reference, c.email.isNotEmpty ? c.email : fallbackEmail);
    if (mounted) setState(() => _confirmation = c);
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _error = null;
      _conflict = null;
    });
    if (_selected == null) {
      setState(() => _error = 'Please choose a package first.');
      return;
    }
    if (_companyError != null || _contactError != null || _emailError != null) return;
    setState(() => _busy = true);
    try {
      final open = _open;
      if (open != null && open.editable) {
        final email = open.email.isNotEmpty ? open.email : _email.text.trim();
        await _done(await _service.updateOwn(open.reference, email, _request()), email);
      } else {
        await _done(await _service.reserve(_request()), _email.text.trim());
      }
    } on ExistingReservationException catch (e) {
      // One organization, one reservation: offer to update the one on file instead.
      if (mounted) setState(() => _conflict = e.existing);
    } catch (e) {
      if (mounted) setState(() => _error = _reason(e, 'Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Applies this form to the reservation the organization already holds.
  Future<void> _updateConflict() async {
    final x = _conflict;
    if (x == null || _selected == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = x.email ?? _email.text.trim();
      await _done(await _service.updateOwn(x.reference, email, _request()), email);
    } catch (e) {
      if (mounted) setState(() => _error = _reason(e, 'Something went wrong. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openStatus(String reference, String email) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ReservationStatusScreen(reference: reference, email: email)));
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> children;
    if (_confirmation != null) {
      children = _confirmedView(_confirmation!);
    } else if (_packages != null) {
      children = _formView(_packages!);
    } else {
      children = const [];
    }
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadFailed
          ? LoadErrorView(message: 'Could not load the packages. Check your connection and try again.', onRetry: _loadPackages)
          : _packages == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: children),
    );
  }

  List<Widget> _formView(List<SponsorshipPackage> packages) {
    final pkg = _selected;
    return [
      const SectionHeader(
        eyebrow: 'Expo 2027',
        title: 'Reserve a stand or package',
        subtitle:
            'Choose a package and tell us who to make the agreement out to. Places are allocated first come, first served; your place is confirmed once payment is received.',
      ),
      const SectionTitle('Choose a package'),
      if (packages.isEmpty)
        const EmptyView(icon: LucideIcons.package, message: 'No package is open for reservation right now.'),
      for (final p in packages)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ChoiceCard(
            key: Key('pkg-${p.id}'),
            icon: LucideIcons.award,
            title: p.name,
            subtitle: '${p.summary} · excl. VAT',
            selected: pkg?.id == p.id,
            onTap: () => _choose(p),
          ),
        ),
      if (pkg != null && pkg.boothsIncluded > 0)
        ..._boothSection(pkg)
      else if (packages.any((p) => p.boothsIncluded > 0)) ...[
        const SectionTitle('Pick your booths'),
        const Text(
          'Choose a package with booths above, then pick your stands on the hall plan here.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4),
        ),
      ],
      const SectionTitle('Who is the agreement for?'),
      TextField(
        key: const Key('reserve-company'),
        controller: _company,
        maxLength: 200,
        textCapitalization: TextCapitalization.words,
        decoration: orderField('Company or organization', error: _attempted ? _companyError : null).copyWith(counterText: trn('')),
        onChanged: (_) => setState(() => _conflict = null),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('reserve-contact'),
        controller: _contact,
        maxLength: 200,
        textCapitalization: TextCapitalization.words,
        decoration: orderField('Contact person', error: _attempted ? _contactError : null).copyWith(counterText: trn('')),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      TextField(
        key: const Key('reserve-email'),
        controller: _email,
        maxLength: 255,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        decoration: orderField('Email', error: _attempted ? _emailError : null).copyWith(counterText: trn('')),
        onChanged: (v) {
          setState(() => _conflict = null);
          _onEmailChanged(v);
        },
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _phone,
        maxLength: 50,
        keyboardType: TextInputType.phone,
        decoration: orderField('Phone (optional)').copyWith(counterText: trn(''), hintText: trn('+251 9…')),
      ),
      const SizedBox(height: 12),
      TextField(controller: _tin, maxLength: 40, decoration: orderField('TIN (optional)').copyWith(counterText: trn(''))),
      const SizedBox(height: 12),
      TextField(
        controller: _boothPreference,
        maxLength: 200,
        decoration: orderField('Booth preference (optional)').copyWith(counterText: trn(''), hintText: trn('e.g. near the main stage, corner booth')),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _message,
        minLines: 2,
        maxLines: 4,
        maxLength: 4000,
        decoration: orderField('Anything we should know? (optional)').copyWith(counterText: trn('')),
      ),
      const SizedBox(height: 16),
      if (_updating)
        _notice(
          key: const Key('reserve-updating'),
          title: 'We loaded your reservation ${_open!.reference}.',
          body: 'Change the package, booths or details and press Update; the agreement is re-sent with the new details.',
          actions: [
            SecondaryAction(
              key: const Key('reserve-open-own'),
              label: 'Open my reservation',
              onPressed: () => _openStatus(_open!.reference, _open!.email),
            ),
          ],
        )
      else if (_locked)
        _notice(
          key: const Key('reserve-locked'),
          title:
              'Reservation ${_open!.reference} is already ${reservationStatusLabel(_open!.status).toLowerCase()}; changes now go through the team.',
          actions: [
            SecondaryAction(label: 'Open my reservation', onPressed: () => _openStatus(_open!.reference, _open!.email)),
          ],
        ),
      if (_conflict != null)
        _notice(
          key: const Key('reserve-existing'),
          title: 'Your organization already has reservation ${_conflict!.reference}.',
          body:
              'Package: ${_conflict!.packageName ?? ''} · Booths: ${_conflict!.boothCodes.isEmpty ? 'none yet' : _conflict!.boothCodes.join(', ')}. '
              'One organization holds one reservation; update it with the details above instead of creating a second one.',
          actions: [
            PrimaryAction(
              key: const Key('reserve-update-existing'),
              label: 'Update it to ${pkg?.name ?? 'this package'}',
              loading: _busy,
              onPressed: _busy ? null : _updateConflict,
            ),
            SecondaryAction(
              key: const Key('reserve-open-existing'),
              label: 'Open my reservation',
              onPressed: () => _openStatus(_conflict!.reference, _conflict!.email ?? _email.text.trim()),
            ),
          ],
        ),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: InlineError(_error!, key: const Key('reserve-error'))),
      if (_conflict == null)
        PrimaryAction(
          key: const Key('reserve-submit'),
          label: _updating ? 'Update my reservation' : 'Reserve and email me the agreement',
          loading: _busy,
          onPressed: _busy || _locked ? null : _submit,
        ),
      const SizedBox(height: 12),
      const Text(
        'No payment is taken on this page. Full payment is due within 10 working days of signing the agreement. All prices exclude VAT.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4),
      ),
    ];
  }

  List<Widget> _boothSection(SponsorshipPackage pkg) {
    final map = _map;
    final n = pkg.boothsIncluded;
    const small = TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4);
    return [
      SectionTitle('Pick up to $n ${n == 1 ? 'booth' : 'booths'}'),
      const Text('Optional; we confirm the final position with you.', style: small),
      if (map == null && _mapFailed)
        Row(
          children: [
            const Expanded(child: Text('The hall plan could not be loaded. You can still reserve without picking a booth.', style: small)),
            TextButton(onPressed: _loadMap, child: const Text('Retry')),
          ],
        )
      else if (map == null)
        const Padding(padding: EdgeInsets.only(top: 6), child: Text('Loading the hall plan…', style: small))
      else ...[
        Text(
          '${map.availableCount} of ${map.totalCount} booths still available. '
          'This package can take: ${pkg.boothTypes.map((t) => boothTypeLabels[t] ?? t).join(', ')}.',
          style: small,
        ),
        BoothPicker(
          booths: map.booths,
          selected: _booths,
          maxSelect: n,
          allowedTypes: pkg.boothTypes,
          budget: pkg.basePrice,
          own: _open?.boothCodes ?? const [],
          onChanged: (codes) => setState(() {
            _booths = codes;
            _boothNote = null;
          }),
          onRefused: (reason) => setState(() => _boothNote = reason),
        ),
        if (_boothNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_boothNote!, key: const Key('booth-note'), style: const TextStyle(color: AppTheme.goldText, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        if (_dropped.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              '${_dropped.join(', ')} no longer fit the ${pkg.name} package and were unpicked; choose again.',
              key: const Key('booth-dropped'),
              style: const TextStyle(color: AppTheme.goldText, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        if (_booths.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Picked: ${_booths.join(', ')}',
              key: const Key('booth-picked'), style: const TextStyle(color: AppTheme.primaryColorDark, fontWeight: FontWeight.w700)),
          Text('Booths worth ${reservationMoney(boothsWorth(map.booths, _booths))} of the ${reservationMoney(pkg.basePrice)} package.', style: small),
        ],
      ],
    ];
  }

  Widget _notice({required Key key, required String title, String? body, required List<Widget> actions}) => Container(
        key: key,
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.violet50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.violet100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
            if (body != null) ...[
              const SizedBox(height: 4),
              Text(body, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4)),
            ],
            for (final a in actions) ...[const SizedBox(height: 10), a],
          ],
        ),
      );

  List<Widget> _confirmedView(ReservationConfirmation c) {
    final deposit = c.depositAmount ?? 0;
    return [
      const SectionHeader(eyebrow: 'Expo 2027', title: 'Your reservation is in'),
      const SizedBox(height: 20),
      Container(
        key: const Key('reserve-confirmed'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(
          children: [
            const Icon(LucideIcons.circleCheck, color: AppTheme.success, size: 48),
            const SizedBox(height: 12),
            Text(
              'We have emailed the agreement, the package sheet and the bank details to ${c.email}. Reply to that email with the signed agreement.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 14),
            SelectableText(c.reference,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2, color: AppTheme.primaryColorDark)),
            const SizedBox(height: 4),
            Text('${c.packageName} · ${reservationMoney(c.amount, c.currency)}',
                textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textPrimary)),
            if (c.boothCodes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Booths ${c.boothCodes.join(', ')} are held for you for ${_map?.holdBusinessDays ?? 10} business days.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.primaryColorDark, fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (c.checkoutAvailable && deposit > 0) ...[
        Text('Lock your booths now with a ${reservationMoney(deposit, c.currency)} deposit',
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 4),
        const Text('Pay the deposit with telebirr, CBE Birr, M-Pesa, Awash Birr or a card. Your booth hold then no longer expires.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.4)),
        const SizedBox(height: 10),
        PrimaryAction(
          key: const Key('reserve-pay-deposit'),
          label: 'Pay the deposit online',
          icon: LucideIcons.creditCard,
          onPressed: () => _openStatus(c.reference, c.email),
        ),
      ] else
        PrimaryAction(key: const Key('reserve-view-status'), label: 'Open my reservation', onPressed: () => _openStatus(c.reference, c.email)),
      if (c.bankAccounts.isNotEmpty) ...[
        SectionTitle(c.payee.isEmpty ? 'Pay by bank transfer' : 'Pay to ${c.payee}'),
        FactRows({for (final a in c.bankAccounts) a.bank: a.number}),
        const SizedBox(height: 8),
        const Text('Any one of these accounts. Put your reference in the transfer note. All prices exclude VAT.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
      ],
      const SizedBox(height: 16),
      SecondaryAction(label: 'Close', onPressed: () => Navigator.pop(context)),
    ];
  }
}
