import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/company_profile_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/network/media_helper.dart';
import '../../../core/providers/company_profile_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart' show myOrganizationProvider;
import '../../../core/services/seller_service.dart' show UploadFile;
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../exhibition/screens/reservation_status_screen.dart';
import '../../marketplace/screens/listing_detail_screen.dart' show FactRows;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'company_registration_sections.dart';
import '../../../core/widgets/sized_image.dart';

/// The website's words for an organization type in the profile form.
String companyTypeLabel(String? type) => const {
      'SUPPLIER': 'Supplier',
      'CONTRACTOR': 'Contractor',
      'DEVELOPER': 'Developer',
      'REAL_ESTATE_COMPANY': 'Real estate company',
      'CONSULTANT_ARCHITECT': 'Consultant / architect',
      'FINISHING_CONTRACTOR': 'Finishing contractor',
      'BANK': 'Bank',
      'INSURANCE': 'Insurance',
      'MEDIA_COMPANY': 'Media company',
    }[type] ??
    (type ?? '');

/// The company's own profile, as the website's company profile page shows it: its sponsorship
/// and expo reservations, the logo, the profile (edited in a sheet), and its photos. Every upload
/// waits for the team's review; each item says where its review stands.
class CompanyProfileScreen extends ConsumerStatefulWidget {
  /// Picks pictures (several when [multiple]); replaced in tests.
  final Future<List<XFile>> Function(bool multiple)? pickImages;

  /// Picks the picture of a registration document; replaced in tests.
  final Future<XFile?> Function()? pickDocument;
  const CompanyProfileScreen({super.key, this.pickImages, this.pickDocument});

