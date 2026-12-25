import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/company_profile_model.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/network/media_helper.dart';
import '../../../core/providers/company_profile_provider.dart';
import '../../../core/services/seller_service.dart' show UploadFile;
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import '../../../core/widgets/record_sections.dart';

(Color, Color) _reviewColours(String? status) => switch (status) {
      'APPROVED' => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      'REJECTED' => (const Color(0xFFFEF2F2), AppTheme.error),
      _ => (const Color(0xFFFEF3C7), AppTheme.goldText),
    };

/// The company's four registration documents, as the website's company profile lists them: the
/// number, where the team's review stands with its note, and a new upload, which goes back to
/// review. The phone sends a picture of the document; a PDF is uploaded on the website.
class CompanyDocumentsSection extends ConsumerStatefulWidget {
  final CompanyProfile org;
  final void Function(CompanyProfile updated) onUpdated;

  /// Picks the picture of a document; replaced in tests.
  final Future<XFile?> Function()? pickDocument;
  const CompanyDocumentsSection({super.key, required this.org, required this.onUpdated, this.pickDocument});

  @override
  ConsumerState<CompanyDocumentsSection> createState() => _CompanyDocumentsSectionState();
}

class _CompanyDocumentsSectionState extends ConsumerState<CompanyDocumentsSection> {
  String? _uploading;
  String? _error;

  Future<void> _upload(CompanyDocument d) async {
    final pick = widget.pickDocument ?? () => ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90, maxWidth: 2400);
    final picked = await pick();
    if (picked == null || !mounted) return;
    setState(() {
      _uploading = d.type;
      _error = null;
    });
    try {
      final file = (bytes: await picked.readAsBytes(), name: picked.name.isEmpty ? 'document.jpg' : picked.name);
      final UploadFile upload = file;
      widget.onUpdated(await ref.read(companyProfileServiceProvider).uploadDocument(widget.org.id, d.type, upload));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'The document could not be uploaded.'));
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _view(CompanyDocument d) async {
    final url = mediaUrl(d.url);
    if (url == null) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Registration documents'),
      const Text('A clear picture of each document. A new document is checked by our team before it counts.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      const SizedBox(height: 10),
      if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
      for (final d in widget.org.documents) _row(d),
    ]);
  }

  Widget _row(CompanyDocument d) {
    final (bg, fg) = _reviewColours(d.url == null ? null : d.reviewStatus);
    return Container(
      key: Key('document-${d.type}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: workspaceCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(d.label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary))),
          d.url == null
              ? TagChip(d.reviewLabel, background: const Color(0xFFF3F4F6), foreground: AppTheme.textSecondary)
              : TagChip(d.reviewLabel, background: bg, foreground: fg),
        ]),
        if (d.number != null)
          Text(d.number!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        if (d.reviewComment != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(d.reviewComment!, style: const TextStyle(fontSize: 12, color: AppTheme.goldText)),
          ),
        Row(children: [
          if (d.url != null)
            TextButton(key: Key('document-view-${d.type}'), onPressed: () => _view(d), child: const Text('View document')),
          TextButton(
            key: Key('document-upload-${d.type}'),
            onPressed: _uploading != null ? null : () => _upload(d),
            child: Text(_uploading == d.type ? 'Uploading…' : (d.url == null ? 'Upload' : 'Replace')),
          ),
        ]),
      ]),
    );
  }
}

/// The company's TIN, as the website's panel: the TIN in use, checking it on eTrade, writing it
/// while nobody relies on it, asking for a change once the company is verified (the TIN in use
/// stays until the team approves), and the documents eTrade can give. The server says whether the
/// TIN is locked; the app never decides that.
class CompanyTinSection extends ConsumerStatefulWidget {
  final String organizationId;

  /// The TIN in force changed, or documents were added: the screen reads the company again.
  final VoidCallback onChanged;
  const CompanyTinSection({super.key, required this.organizationId, required this.onChanged});

  @override
  ConsumerState<CompanyTinSection> createState() => _CompanyTinSectionState();
}

