import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';
import 'package:housing_platform_mobile/core/services/report_service.dart';
import '../../../core/widgets/action_buttons.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/building_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/models/organization_model.dart';
import '../../../core/models/property_model.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/market_provider.dart';
import '../../../core/providers/property_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/social_icons.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/enquiry_sheet.dart';
import '../../../core/widgets/record_sections.dart';
import '../widgets/market_listing_card.dart';
import '../widgets/tender_card.dart';
import '../../property/screens/building_detail_screen.dart';
import 'listing_detail_screen.dart';
import 'tender_detail_screen.dart';
import '../widgets/property_card.dart';
import '../../property/screens/property_detail_screen.dart';
import '../../../core/widgets/sized_image.dart';

class OrganizationDetailScreen extends ConsumerStatefulWidget {
  final String organizationId;

  const OrganizationDetailScreen({Key? key, required this.organizationId}) : super(key: key);

  @override
  ConsumerState<OrganizationDetailScreen> createState() => _OrganizationDetailScreenState();
}

class _OrganizationDetailScreenState extends ConsumerState<OrganizationDetailScreen> {
  OrganizationModel? _organization;
  List<PropertyModel> _properties = [];
  List<BuildingModel> _buildings = [];
  List<MarketListing> _listings = [];
  List<Tender> _tenders = [];
  bool _loading = true;
  String? _error;
  int _mediaIndex = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orgService = ref.read(organizationServiceProvider);
      final propService = ref.read(propertyServiceProvider);
      final org = await orgService.getOrganizationById(widget.organizationId);
      if (mounted) {
        setState(() {
          _organization = org;
          _loading = false;
        });
      }
      // What the company offers: each part that fails is simply left out.
      final id = widget.organizationId;
      final market = ref.read(marketServiceProvider);
      Future<void> part<T>(Future<T> Function() fetch, void Function(T) store) async {
        try {
          final value = await fetch();
          if (mounted) setState(() => store(value));
        } catch (_) {}
      }

      await Future.wait([
        part(() => propService.getPropertiesByOrganization(id), (v) => _properties = v),
        part(() => propService.getBuildingsByOrganization(id), (v) => _buildings = v),
        part(() => market.listingsOf(id), (v) => _listings = v),
        part(() => market.tenders(organizationId: id, status: 'OPEN', size: 12), (v) => _tenders = v.content),
      ]);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  /// The photos and videos of the cover. The logo has its own place beside the name, so it is
  /// left out when there is anything else to show: a logo stretched across the cover (often dark
  /// artwork on a transparent background) reads as a broken picture.
  List<OrganizationMediaItem> get _galleryMedia {
    final media = _organization?.media ?? [];
    final logo = _organization?.logoUrl;
    if (media.isEmpty && logo != null) {
      return [OrganizationMediaItem(url: logo, mediaKind: 'IMAGE')];
    }
    final photos = [for (final m in media) if (!_isLogo(m)) m];
    return photos.isEmpty ? media : photos;
  }

