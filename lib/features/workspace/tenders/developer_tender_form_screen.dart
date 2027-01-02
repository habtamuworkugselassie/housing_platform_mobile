import 'dart:io';

import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/developer_tender_model.dart';
import '../../../core/models/market_model.dart';
import '../../../core/providers/developer_tender_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/services/seller_service.dart' show UploadFile;
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/screens/product_order_detail_screen.dart' show marketMoneyQty;
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'developer_tender_detail_screen.dart';
import 'developer_tenders_screen.dart' show DeveloperTenderStatusChip;

/// Posts or edits a tender, as the website's tender form does. Once a tender is open, its
/// category, visibility, eligibility and evaluation method are locked; only a draft can be
/// published from here.
///
/// A new tender opens its detail screen once saved; an edited one returns to the screen that
/// opened the form with the saved tender.
class DeveloperTenderFormScreen extends ConsumerStatefulWidget {
  /// Null for a new tender.
  final String? tenderId;

  /// Picks pictures from the gallery; replaced in tests.
  final Future<List<XFile>> Function()? pickImages;

  /// Picks PDF and Excel files; replaced in tests.
  final Future<List<UploadFile>> Function()? pickFiles;
  const DeveloperTenderFormScreen({super.key, this.tenderId, this.pickImages, this.pickFiles});

  @override
  ConsumerState<DeveloperTenderFormScreen> createState() => _DeveloperTenderFormScreenState();
}

class _DeveloperTenderFormScreenState extends ConsumerState<DeveloperTenderFormScreen> {
  List<MarketCategory>? _groups;
  DeveloperTender? _existing;
  bool _loading = true;
  String? _loadError;

  String? _groupId;
  String? _categoryId;
  String _visibility = 'PUBLIC';
  List<String> _eligible = ['CONTRACTOR'];
  String _minVerification = 'HALF';
  bool _budgetVisible = false;
  String _method = 'LOWEST_PRICE';
  DateTime? _questionsDeadline;
  DateTime? _submissionDeadline;
  DateTime? _openingAt;
  DateTime? _expectedAwardAt;

  final _title = TextEditingController();
  final _siteLocation = TextEditingController();
  final _region = TextEditingController();
  final _scopeEn = TextEditingController();
  final _scopeAm = TextEditingController();
  final _requiredDocs = TextEditingController();
  final _budgetMin = TextEditingController();
  final _budgetMax = TextEditingController();
  final _weights = {
    'weightPrice': TextEditingController(text: '60'),
    'weightExperience': TextEditingController(text: '20'),
    'weightDuration': TextEditingController(text: '10'),
    'weightQuality': TextEditingController(text: '10'),
  };

