import 'report_sheet.dart';
import '../services/report_service.dart';
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'action_buttons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/building_model.dart';
import '../models/review_model.dart';
import '../network/api_exceptions.dart';
import '../providers/auth_provider.dart';
import '../theme/theme.dart';

/// Sections the property, building and company pages share.

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
      );
}

/// Opens the phone's dialler; does nothing for an empty number.
Future<void> callNumber(String number) async {
  final n = number.replaceAll(RegExp(r'\s'), '');
  if (n.isEmpty) return;
  // Asked directly: an iPhone answers "cannot" to canLaunchUrl for a scheme it was not told
  // about, and a device with no dialler (a tablet) simply returns false here.
  try {
    await launchUrl(Uri(scheme: 'tel', path: n));
  } catch (_) {
    // Nothing can place a call on this device.
  }
}

/// https://wa.me/<digits> from a phone (WhatsApp wants only the digits), or null if too short.
String? whatsAppLink(String? phone) {
  final digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 8 ? 'https://wa.me/$digits' : null;
}

/// A t.me link: a stored Telegram URL or @handle wins; otherwise open a chat by the seller's
/// phone the way WhatsApp does (https://t.me/+<international number>, which Telegram resolves to
/// that person when their privacy lets others find them by phone). Null when neither is usable.
String? telegramLink(String? telegram, {String? phone}) {
  final t = (telegram ?? '').trim();
  if (t.isNotEmpty) {
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(t)) return t;
    return 'https://t.me/${t.replaceAll(RegExp(r'^@'), '')}';
  }
  final digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 8 ? 'https://t.me/+$digits' : null;
}

Future<void> _openExternal(String url) async {
  final uri = Uri.parse(url);
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Nothing on this device can open the link.
  }
}

/// Tap-to-chat buttons: WhatsApp and Telegram, both built from the seller's phone (Telegram prefers
/// a stored link when there is one). Nothing shows when the seller has neither. Styled in the app's
/// theme, never a brand colour.
class ContactChatButtons extends StatelessWidget {
  final String? phone;
  final String? telegramUrl;
  const ContactChatButtons({super.key, this.phone, this.telegramUrl});

  @override
  Widget build(BuildContext context) {
    final wa = whatsAppLink(phone);
    final tg = telegramLink(telegramUrl, phone: phone);
    if (wa == null && tg == null) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (wa != null)
          OutlinedButton.icon(
            onPressed: () => _openExternal(wa),
            icon: const Icon(LucideIcons.messageCircle, size: 18),
            label: const Text('Chat on WhatsApp'),
          ),
        if (tg != null)
          OutlinedButton.icon(
            onPressed: () => _openExternal(tg),
            icon: const Icon(LucideIcons.send, size: 18),
            label: const Text('Message on Telegram'),
          ),
      ],
    );
  }
}

/// A map with the place marked, and a button that opens directions in the phone's maps app.
class LocationMap extends StatelessWidget {
  final double latitude;
  final double longitude;
  const LocationMap({super.key, required this.latitude, required this.longitude});

  Future<void> _navigate() async {
    final url = defaultTargetPlatform == TargetPlatform.iOS
        ? 'http://maps.apple.com/?daddr=$latitude,$longitude'
        : 'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final center = LatLng(latitude, longitude);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 220,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 15,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.housingplatform.mobile',
                  subdomains: const ['a', 'b', 'c'],
                ),
                MarkerLayer(markers: [
                  Marker(
                    point: center,
                    width: 40,
                    height: 40,
                    child: const Icon(LucideIcons.mapPin, color: AppTheme.primaryColor, size: 40),
                  ),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SecondaryAction(label: 'Navigate', icon: LucideIcons.navigation, onPressed: _navigate),
      ],
    );
  }
}