  bool _isLogo(OrganizationMediaItem m) {
    final logo = _organization?.logoUrl;
    return logo != null && logo.isNotEmpty && m.url != null && !m.isVideo && mediaUrl(m.url) == mediaUrl(logo);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        appBar: AppBar(
          leading: const CustomBackButton(),
          title: const Text('Organization'),
          backgroundColor: AppTheme.scaffoldBackgroundColor,
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null || _organization == null) {
      return Scaffold(
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        appBar: AppBar(
          leading: const CustomBackButton(),
          title: const Text('Organization'),
          backgroundColor: AppTheme.scaffoldBackgroundColor,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.alertCircle, size: 48, color: AppTheme.error),
                const SizedBox(height: 16),
                Text(_error ?? 'Failed to load', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
                const SizedBox(height: 16),
                TextButton.icon(onPressed: _load, icon: const Icon(LucideIcons.refreshCw, size: 18), label: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    final org = _organization!;
    final mediaList = _galleryMedia;
    final currentMedia = _mediaIndex < mediaList.length ? mediaList[_mediaIndex] : null;
    final currentMediaUrl = currentMedia?.url != null ? mediaUrl(currentMedia!.url) : null;

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(org.name, overflow: TextOverflow.ellipsis),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [ReportAction(target: ReportTarget.organization, targetId: org.id, title: org.name)],
      ),
      bottomNavigationBar: BottomActionBar(children: [
        PrimaryAction(
          key: const Key('org-enquire'),
          label: 'Send an enquiry',
          icon: LucideIcons.messageCircle,
          onPressed: () => showEnquirySheet(context, subject: org.name, organizationId: org.id),
        ),
      ]),
      // A list, not a column in a scroll view: a company can have dozens of buildings and
      // properties, and only the cards near the screen are built and hold their pictures.
      body: ListView(
          key: const Key('org-page'),
          children: [
            // Hero / media
            Container(
              height: 220,
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF27272A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (currentMediaUrl != null && currentMedia!.isVideo)
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: const Key('org-video'),
                          onTap: () => launchUrl(Uri.parse(currentMediaUrl), mode: LaunchMode.externalApplication),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.circlePlay, color: Colors.white, size: 56),
                                SizedBox(height: 8),
                                Text('Play video', style: TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (currentMediaUrl != null && currentMediaUrl.isNotEmpty)
                      // A photo fills the cover; a logo (all a company may have) is shown whole, on white.
                      _isLogo(currentMedia!)
                          ? Container(
                              color: Colors.white,
                              padding: const EdgeInsets.fromLTRB(48, 28, 48, 84),
                              child: netImage(currentMediaUrl, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _placeholderMedia(org)),
                            )
                          : netImage(
                              currentMediaUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _placeholderMedia(org),
                            )
                    else
                      _placeholderMedia(org),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Colors.black.withOpacity(0.8), Colors.transparent],
                          ),
                        ),
                        child: Row(
                          children: [
                            if (org.logoUrl != null)
                              // On white: many logos are dark artwork with no background of their own.
                              Container(
                                width: 48,
                                height: 48,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                                child: netImage(
                                  mediaUrl(org.logoUrl)!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                ),
                              )
                            else
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  org.name.isNotEmpty ? org.name[0].toUpperCase() : '?',
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                                ),
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          org.name,
                                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (org.verified) ...[
                                        const SizedBox(width: 6),
                                        const Icon(LucideIcons.badgeCheck, color: AppTheme.verifiedBadgeBlue, size: 18),
                                      ],
                                    ],
                                  ),
                                  if (org.displayLocation.trim().isNotEmpty)
                                    Text(
                                      org.displayLocation,
                                      style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  if (org.type == 'SUPPLIER' && org.supplierSubcategories.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: org.supplierSubcategories
                                          .map(
                                            (s) => Chip(
                                              label: Text(s.name, style: const TextStyle(fontSize: 11)),
                                              visualDensity: VisualDensity.compact,
                                              backgroundColor: AppTheme.primaryColor.withOpacity(0.2),
                                              side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.45)),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (mediaList.length > 1)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(mediaList.length, (i) {
                            return GestureDetector(
                              onTap: () => setState(() => _mediaIndex = i),
                              child: Container(
                                margin: const EdgeInsets.only(left: 4),
                                width: 32,
                                height: 24,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: _mediaIndex == i ? AppTheme.primaryColor : Colors.white24),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: mediaList[i].isVideo
                                      ? const ColoredBox(color: Colors.black54, child: Icon(LucideIcons.play, color: Colors.white, size: 12))
                                      : mediaList[i].url != null
                                      ? netImage(mediaUrl(mediaList[i].url)!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())
                                      : const SizedBox.shrink(),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Description
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'About',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    org.description?.trim().isNotEmpty == true ? org.description! : 'No description available.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: FactRows({
                'Type': organizationTypeLabel(org.type),
                // A number still waiting for the real one (the confirmed-sponsors list writes
                // "CONFIRMED-..." until then) is not shown as if it were a registration.
                if (org.registrationNumber != null &&
                    org.registrationNumber!.trim().isNotEmpty &&
                    !org.registrationNumber!.toUpperCase().startsWith('CONFIRMED-'))
                  'Registration number': org.registrationNumber!,
                if (org.displayLocation.trim().isNotEmpty) 'Address': org.displayLocation,
              }),
            ),
            const SizedBox(height: 24),
            // Contact
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Contact',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  if (org.email != null && org.email!.trim().isNotEmpty)
                    _ContactRow(
                      icon: LucideIcons.mail,
                      label: 'Email',
                      value: org.email!,
                      onTap: () => launchUrl(Uri.parse('mailto:${org.email}')),
                    ),
                  if (org.phoneNumbers != null && org.phoneNumbers!.isNotEmpty)
                    ...org.phoneNumbers!.map((p) => _ContactRow(
                          icon: LucideIcons.phone,
                          label: 'Phone',
                          value: p.display,
                          onTap: () => callNumber(p.display),
                        )),
                  if (org.website != null && org.website!.trim().isNotEmpty)
                    _ContactRow(
                      icon: LucideIcons.globe,
                      label: 'Website',
                      value: org.website!,
                      onTap: () => launchUrl(Uri.parse(org.website!.startsWith('http') ? org.website! : 'https://${org.website}')),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: ContactChatButtons(
                      phone: (org.phoneNumbers != null && org.phoneNumbers!.isNotEmpty)
                          ? org.phoneNumbers!.first.display
                          : null,
                      telegramUrl: org.telegramUrl,
                    ),
                  ),
                  if (org.hasSocialUrls) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Social media', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppTheme.textSecondary)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (_normalizeExternalUrl(org.facebookUrl) != null)
                          _SocialUrlChip(network: SocialNetwork.facebook, uri: Uri.parse(_normalizeExternalUrl(org.facebookUrl)!)),
                        if (_normalizeExternalUrl(org.instagramUrl) != null)
                          _SocialUrlChip(network: SocialNetwork.instagram, uri: Uri.parse(_normalizeExternalUrl(org.instagramUrl)!)),
                        if (_normalizeExternalUrl(org.linkedinUrl) != null)
                          _SocialUrlChip(network: SocialNetwork.linkedin, uri: Uri.parse(_normalizeExternalUrl(org.linkedinUrl)!)),
                        if (_normalizeExternalUrl(org.twitterUrl) != null)
                          _SocialUrlChip(network: SocialNetwork.x, uri: Uri.parse(_normalizeExternalUrl(org.twitterUrl)!)),
                        if (_normalizeExternalUrl(org.youtubeUrl) != null)
                          _SocialUrlChip(network: SocialNetwork.youtube, uri: Uri.parse(_normalizeExternalUrl(org.youtubeUrl)!)),
                      ],
                    ),
                  ],
                  if ((org.email?.trim().isEmpty ?? true) &&
                      (org.phoneNumbers == null || org.phoneNumbers!.isEmpty) &&
                      (org.website?.trim().isEmpty ?? true) &&
                      !org.hasSocialUrls)
                    Text('No contact information available.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Each card is its own row of the list, so it is built only when it comes near.
            for (final row in <Widget>[
                  if (_buildings.isNotEmpty) ...[
                    SectionTitle('Buildings (${_buildings.length})'),
                    for (final building in _buildings)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: BuildingCard(
                          building: building,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => BuildingDetailScreen(buildingId: building.id, initial: building)),
                          ),
                        ),
                      ),
                  ],
                  if (_properties.isNotEmpty) ...[
                    SectionTitle('Properties (${_properties.length})'),
                    for (final prop in _properties)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: PropertyCard(
                          property: prop,
                          isHorizontal: false,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => PropertyDetailScreen(property: prop)),
                          ),
                        ),
                      ),
                  ],
                  for (final (kind, title) in const [('PRODUCT', 'Products'), ('SERVICE', 'Services')])
                    if (_listings.any((l) => l.kind == kind)) ...[
                      SectionTitle('${tr(title)} (${_listings.where((l) => l.kind == kind).length})'),
                      for (final listing in _listings.where((l) => l.kind == kind))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: MarketListingCard(
                            listing: listing,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ListingDetailScreen(slug: listing.slug, initial: listing)),
                            ),
                          ),
                        ),
                    ],
                  if (_tenders.isNotEmpty) ...[
                    SectionTitle('Open tenders (${_tenders.length})'),
                    for (final tender in _tenders)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TenderCard(
                          tender: tender,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => TenderDetailScreen(reference: tender.reference, initial: tender)),
                          ),
                        ),
                      ),
                  ],
                  const SectionTitle('Reviews'),
                  ReviewsSection(
                    signedOutNote: 'Sign in to read and write reviews of this company.',
                    load: () => ref.read(organizationServiceProvider).getReviews(org.id),
                    submit: (rating, comment) => ref.read(organizationServiceProvider).submitReview(org.id, rating, comment),
                  ),
                ])
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: row),
            const SizedBox(height: 32),
          ],
      ),
    );
  }

  Widget _placeholderMedia(OrganizationModel org) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              org.name.isNotEmpty ? org.name[0].toUpperCase() : '?',
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
            ),
          ),
          const SizedBox(height: 8),
          Text(org.name, style: const TextStyle(color: Colors.white70, fontSize: 14), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

String? _normalizeExternalUrl(String? raw) {
  if (raw == null) return null;
  final s = raw.trim();
  if (s.isEmpty) return null;
  if (s.startsWith('http://') || s.startsWith('https://')) return s;
  return 'https://$s';
}

class _SocialUrlChip extends StatelessWidget {
  final SocialNetwork network;
  final Uri uri;

  const _SocialUrlChip({required this.network, required this.uri});

  /// The network's own logo, as on the website, in a round outlined button.
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: network.label,
      child: Semantics(
        button: true,
        label: network.label,
        child: OutlinedButton(
          key: Key('social-${network.name}'),
          onPressed: () => launchUrl(uri, mode: LaunchMode.externalApplication),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.textPrimary,
            side: const BorderSide(color: AppTheme.borderColor),
            padding: const EdgeInsets.all(10),
            minimumSize: Size.zero,
            shape: const CircleBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: SocialIcon(network, size: 20, color: AppTheme.textSecondary),
        ),
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _ContactRow({required this.icon, required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    // A bordered card per channel — small label, dark value, tap affordance — matching the
    // website's Contact Information panel, instead of a raw underlined link.
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppTheme.borderColor),
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppTheme.primaryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        value,
                        style: const TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) const Icon(LucideIcons.chevronRight, size: 16, color: AppTheme.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