  @override
  ConsumerState<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends ConsumerState<CompanyProfileScreen> {
  bool _loaded = false;
  CompanyProfile? _org;
  List<ExhibitorReservation> _reservations = const [];
  List<CompanySponsorship> _sponsorships = const [];
  String? _loadError;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final service = ref.read(companyProfileServiceProvider);
    try {
      final orgCall = service.mine();
      // The page works without these, as on the website.
      final reservationsCall = service.reservations().catchError((_) => <ExhibitorReservation>[]);
      final sponsorshipsCall = service.sponsorships().catchError((_) => <CompanySponsorship>[]);
      final org = await orgCall;
      final reservations = await reservationsCall, sponsorships = await sponsorshipsCall;
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _org = org;
        // Open reservations first, cancelled ones last.
        _reservations = [...reservations.where((r) => !r.cancelled), ...reservations.where((r) => r.cancelled)];
        _sponsorships = sponsorships.where((s) => s.current).toList();
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'We could not load your company profile. Please try again.'));
    }
  }

  /// The company again, quietly: its TIN changed, or eTrade added a document.
  Future<void> _refresh() async {
    try {
      final org = await ref.read(companyProfileServiceProvider).mine();
      if (mounted && org != null) setState(() => _org = org);
    } catch (_) {
      // The page keeps what it shows; the section already said what happened.
    }
  }

  /// Shows the organization the server sent back, and lets the workspace home catch up.
  void _show(CompanyProfile org, String notice) {
    setState(() {
      _org = org;
      _notice = notice;
      _error = null;
    });
    ref.invalidate(myOrganizationProvider);
  }

  Future<void> _upload(String kind) async {
    final org = _org!;
    final multiple = kind != 'LOGO';
    final picker = widget.pickImages ??
        (bool many) async {
          final p = ImagePicker();
          if (many) return p.pickMultiImage(imageQuality: 85, maxWidth: 2400);
          final one = await p.pickImage(source: ImageSource.gallery, imageQuality: 90, maxWidth: 1600);
          return one == null ? <XFile>[] : [one];
        };
    final picked = await picker(multiple);
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final files = <UploadFile>[for (final f in picked) (bytes: await f.readAsBytes(), name: f.name.isEmpty ? 'photo.jpg' : f.name)];
      final updated = await ref.read(companyProfileServiceProvider).upload(org.id, files, mediaKind: kind);
      if (mounted) _show(updated, '${files.length} file(s) uploaded and sent for review.');
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'That did not work. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(CompanyMedia m) async {
    final org = _org!;
    final service = ref.read(companyProfileServiceProvider);
    final updated = await showActionSheet<CompanyProfile>(
      context,
      key: const Key('media-remove-sheet'),
      title: 'Remove this file?',
      help: m.isLogo ? 'Your logo is taken off your profile.' : 'It is taken off your profile.',
      submitLabel: 'Remove',
      danger: true,
      fallbackError: 'That did not work. Please try again.',
      submit: (_) => service.remove(org.id, m.id),
    );
    if (updated != null && mounted) _show(updated, 'Removed.');
  }

  Future<void> _editProfile() async {
    final saved = await showModalBottomSheet<CompanyProfile>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => CompanyProfileForm(initial: _org!),
    );
    if (saved != null && mounted) _show(saved, 'Profile saved.');
  }

  Future<void> _openReservation(ExhibitorReservation r) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ReservationStatusScreen(reference: r.reference, email: r.email)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Company profile'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loadError != null && !_loaded
          ? LoadErrorView(message: _loadError, onRetry: _load)
          : !_loaded
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(onRefresh: _load, child: _org == null ? _noCompany() : _body(_org!)),
    );
  }

  Widget _noCompany() => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 60),
          EmptyView(
            key: Key('company-none'),
            icon: LucideIcons.store,
            message: 'No exhibitor account yet.\nYour sign-in is not linked to a company profile. Company accounts open once a package reservation is paid.',
          ),
        ],
      );

  /// Waiting for the company admin's approval: the company is shown, nothing in it can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  /// A section that changes the company, shown but not usable while [_readOnly].
  Widget _locked(Widget child) => _readOnly ? AbsorbPointer(child: Opacity(opacity: 0.6, child: child)) : child;

  Widget _body(CompanyProfile org) {
    final logo = org.logo;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(children: [
          CompanyLogo(name: org.name, logoUrl: logo?.url ?? org.logoUrl, size: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(org.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (org.sponsorshipType != null) TagChip(org.sponsorshipType!, background: AppTheme.goldLight, foreground: AppTheme.goldText),
                org.approved
                    ? const TagChip('Live on the website', key: Key('company-status'), background: Color(0xFFD1FAE5), foreground: Color(0xFF047857))
                    : const TagChip('Profile under review', key: Key('company-status'), background: Color(0xFFFEF3C7), foreground: AppTheme.goldText),
              ]),
            ]),
          ),
        ]),
        if (_notice != null) ...[const SizedBox(height: 12), InlineNotice(_notice!)],
        if (_error != null) ...[const SizedBox(height: 12), InlineError(_error!)],
        if (_readOnly) ...[
          const SizedBox(height: 12),
          const InlineNotice("You can view the company's details. Editing opens once the company's admin approves your request.",
              key: Key('company-read-only')),
        ],
        if (_sponsorships.isNotEmpty) ...[
          const SectionTitle('Your sponsorship'),
          for (final s in _sponsorships)
            Container(
              key: Key('sponsorship-${s.id}'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: workspaceCard(),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.name ?? 'Sponsorship', style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                    if (s.startDate != null && s.endDate != null)
                      Text('${shortDay(s.startDate!)} to ${shortDay(s.endDate!)}', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  ]),
                ),
                s.status == 'APPROVED'
                    ? TagChip(s.statusLabel, background: const Color(0xFFD1FAE5), foreground: const Color(0xFF047857))
                    : TagChip(s.statusLabel, background: AppTheme.goldLight, foreground: AppTheme.goldText),
              ]),
            ),
        ],
        if (_reservations.isNotEmpty) ...[
          const SectionTitle('Your reservations'),
          for (final r in _reservations) _reservation(r),
        ],
        const SectionTitle('Company logo'),
        const Text('A square PNG with a transparent background works best. It appears in the sponsor strip and on your profile.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        if (org.logos.isNotEmpty) ...[
          Wrap(spacing: 10, runSpacing: 10, children: [for (final m in org.logos) _mediaTile(m, size: 120)]),
          const SizedBox(height: 10),
        ],
        if (!_readOnly)
          SecondaryAction(
            key: const Key('company-upload-logo'),
            label: _busy ? 'Please wait…' : (logo == null ? 'Upload logo' : 'Upload a new logo'),
            icon: LucideIcons.imageUp,
            onPressed: _busy ? null : () => _upload('LOGO'),
          ),
        Row(children: [
          const Expanded(child: SectionTitle('Company profile')),
          if (!_readOnly)
            TextButton.icon(
              key: const Key('company-edit'),
              onPressed: _busy ? null : _editProfile,
              icon: const Icon(LucideIcons.pencil, size: 16),
              label: const Text('Edit'),
            ),
        ]),
        const Text('What visitors read on your public page and in the exhibitor directory.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        FactRows({
          'Company name': org.name,
          if (org.type != null) 'Business type': companyTypeLabel(org.type),
          if (org.phone != null) 'Phone': org.phone!,
          if (org.email != null) 'Public email': org.email!,
          if (org.website != null) 'Website': org.website!,
          if (org.address != null) 'Address': org.address!,
          if (org.city != null) 'City': org.city!,
          if (org.country != null) 'Country': org.country!,
          if (org.registrationNumber != null) 'Registration number': org.registrationNumber!,
          if (org.businessRegistrationNumber != null) 'Business registration number': org.businessRegistrationNumber!,
          if (org.licenseNumber != null) 'Business licence number': org.licenseNumber!,
          if (org.vatNumber != null) 'VAT number': org.vatNumber!,
          if (org.facebookUrl != null) 'Facebook': org.facebookUrl!,
          if (org.instagramUrl != null) 'Instagram': org.instagramUrl!,
          if (org.linkedinUrl != null) 'LinkedIn': org.linkedinUrl!,
          if (org.twitterUrl != null) 'X (Twitter)': org.twitterUrl!,
          if (org.youtubeUrl != null) 'YouTube': org.youtubeUrl!,
          if (org.telegramUrl != null) 'Telegram': org.telegramUrl!,
        }),
        if (org.description != null) ...[
          const SizedBox(height: 10),
          Text(org.description!, key: const Key('company-description'), style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
        ],
        _locked(CompanyTinSection(organizationId: org.id, onChanged: _refresh)),
        _locked(CompanyDocumentsSection(
          org: org,
          pickDocument: widget.pickDocument,
          onUpdated: (updated) => _show(updated, 'Uploaded and sent for review.'),
        )),
        const SectionTitle('Photos'),
        const Text('Projects, products and your team.', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        if (org.gallery.isEmpty)
          const Text('No photos or videos yet.', style: TextStyle(color: AppTheme.textSecondary))
        else
          Wrap(spacing: 10, runSpacing: 10, children: [for (final m in org.gallery) _mediaTile(m, size: 150)]),
        const SizedBox(height: 10),
        if (!_readOnly)
          SecondaryAction(
            key: const Key('company-add-photos'),
            label: _busy ? 'Please wait…' : 'Add photos',
            icon: LucideIcons.imagePlus,
            onPressed: _busy ? null : () => _upload('IMAGE'),
          ),
        const SizedBox(height: 6),
        const Text('Videos are added on the website.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
        const SizedBox(height: 16),
        const Text('Uploads show on the website after our team reviews them, usually within one working day.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      ],
    );
  }

  Widget _reservation(ExhibitorReservation r) {
    final (Color bg, Color fg) = switch (r.status) {
      'PAID' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'DEPOSIT_PAID' || 'SIGNED' => (AppTheme.violet100, AppTheme.primaryColorDark),
      'CANCELLED' => (const Color(0xFFF3F4F6), AppTheme.textSecondary),
      _ => (AppTheme.goldLight, AppTheme.goldText),
    };
    return Opacity(
      opacity: r.cancelled ? 0.7 : 1,
      child: Container(
        key: Key('reservation-${r.reference}'),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: workspaceCard(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.reference, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, color: AppTheme.primaryColorDark)),
                Text(r.packageName, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (r.boothCodes.isNotEmpty)
                  Text('Booths: ${r.boothCodes.join(', ')}', style: const TextStyle(fontSize: 12, color: AppTheme.primaryColorDark))
                else if (r.boothsIncluded > 0 && !r.cancelled)
                  const Text('Booths to be assigned', style: TextStyle(fontSize: 12, color: AppTheme.goldText)),
              ]),
            ),
            TagChip(r.statusLabel, background: bg, foreground: fg),
          ]),
          const SizedBox(height: 6),
          Text(
            r.complimentary
                ? 'Complimentary: granted by the Ethio Build Connect team, nothing to pay.'
                : 'Paid ${orderMoney(r.amountPaid, r.currency)} of ${orderMoney(r.amount, r.currency)}',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          if (!r.cancelled)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: Key('reservation-open-${r.reference}'),
                onPressed: () => _openReservation(r),
                child: Text(r.paid ? 'View reservation' : 'View and pay balance'),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _mediaTile(CompanyMedia m, {required double size}) {
    final (Color bg, Color fg) = switch (m.reviewStatus) {
      'APPROVED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'REJECTED' => (const Color(0xFFFEF2F2), AppTheme.error),
      _ => (const Color(0xFFFEF3C7), AppTheme.goldText),
    };
    final url = mediaUrl(m.url);
    return SizedBox(
      key: Key('media-${m.id}'),
      width: size,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: size,
              height: m.isLogo ? size * 0.7 : size * 0.6,
              color: AppTheme.violet50,
              child: m.isVideo || url == null
                  ? Icon(m.isVideo ? LucideIcons.video : LucideIcons.image, color: AppTheme.textMuted)
                  : netImage(url,
                      fit: m.isLogo ? BoxFit.contain : BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(LucideIcons.image, color: AppTheme.textMuted)),
            ),
          ),
          Positioned(top: 4, left: 4, child: TagChip(m.reviewLabel, key: Key('media-review-${m.id}'), background: bg, foreground: fg)),
          if (!_readOnly)
            Positioned(
              top: 2,
              right: 2,
              child: Material(
                color: Colors.white,
                shape: const CircleBorder(),
                child: InkWell(
                  key: Key('media-remove-${m.id}'),
                  customBorder: const CircleBorder(),
                  onTap: _busy ? null : () => _remove(m),
                  child: const Padding(padding: EdgeInsets.all(4), child: Icon(LucideIcons.x, size: 14, color: AppTheme.error)),
                ),
              ),
            ),
        ]),
        if (m.reviewStatus == 'REJECTED' && m.reviewNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(m.reviewNote!, key: Key('media-note-${m.id}'), style: const TextStyle(fontSize: 11, color: AppTheme.error)),
          ),
      ]),
    );
  }
}