class _CompanyTinSectionState extends ConsumerState<CompanyTinSection> {
  TinStatus? _status;
  bool _busy = false;
  String? _error;
  String? _notice;
  EtradeRecord? _record;
  String? _etradeNote;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await ref.read(companyProfileServiceProvider).tinStatus(widget.organizationId);
      if (mounted) setState(() => _status = s);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'The TIN could not be loaded.'));
    }
  }

  Future<void> _run(Future<void> Function() work, String fallback) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await work();
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, fallback));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _write() async {
    final service = ref.read(companyProfileServiceProvider);
    final saved = await showModalBottomSheet<TinStatus>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _TinSheet<TinStatus>(
        title: _status?.tin == null ? 'Write the TIN' : 'Change the TIN',
        tinLabel: 'TIN (ten digits)',
        initialTin: _status?.tin,
        submit: (tin, _) => service.setTin(widget.organizationId, tin),
      ),
    );
    if (saved != null && mounted) {
      setState(() {
        _status = saved;
        _record = null;
      });
      widget.onChanged();
    }
  }

  Future<void> _request() async {
    final service = ref.read(companyProfileServiceProvider);
    final asked = await showModalBottomSheet<TinChange>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _TinSheet<TinChange>(
        title: 'Ask to change the TIN',
        help: 'Your company is verified, so the TIN in use stays until our team has checked the new one. We look the new TIN up on eTrade and keep the answer with your request.',
        tinLabel: 'New TIN (ten digits)',
        withReason: true,
        submit: (tin, reason) => service.requestTinChange(widget.organizationId, tin, reason),
      ),
    );
    if (asked != null && mounted) _load();
  }

  Future<void> _cancel() => _run(() async {
        await ref.read(companyProfileServiceProvider).cancelTinChange(widget.organizationId, _status!.pending!.id);
        await _load();
      }, 'The request could not be withdrawn.');

  /// eTrade down or unknown TIN: nothing is stored, and the company uploads by hand as before.
  Future<void> _documents() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final added = await ref.read(companyProfileServiceProvider).documentsFromEtrade(widget.organizationId);
      if (!mounted) return;
      setState(() => _notice = added.isEmpty
          ? 'The company already has these documents; nothing was replaced. The TIN and VAT certificates are not on eTrade: upload them yourself.'
          : 'Your registration and licence records from eTrade were added to the documents of the company for our team to check. The TIN and VAT certificates are not on eTrade: upload them yourself.');
      if (added.isNotEmpty) widget.onChanged();
    } on NotFoundException {
      if (mounted) setState(() => _error = 'eTrade has no business registered under this TIN. Upload the documents yourself.');
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'eTrade could not be reached. Upload the documents yourself, or try again later.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _record = null;
      _etradeNote = null;
    });
    try {
      final record = await ref.read(companyProfileServiceProvider).etradeRecord(_status!.tin!);
      if (!mounted) return;
      setState(() {
        _record = record;
        if (record == null) _etradeNote = 'eTrade has no business registered under this TIN.';
      });
    } catch (e) {
      if (mounted) setState(() => _etradeNote = failureText(e, 'eTrade could not be reached. Please try again later.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    final pending = s?.pending;
    return Column(key: const Key('company-tin'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('Tax identification number (TIN)'),
      const Text('Ten digits. eTrade helps fill in and check the details of the company; it does not prove who owns the company or that its taxes are paid.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
      const SizedBox(height: 10),
      if (_error != null) ...[InlineError(_error!), const SizedBox(height: 10)],
      if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 10)],
      if (s == null && _error == null) const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator())),
      if (s != null) ...[
        s.tin == null
            ? const Text('Not written yet', key: Key('tin-current'), style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary))
            : Text(s.tin!, key: const Key('tin-current'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 1, color: AppTheme.textPrimary)),
        const SizedBox(height: 8),
        if (pending != null)
          Container(
            key: const Key('tin-pending'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.goldLight, borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                tr('You asked to change the TIN to {{tin}} on {{date}}. Our team is checking it; the TIN in use stays until then.')
                    .replaceAll('{{tin}}', pending.requestedTin)
                    .replaceAll('{{date}}', pending.createdAt == null ? '' : shortDay(pending.createdAt!)),
               
                style: const TextStyle(color: AppTheme.goldText, height: 1.35),
              ),
              const SizedBox(height: 4),
              Text(pending.etradeLabel, style: const TextStyle(fontSize: 12, color: AppTheme.goldText)),
              TextButton(key: const Key('tin-cancel'), onPressed: _busy ? null : _cancel, child: const Text('Withdraw the request')),
            ]),
          ),
        Wrap(spacing: 8, runSpacing: 4, children: [
          // Not relied on yet: written directly. Verified: a request the team reviews.
          if (!s.locked)
            TextButton(key: const Key('tin-set'), onPressed: _busy ? null : _write, child: Text(s.tin == null ? 'Write the TIN' : 'Change the TIN'))
          else if (pending == null)
            TextButton(key: const Key('tin-request'), onPressed: _busy ? null : _request, child: const Text('Ask to change the TIN')),
          if (s.tin != null) ...[
            TextButton(key: const Key('tin-check'), onPressed: _busy ? null : _check, child: const Text('Check on eTrade')),
            TextButton(key: const Key('tin-documents'), onPressed: _busy ? null : _documents, child: const Text('Get documents from eTrade')),
          ],
        ]),
        if (_etradeNote != null) Text(_etradeNote!, key: const Key('tin-etrade-note'), style: const TextStyle(fontSize: 12, color: AppTheme.goldText)),
        if (_record != null) _etrade(_record!),
        for (final c in s.history.where((c) => c.status != 'PENDING'))
          Padding(
            key: Key('tin-change-${c.id}'),
            padding: const EdgeInsets.only(top: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c.currentTin ?? ''} → ${c.requestedTin}', style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                  if (c.createdAt != null) Text(shortDay(c.createdAt!), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  if (c.reviewNote != null) Text(c.reviewNote!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                ]),
              ),
              TagChip(c.statusLabel, background: _reviewColours(c.status).$1, foreground: _reviewColours(c.status).$2),
            ]),
          ),
      ],
    ]);
  }

  Widget _etrade(EtradeRecord r) => Container(
        key: const Key('tin-etrade'),
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: workspaceCard(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(LucideIcons.landmark, size: 16, color: AppTheme.primaryColorDark),
            const SizedBox(width: 6),
            const Expanded(child: Text('On eTrade', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary))),
            r.hasActiveLicense
                ? const TagChip('Licence active', background: Color(0xFFD1FAE5), foreground: Color(0xFF047857))
                : TagChip('No active licence', background: AppTheme.goldLight, foreground: AppTheme.goldText),
          ]),
          const SizedBox(height: 6),
          if (r.businessName != null) Text(r.businessName!, key: const Key('tin-etrade-name'), style: const TextStyle(color: AppTheme.textPrimary)),
          if (r.businessNameAmharic != null) Text(r.businessNameAmharic!, style: const TextStyle(color: AppTheme.textSecondary)),
          if (r.legalForm != null) Text(r.legalForm!, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          if (r.registrationNumber != null)
            Text('${tr('Registration number')}: ${r.registrationNumber}', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          if (r.address != null) Text('${tr('Address')}: ${r.address}', key: const Key('tin-etrade-address'), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          for (final l in r.licences)
            Text([l.tradeName, l.licenseNumber, l.status, l.validUntil].whereType<String>().where((v) => v.isNotEmpty).join(' · '), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
      );
}

/// A sheet that takes a TIN, and a reason when the change is a request. A failure stays in the
/// sheet with what was typed.
class _TinSheet<T> extends StatefulWidget {
  final String title;
  final String? help;
  final String tinLabel;
  final String? initialTin;
  final bool withReason;
  final Future<T> Function(String tin, String reason) submit;
  const _TinSheet({required this.title, this.help, required this.tinLabel, this.initialTin, this.withReason = false, required this.submit});

  @override
  State<_TinSheet<T>> createState() => _TinSheetState<T>();
}

class _TinSheetState<T> extends State<_TinSheet<T>> {
  late final _tin = TextEditingController(text: widget.initialTin ?? '');
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _tinError;
  String? _reasonError;

  @override
  void dispose() {
    _tin.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final tinMissing = _tin.text.trim().isEmpty, reasonMissing = widget.withReason && _reason.text.trim().isEmpty;
    if (tinMissing || reasonMissing) {
      setState(() {
        _tinError = tinMissing ? 'Please fill this in.' : null;
        _reasonError = reasonMissing ? 'Please fill this in.' : null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = _tinError = _reasonError = null;
    });
    try {
      final result = await widget.submit(_tin.text.trim(), _reason.text.trim());
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'That did not work. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
          if (widget.help != null) ...[
            const SizedBox(height: 6),
            Text(widget.help!, style: const TextStyle(color: AppTheme.textSecondary, height: 1.35)),
          ],
          const SizedBox(height: 14),
          TextField(
            key: const Key('tin-sheet-tin'),
            controller: _tin,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            maxLength: 20,
            decoration: orderField('${widget.tinLabel} *', error: _tinError),
          ),
          if (widget.withReason) ...[
            const SizedBox(height: 8),
            TextField(
              key: const Key('tin-sheet-reason'),
              controller: _reason,
              enabled: !_busy,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              decoration: orderField('Why it changes *', error: _reasonError),
            ),
          ],
          if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!)],
          const SizedBox(height: 14),
          PrimaryAction(key: const Key('tin-sheet-submit'), label: 'Save', loading: _busy, onPressed: _go),
        ]),
      ),
    );
  }
}