  bool _saving = false;
  bool _uploading = false;
  String? _error;
  String? _notice;
  final Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_title, _siteLocation, _region, _scopeEn, _scopeAm, _requiredDocs, _budgetMin, _budgetMax, ..._weights.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final service = ref.read(developerTenderServiceProvider);
    try {
      final groups = await service.tenderCategories();
      DeveloperTender? existing;
      if (widget.tenderId != null) existing = await service.one(widget.tenderId!);
      if (!mounted) return;
      setState(() {
        _groups = groups;
        if (existing != null) _fill(existing);
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the tender form.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fill(DeveloperTender t) {
    _existing = t;
    _categoryId = t.categoryId;
    _groupId = _groups?.where((g) => g.children.any((c) => c.id == t.categoryId)).firstOrNull?.id;
    _title.text = t.title;
    _siteLocation.text = t.siteLocation ?? '';
    _region.text = t.region ?? '';
    _visibility = t.visibility;
    _scopeEn.text = t.scopeEn ?? '';
    _scopeAm.text = t.scopeAm ?? '';
    _eligible = [...t.eligibleOrgTypes];
    _minVerification = t.minVerification == 'FULL' ? 'FULL' : 'HALF';
    _requiredDocs.text = t.requiredDocuments.join(', ');
    _budgetMin.text = t.budgetMin == null ? '' : marketMoneyQty(t.budgetMin!);
    _budgetMax.text = t.budgetMax == null ? '' : marketMoneyQty(t.budgetMax!);
    _budgetVisible = t.budgetVisible;
    _method = t.evaluationMethod;
    _weights['weightPrice']!.text = '${t.weightPrice}';
    _weights['weightExperience']!.text = '${t.weightExperience}';
    _weights['weightDuration']!.text = '${t.weightDuration}';
    _weights['weightQuality']!.text = '${t.weightQuality}';
    _questionsDeadline = t.questionsDeadline;
    _submissionDeadline = t.submissionDeadline;
    _openingAt = t.openingAt;
    _expectedAwardAt = t.expectedAwardAt;
  }

  /// An open tender keeps what bidders were invited on.
  bool get _locked => _existing != null && !_existing!.isDraft;
  bool get _canPublish => _existing == null || _existing!.isDraft;

  MarketCategory? get _group => _groups?.where((g) => g.id == _groupId).firstOrNull;
  int _weight(String key) => parseWhole(_weights[key]!.text) ?? 0;
  int get _weightSum => _weights.keys.fold(0, (a, k) => a + _weight(k));

  bool _validate() {
    _fieldErrors.clear();
    if (_categoryId == null) _fieldErrors['category'] = 'Choose a category.';
    if (_title.text.trim().isEmpty) _fieldErrors['title'] = 'A title is required.';
    if (_scopeEn.text.trim().isEmpty) _fieldErrors['scopeEn'] = 'Describe the scope of work.';
    if (_submissionDeadline == null) _fieldErrors['submissionDeadline'] = 'Set a submission deadline.';
    if (_eligible.isEmpty) _fieldErrors['eligible'] = 'Choose at least one type of company.';
    if (_method == 'WEIGHTED' && _weightSum != 100) _fieldErrors['weights'] = 'The weights must add up to 100.';
    if (_fieldErrors.isNotEmpty) {
      _error = 'Some fields need your attention.';
      return false;
    }
    return true;
  }

  TenderRequest _request(bool publish) {
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return TenderRequest(
      categoryId: _categoryId!,
      title: _title.text.trim(),
      scopeEn: _scopeEn.text.trim(),
      scopeAm: t(_scopeAm),
      siteLocation: t(_siteLocation),
      region: t(_region),
      budgetMin: parseAmount(_budgetMin.text),
      budgetMax: parseAmount(_budgetMax.text),
      budgetVisible: _budgetVisible,
      eligibleOrgTypes: _eligible,
      minVerification: _minVerification,
      requiredDocuments: _requiredDocs.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList(),
      visibility: _visibility,
      evaluationMethod: _method,
      weightPrice: _weight('weightPrice'),
      weightExperience: _weight('weightExperience'),
      weightDuration: _weight('weightDuration'),
      weightQuality: _weight('weightQuality'),
      questionsDeadline: _questionsDeadline,
      submissionDeadline: _submissionDeadline,
      openingAt: _openingAt,
      expectedAwardAt: _expectedAwardAt,
      publish: publish,
    );
  }

  Future<void> _save(bool publish) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _notice = null;
    });
    if (!_validate()) {
      setState(() {});
      return;
    }
    setState(() => _saving = true);
    final service = ref.read(developerTenderServiceProvider);
    try {
      final body = _request(publish);
      final isNew = _existing == null;
      final saved = isNew ? await service.create(body) : await service.update(_existing!.id, body);
      if (!mounted) return;
      if (isNew) {
        await Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => DeveloperTenderDetailScreen(tenderId: saved.id, initial: saved)));
      } else {
        Navigator.pop(context, saved);
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not save the tender. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // The server's limits for a tender's documents (TenderServiceImpl): checked here before a file is read.
  static const _maxBytes = 50 * 1024 * 1024;
  static const _maxDocuments = 20;

  /// Reads at most [room] pictures: the rest are named, not read.
  Future<_Picked> _pickPictures(int room) async {
    final picked = await (widget.pickImages ?? () => ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400))();
    return (
      files: [for (final f in picked.take(room)) (bytes: await f.readAsBytes(), name: f.name.isEmpty ? 'document.jpg' : f.name)],
      skipped: [for (final f in picked.skip(room)) f.name],
    );
  }