/// Edits the company profile in a sheet, with what the website's form sends. A failure stays in
/// the sheet with what was typed; on success the sheet closes with the saved profile.
class CompanyProfileForm extends ConsumerStatefulWidget {
  final CompanyProfile initial;
  const CompanyProfileForm({super.key, required this.initial});

  @override
  ConsumerState<CompanyProfileForm> createState() => _CompanyProfileFormState();
}

class _CompanyProfileFormState extends ConsumerState<CompanyProfileForm> {
  late String _type = companyOrganizationTypes.contains(widget.initial.type) ? widget.initial.type! : 'SUPPLIER';
  late final _c = <String, TextEditingController>{
    'name': TextEditingController(text: widget.initial.name),
    'phone': TextEditingController(text: widget.initial.phone ?? ''),
    'description': TextEditingController(text: widget.initial.description ?? ''),
    'email': TextEditingController(text: widget.initial.email ?? ''),
    'website': TextEditingController(text: widget.initial.website ?? ''),
    'address': TextEditingController(text: widget.initial.address ?? ''),
    'city': TextEditingController(text: widget.initial.city ?? ''),
    'facebookUrl': TextEditingController(text: widget.initial.facebookUrl ?? ''),
    'instagramUrl': TextEditingController(text: widget.initial.instagramUrl ?? ''),
    'linkedinUrl': TextEditingController(text: widget.initial.linkedinUrl ?? ''),
    'youtubeUrl': TextEditingController(text: widget.initial.youtubeUrl ?? ''),
    'twitterUrl': TextEditingController(text: widget.initial.twitterUrl ?? ''),
    'telegramUrl': TextEditingController(text: widget.initial.telegramUrl ?? ''),
    'country': TextEditingController(text: widget.initial.country ?? ''),
    'registrationNumber': TextEditingController(text: widget.initial.registrationNumber ?? ''),
    'businessRegistrationNumber': TextEditingController(text: widget.initial.businessRegistrationNumber ?? ''),
    'licenseNumber': TextEditingController(text: widget.initial.licenseNumber ?? ''),
    'vatNumber': TextEditingController(text: widget.initial.vatNumber ?? ''),
  };
  bool _busy = false;
  String? _error;
  String? _nameError;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String key) => _c[key]!.text;

  Future<void> _save() async {
    if (_v('name').trim().isEmpty) {
      setState(() => _nameError = 'A company name is required.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _nameError = null;
    });
    try {
      final saved = await ref.read(companyProfileServiceProvider).update(
            widget.initial.id,
            CompanyProfileUpdate(
              name: _v('name'),
              type: _type,
              description: _v('description'),
              email: _v('email'),
              website: _v('website'),
              address: _v('address'),
              city: _v('city'),
              facebookUrl: _v('facebookUrl'),
              instagramUrl: _v('instagramUrl'),
              linkedinUrl: _v('linkedinUrl'),
              youtubeUrl: _v('youtubeUrl'),
              twitterUrl: _v('twitterUrl'),
              telegramUrl: _v('telegramUrl'),
              country: _v('country'),
              registrationNumber: _v('registrationNumber'),
              businessRegistrationNumber: _v('businessRegistrationNumber'),
              licenseNumber: _v('licenseNumber'),
              vatNumber: _v('vatNumber'),
              phone: _v('phone'),
            ),
          );
      if (mounted) Navigator.pop(context, saved);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'That did not work. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String key, String label, {int lines = 1, TextInputType? keyboard, String? hint, String? error}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: Key('company-$key'),
          controller: _c[key],
          enabled: !_busy,
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 3,
          keyboardType: keyboard,
          decoration: orderField(label, error: error).copyWith(hintText: trn(hint)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Company profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 12),
            _field('name', 'Company name *', error: _nameError),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                key: const Key('company-type'),
                initialValue: _type,
                isExpanded: true,
                decoration: orderField('Business type'),
                items: [for (final t in companyOrganizationTypes) DropdownMenuItem(value: t, child: Text(companyTypeLabel(t)))],
                onChanged: _busy ? null : (v) => setState(() => _type = v ?? _type),
              ),
            ),
            _field('phone', 'Phone', keyboard: TextInputType.phone, hint: '09xx xxx xxx'),
            _field('description', 'About the company', lines: 4, hint: 'What you build, supply or offer, and what visitors will find at your booth.'),
            _field('email', 'Public email', keyboard: TextInputType.emailAddress),
            _field('website', 'Website', keyboard: TextInputType.url, hint: 'https://'),
            _field('address', 'Address'),
            _field('city', 'City'),
            _field('country', 'Country'),
            // What our team vouches for: a change here goes back to them for review.
            const Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text('Registration details', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('When you change the company name, its kind or one of these numbers, our team is asked to review and approve it again.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ),
            _field('registrationNumber', 'Registration number'),
            _field('businessRegistrationNumber', 'Business registration number'),
            _field('licenseNumber', 'Business licence number'),
            _field('vatNumber', 'VAT number'),
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('The TIN and the documents are changed in their own sections of this page.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ),
            _field('facebookUrl', 'Facebook', keyboard: TextInputType.url, hint: 'https://facebook.com/…'),
            _field('instagramUrl', 'Instagram', keyboard: TextInputType.url, hint: 'https://instagram.com/…'),
            _field('linkedinUrl', 'LinkedIn', keyboard: TextInputType.url, hint: 'https://linkedin.com/company/…'),
            _field('twitterUrl', 'X (Twitter)', keyboard: TextInputType.url, hint: 'https://x.com/…'),
            _field('youtubeUrl', 'YouTube', keyboard: TextInputType.url, hint: 'https://youtube.com/@…'),
            _field('telegramUrl', 'Telegram', keyboard: TextInputType.url, hint: 'https://t.me/…'),
            if (_error != null) ...[InlineError(_error!), const SizedBox(height: 12)],
            PrimaryAction(key: const Key('company-save'), label: 'Save profile', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