/// Banks' loans offered on a property or building.
class FinancingOffersList extends StatelessWidget {
  final List<FinancingOffer> offers;
  const FinancingOffersList(this.offers, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final offer in offers)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.landmark, color: AppTheme.primaryColor, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(offer.productName, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                      if (offer.summary.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(offer.summary,
                            style: const TextStyle(fontSize: 13, color: AppTheme.primaryColorDark, fontWeight: FontWeight.w600)),
                      ],
                      if (offer.description != null) ...[
                        const SizedBox(height: 4),
                        Text(offer.description!, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.4)),
                      ],
                      if (offer.specialTerms != null) ...[
                        const SizedBox(height: 4),
                        Text(offer.specialTerms!, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.4)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Reviews of a property or a company, and the form a signed-in person writes one with.
///
/// [load] may fail for a visitor (a company's reviews are answered only to a signed-in person);
/// then the list is simply left out, with [signedOutNote] in its place when one is given.
class ReviewsSection extends ConsumerStatefulWidget {
  final Future<List<ReviewModel>> Function() load;
  final Future<void> Function(int rating, String comment) submit;
  final String? signedOutNote;
  const ReviewsSection({super.key, required this.load, required this.submit, this.signedOutNote});

  @override
  ConsumerState<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends ConsumerState<ReviewsSection> {
  List<ReviewModel> _reviews = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final reviews = await widget.load();
      reviews.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (mounted) setState(() => _reviews = reviews);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _write() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _ReviewForm(submit: widget.submit),
    );
    if (sent == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = ref.watch(authProvider).isAuthenticated;
    // What a visitor could not read is read again for the person who signs in.
    ref.listen<String?>(authProvider.select((s) => s.user?.userId), (previous, next) {
      if (next != null && next != previous) _load();
    });
    // A review this person reported is out of their sight at once.
    final hidden = ref.watch(hiddenContentProvider);
    final reviews = [
      for (final r in _reviews)
        if (!hidden.contains(HiddenContentNotifier.keyOf(ReportTarget.review, r.id))) r
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loading)
          const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
        else if (_failed)
          Text(
            !signedIn && widget.signedOutNote != null ? widget.signedOutNote! : 'Could not load reviews.',
            key: const Key('reviews-note'),
            style: const TextStyle(color: AppTheme.textSecondary),
          )
        else if (reviews.isEmpty)
          const Text('No reviews yet.', style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final review in reviews)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 14,
                        backgroundColor: AppTheme.violet50,
                        child: Icon(LucideIcons.user, size: 14, color: AppTheme.primaryColor),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(review.userName,
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                      ),
                      for (var i = 0; i < 5; i++)
                        Icon(i < review.rating ? Icons.star : Icons.star_border, size: 14, color: AppTheme.gold),
                      const SizedBox(width: 4),
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: IconButton(
                          key: Key('report-review-${review.id}'),
                          padding: EdgeInsets.zero,
                          tooltip: trn('Report'),
                          icon: const Icon(LucideIcons.flag, size: 15, color: AppTheme.textMuted),
                          onPressed: () => showReportSheet(
                            context,
                            target: ReportTarget.review,
                            targetId: review.id,
                            title: review.comment.isNotEmpty ? review.comment : review.userName,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (review.comment.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(review.comment, style: const TextStyle(color: AppTheme.textPrimary, height: 1.4)),
                  ],
                ],
              ),
            ),
        if (signedIn) ...[
          const SizedBox(height: 12),
          SecondaryAction(key: const Key('write-review'), label: 'Write a review', icon: LucideIcons.star, onPressed: _write),
        ],
      ],
    );
  }
}

class _ReviewForm extends StatefulWidget {
  final Future<void> Function(int rating, String comment) submit;
  const _ReviewForm({required this.submit});

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _comment = TextEditingController();
  int _rating = 5;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_comment.text.trim().isEmpty) {
      setState(() => _error = 'Write a few words about your experience.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(_rating, _comment.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      // The failure stays in the form, with what was typed.
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Could not send your review. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Write a review', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    key: Key('review-star-$i'),
                    icon: Icon(i <= _rating ? Icons.star : Icons.star_border, color: AppTheme.gold, size: 32),
                    onPressed: () => setState(() => _rating = i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('review-comment'),
              controller: _comment,
              minLines: 3,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: trn('Your experience...'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInput)),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, key: const Key('review-error'), style: const TextStyle(color: AppTheme.error, fontSize: 13)),
            ],
            const SizedBox(height: 12),
            PrimaryAction(key: const Key('review-send'), label: 'Submit review', loading: _busy, onPressed: _send),
          ],
        ),
      ),
    );
  }
}