  /// The kinds the server keeps for a tender that a phone holds as files: the terms and the bill of quantities.
  /// A file over the limit, one the phone cannot hand over, or one past the [room] the tender has
  /// left, is named instead of read: nothing is held in memory only to be thrown away.
  Future<_Picked> _pickDocumentFiles(int room) async {
    if (widget.pickFiles != null) {
      final given = await widget.pickFiles!();
      return (files: given.take(room).toList(), skipped: [for (final f in given.skip(room)) f.name]);
    }
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'xls', 'xlsx'], allowMultiple: true);
    final files = <UploadFile>[];
    final skipped = <String>[];
    for (final f in picked?.files ?? const <PlatformFile>[]) {
      if (f.size > _maxBytes || f.path == null || files.length >= room) {
        skipped.add(f.name);
      } else {
        files.add((bytes: await File(f.path!).readAsBytes(), name: f.name));
      }
    }
    return (files: files, skipped: skipped);
  }

  Future<void> _addDocuments(Future<_Picked> Function(int room) pick) async {
    if (_existing == null) return;
    // Busy from the moment the picker opens, so a second tap does not open another.
    setState(() {
      _uploading = true;
      _error = null;
      _notice = null;
    });
    try {
      final left = _maxDocuments - _existing!.documents.length;
      final picked = await pick(left < 0 ? 0 : left);
      final files = picked.files;
      final skipped = picked.skipped;
      final updated = files.isEmpty ? null : await ref.read(developerTenderServiceProvider).addDocuments(_existing!.id, files);
      if (mounted) {
        setState(() {
          if (updated != null) {
            _existing = updated;
            _notice = 'Documents added.';
          }
          if (skipped.isNotEmpty) {
            _error = tr('Not added: {1}. A tender takes up to 20 documents of at most 50 MB each.').replaceAll('{1}', skipped.join(', '));
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not add the documents.'));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeDocument(TenderDocument d) async {
    final service = ref.read(developerTenderServiceProvider);
    final updated = await showActionSheet<DeveloperTender>(
      context,
      title: 'Remove this document?',
      help: d.label,
      submitLabel: 'Remove',
      danger: true,
      fallbackError: 'Could not remove the document.',
      submit: (_) => service.removeDocument(_existing!.id, d.id),
    );
    if (updated != null && mounted) {
      setState(() {
        _existing = updated;
        _notice = 'Document removed.';
        _error = null;
      });
    }
  }

  Future<void> _pickDate(String key, {bool withTime = true}) async {
    final current = switch (key) {
      'questionsDeadline' => _questionsDeadline,
      'submissionDeadline' => _submissionDeadline,
      'openingAt' => _openingAt,
      _ => _expectedAwardAt,
    };
    final now = DateTime.now();
    final start = current ?? _submissionDeadline ?? now.add(const Duration(days: 14));
    final day = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (day == null || !mounted) return;
    var value = DateTime(day.year, day.month, day.day);
    if (withTime) {
      final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current ?? DateTime(day.year, day.month, day.day, 17)));
      if (time == null || !mounted) return;
      value = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    }
    setState(() {
      _fieldErrors.remove(key);
      switch (key) {
        case 'questionsDeadline':
          _questionsDeadline = value;
        case 'submissionDeadline':
          _submissionDeadline = value;
        case 'openingAt':
          _openingAt = value;
        default:
          _expectedAwardAt = value;
      }
    });
  }

  void _clearDate(String key) => setState(() {
        switch (key) {
          case 'questionsDeadline':
            _questionsDeadline = null;
          case 'submissionDeadline':
            _submissionDeadline = null;
          case 'openingAt':
            _openingAt = null;
          default:
            _expectedAwardAt = null;
        }
      });

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(membershipReadOnlyProvider);

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && _groups != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: Text(widget.tenderId == null ? 'Post a tender' : 'Edit tender'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
              ? LoadErrorView(message: _loadError, onRetry: _load)
              : _form(),
      bottomNavigationBar: ready
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
                if (_notice != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineNotice(_notice!)),
                BottomActionBar(children: [
                  if (_canPublish) ...[
                    SecondaryAction(key: const Key('tender-save-draft'), label: 'Save draft', onPressed: _saving || _readOnly ? null : () => _save(false)),
                    PrimaryAction(key: const Key('tender-publish'), label: 'Publish', loading: _saving, onPressed: _readOnly ? null : () => _save(true)),
                  ] else
                    PrimaryAction(key: const Key('tender-save'), label: 'Save changes', loading: _saving, onPressed: _readOnly ? null : () => _save(false)),
                ]),
              ],
            )
          : null,
    );
  }

  Widget _form() {
    final groups = _groups!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        const Text(
          'Describe the work, set who may bid and when bids open. Eligible organizations are invited automatically on publish.',
          style: TextStyle(color: AppTheme.textSecondary, height: 1.35),
        ),
        if (_existing != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            DeveloperTenderStatusChip(_existing!.status),
            const SizedBox(width: 8),
            Text(_existing!.reference, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ]),
        ],
        if (_locked)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'This tender is open: its category, visibility, eligibility and evaluation can no longer change. Deadlines can only move later.',
              key: Key('tender-locked-note'),
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ),
        const SectionTitle('Basics'),
        _text(_title, 'Title', key: 'title', required: true),
        DropdownButtonFormField<String>(
          key: const Key('tender-group'),
          initialValue: _groupId,
          isExpanded: true,
          decoration: orderField('Group'),
          items: [for (final g in groups) DropdownMenuItem(value: g.id, child: Text(g.name, overflow: TextOverflow.ellipsis))],
          onChanged: _locked
              ? null
              : (v) => setState(() {
                    _groupId = v;
                    _categoryId = null;
                  }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: Key('tender-category-$_groupId'),
          initialValue: _categoryId,
          isExpanded: true,
          decoration: orderField('Category *', error: _fieldErrors['category']),
          items: [
            for (final c in _group?.children ?? const <MarketCategory>[]) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _locked || _group == null ? null : (v) => setState(() => _categoryId = v),
        ),
        const SizedBox(height: 12),
        _text(_siteLocation, 'Site location', key: 'siteLocation'),
        _text(_region, 'Region', key: 'region'),
        const Text('Visibility', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 8),
        ChoiceCard(
          key: const Key('tender-visibility-PUBLIC'),
          icon: LucideIcons.globe,
          title: 'Public',
          subtitle: 'Listed on the tender board.',
          selected: _visibility == 'PUBLIC',
          onTap: _locked ? () {} : () => setState(() => _visibility = 'PUBLIC'),
        ),
        const SizedBox(height: 8),
        ChoiceCard(
          key: const Key('tender-visibility-INVITED'),
          icon: LucideIcons.mailCheck,
          title: 'By invitation only',
          subtitle: 'Only the companies you invite can see it and bid.',
          selected: _visibility == 'INVITED',
          onTap: _locked ? () {} : () => setState(() => _visibility = 'INVITED'),
        ),
        const SectionTitle('Scope and documents'),
        _text(_scopeEn, 'Scope (English)', key: 'scopeEn', required: true, lines: 5),
        _text(_scopeAm, 'Scope (Amharic)', key: 'scopeAm', lines: 5),
        _documents(),
        const SectionTitle('Eligibility and budget'),
        const Text('Open to', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final o in tenderOrgTypes)
            FilterChip(
              key: Key('tender-eligible-$o'),
              label: Text(tenderOrgTypeLabel(o)),
              selected: _eligible.contains(o),
              onSelected: _locked
                  ? null
                  : (on) => setState(() {
                        _fieldErrors.remove('eligible');
                        _eligible = on ? [..._eligible, o] : _eligible.where((e) => e != o).toList();
                      }),
            ),
        ]),
        if (_fieldErrors['eligible'] != null)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(_fieldErrors['eligible']!, style: const TextStyle(color: AppTheme.error, fontSize: 12))),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const Key('tender-min-verification'),
          initialValue: _minVerification,
          isExpanded: true,
          decoration: orderField('Minimum verification'),
          items: [for (final v in const ['HALF', 'FULL']) DropdownMenuItem(value: v, child: Text(verificationLevelLabel(v), overflow: TextOverflow.ellipsis))],
          onChanged: _locked ? null : (v) => setState(() => _minVerification = v ?? 'HALF'),
        ),
        const SizedBox(height: 12),
        _text(_requiredDocs, 'Documents bidders must hold', key: 'requiredDocs', hint: 'e.g. Licence, Tax clearance, Grade certificate (comma separated)'),
        _number(_budgetMin, 'Budget from (ETB)', key: 'budgetMin'),
        _number(_budgetMax, 'Budget to (ETB)', key: 'budgetMax'),
        SwitchListTile(
          key: const Key('tender-budget-visible'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Show the budget range to bidders'),
          value: _budgetVisible,
          onChanged: (v) => setState(() => _budgetVisible = v),
        ),
        const SectionTitle('Evaluation and timeline'),
        DropdownButtonFormField<String>(
          key: const Key('tender-method'),
          initialValue: _method,
          isExpanded: true,
          decoration: orderField('Evaluation'),
          items: [for (final m in const ['LOWEST_PRICE', 'WEIGHTED']) DropdownMenuItem(value: m, child: Text(evaluationMethodLabel(m)))],
          onChanged: _locked ? null : (v) => setState(() => _method = v ?? 'LOWEST_PRICE'),
        ),
        const SizedBox(height: 12),
        if (_method == 'WEIGHTED') ...[
          for (final e in const {
            'weightPrice': 'Price',
            'weightExperience': 'Experience',
            'weightDuration': 'Duration',
            'weightQuality': 'Quality',
          }.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                key: Key('tender-${e.key}'),
                controller: _weights[e.key],
                enabled: !_locked,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() => _fieldErrors.remove('weights')),
                decoration: orderField('${e.value} (%)'),
              ),
            ),
          Text(
            _fieldErrors['weights'] ?? 'Weights add up to $_weightSum% (must be 100)',
            key: const Key('tender-weight-sum'),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _weightSum == 100 ? const Color(0xFF047857) : AppTheme.error),
          ),
          const SizedBox(height: 12),
        ],
        _dateField('questionsDeadline', 'Questions close', _questionsDeadline),
        _dateField('submissionDeadline', 'Submission deadline *', _submissionDeadline),
        _dateField('openingAt', 'Bid opening', _openingAt, helper: 'Defaults to the submission deadline; may only be later, never earlier.'),
        _dateField('expectedAwardAt', 'Award', _expectedAwardAt, withTime: false),
      ],
    );
  }

  Widget _documents() {
    final t = _existing;
    if (t == null) {
      return const Text('Save the draft first, then attach the terms, the bill of quantities or pictures of drawings.',
          key: Key('tender-docs-after-save'), style: TextStyle(fontSize: 12, color: AppTheme.textSecondary));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Tender documents', style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 6),
        if (t.documents.isEmpty)
          const Text('No documents yet.', style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final d in t.documents)
            Row(children: [
              const Icon(LucideIcons.fileText, size: 16, color: AppTheme.textSecondary),
              const SizedBox(width: 8),
              Expanded(child: Text(d.label, overflow: TextOverflow.ellipsis)),
              if (t.editable && !_readOnly)
                TextButton(
                  key: Key('tender-doc-remove-${d.id}'),
                  style: TextButton.styleFrom(foregroundColor: AppTheme.error),
                  onPressed: _uploading ? null : () => _removeDocument(d),
                  child: const Text('Remove'),
                ),
            ]),
        if (t.editable && !_readOnly) ...[
          const SizedBox(height: 8),
          SecondaryAction(
            key: const Key('tender-add-files'),
            label: _uploading ? 'Uploading…' : 'Add PDF or Excel',
            icon: LucideIcons.filePlus,
            onPressed: _uploading ? null : () => _addDocuments(_pickDocumentFiles),
          ),
          const SizedBox(height: 8),
          SecondaryAction(
            key: const Key('tender-add-docs'),
            label: _uploading ? 'Uploading…' : 'Add pictures',
            icon: LucideIcons.imagePlus,
            onPressed: _uploading ? null : () => _addDocuments(_pickPictures),
          ),
        ],
        const SizedBox(height: 6),
        const Text('Word, drawing and ZIP files are added on the website.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
      ],
    );
  }

  Widget _dateField(String key, String label, DateTime? value, {bool withTime = true, String? helper}) {
    final text = value == null
        ? 'Not set'
        : withTime
            ? '${shortDay(value)}, ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}'
            : shortDay(value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: Key('tender-$key'),
        onTap: () => _pickDate(key, withTime: withTime),
        child: InputDecorator(
          decoration: orderField(label, error: _fieldErrors[key]).copyWith(
            helperText: trn(helper),
            helperMaxLines: 2,
            suffixIcon: value == null
                ? const Icon(LucideIcons.calendar, size: 18)
                : IconButton(key: Key('tender-$key-clear'), icon: const Icon(LucideIcons.x, size: 18), onPressed: () => _clearDate(key)),
          ),
          child: Text(text, style: TextStyle(color: value == null ? AppTheme.textMuted : AppTheme.textPrimary)),
        ),
      ),
    );
  }

  Widget _text(TextEditingController c, String label, {required String key, bool required = false, int lines = 1, String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('tender-$key'),
        controller: c,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 4,
        decoration: orderField(required ? '$label *' : label, error: _fieldErrors[key]).copyWith(hintText: trn(hint)),
      ),
    );
  }

  Widget _number(TextEditingController c, String label, {required String key}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key('tender-$key'),
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: orderField(label, error: _fieldErrors[key]),
      ),
    );
  }
}

/// Files picked for a tender: the ones to send, and the names left out (too large, or unreadable).
typedef _Picked = ({List<UploadFile> files, List<String> skipped});
