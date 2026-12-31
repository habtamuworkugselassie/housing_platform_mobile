import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/property_tour_model.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/property_workspace_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import '../../../core/widgets/sized_image.dart';

/// The longest scene title the server keeps.
const tourSceneTitleMax = 80;

/// The "360° tour" part of a saved property's form: the company uploads 360° photos (one per
/// room, each with a title), renames, reorders and deletes them, and sets or clears a link to a
/// tour hosted elsewhere (Kuula, Matterport and the like). Visitors see it on the property page.
///
/// Every failure is shown here, in the section or in the sheet it happened in.
class PropertyTourEditor extends ConsumerStatefulWidget {
  final String propertyId;

  /// Picks one 360° photo from the gallery; replaced in tests.
  final Future<XFile?> Function()? pickImage;

  /// Whose tour: 'properties' (default) or 'buildings'; [propertyId] is then the building's id.
  final String kind;

  const PropertyTourEditor({super.key, required this.propertyId, this.pickImage, this.kind = 'properties'});

  @override
  ConsumerState<PropertyTourEditor> createState() => _PropertyTourEditorState();
}

class _PropertyTourEditorState extends ConsumerState<PropertyTourEditor> {
  PropertyTour? _tour;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _notice;
  final _link = TextEditingController();

  /// Waiting for the company admin's approval: shown, nothing can be changed.
  bool get _readOnly => ref.watch(myJoinRequestProvider).valueOrNull != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _show(PropertyTour tour) {
    _tour = tour;
    _link.text = tour.externalUrl ?? '';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tour = await ref.read(propertyWorkspaceServiceProvider).tour(widget.propertyId, kind: widget.kind);
      if (mounted) setState(() => _show(tour));
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not load the 360° tour.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Runs one change; the tour the server returns replaces what is on screen.
  Future<void> _run(Future<PropertyTour> Function() change, {required String errorText, String? message}) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final tour = await change();
      if (mounted) {
        setState(() {
          _show(tour);
          _notice = message;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, errorText));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// After a sheet saved a change: the tour it returned, and what happened.
  void _applied(PropertyTour? tour, {required String message}) {
    if (tour == null || !mounted) return;
    setState(() {
      _show(tour);
      _error = null;
      _notice = message;
    });
  }

  Future<void> _addScene() async {
    final picked = await (widget.pickImage ??
        () => ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 90, maxWidth: 8000))();
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    final name = picked.name.isEmpty ? 'tour.jpg' : picked.name;
    if (!mounted) return;
    final tour = await _sceneSheet(
      key: const Key('tour-add-sheet'),
      heading: 'Add a 360° photo',
      fileName: name,
      submitLabel: 'Upload scene',
      submit: (title) =>
          ref.read(propertyWorkspaceServiceProvider).addTourScene(widget.propertyId, (bytes: bytes, name: name), title, kind: widget.kind),
      fallbackError: 'Could not upload the 360° photo.',
    );
    _applied(tour, message: 'Scene added.');
  }

  Future<void> _rename(TourScene scene) async {
    final tour = await _sceneSheet(
      key: const Key('tour-rename-sheet'),
      heading: 'Rename scene',
      initialTitle: scene.title,
      submitLabel: 'Save title',
      submit: (title) => ref.read(propertyWorkspaceServiceProvider).updateTourScene(widget.propertyId, scene.id, title: title, kind: widget.kind),
      fallbackError: 'Could not rename the scene.',
    );
    _applied(tour, message: 'Scene renamed.');
  }

  /// Moves a scene one place; each scene whose place changed gets its new order.
  Future<void> _move(int from, int to) async {
    final scenes = [...?_tour?.scenes];
    if (to < 0 || to >= scenes.length) return;
    final moved = scenes.removeAt(from);
    scenes.insert(to, moved);
    final s = ref.read(propertyWorkspaceServiceProvider);
    await _run(() async {
      PropertyTour? latest;
      for (final (i, scene) in scenes.indexed) {
        if (scene.sortOrder != i) latest = await s.updateTourScene(widget.propertyId, scene.id, sortOrder: i, kind: widget.kind);
      }
      return latest ?? _tour!;
    }, errorText: 'Could not move the scene.');
  }

  Future<void> _delete(TourScene scene) async {
    final tour = await showActionSheet<PropertyTour>(
      context,
      key: const Key('tour-delete-sheet'),
      title: 'Delete this scene?',
      help: 'Its 360° photo is removed from the tour.',
      submitLabel: 'Delete scene',
      danger: true,
      submit: (_) => ref.read(propertyWorkspaceServiceProvider).deleteTourScene(widget.propertyId, scene.id, kind: widget.kind),
      fallbackError: 'Could not delete the scene.',
    );
    _applied(tour, message: 'Scene deleted.');
  }

  Future<void> _saveLink() async {
    FocusScope.of(context).unfocus();
    final link = _link.text.trim();
    final problem = _linkProblem(link);
    if (problem != null) {
      setState(() {
        _notice = null;
        _error = problem;
      });
      return;
    }
    await _run(() => ref.read(propertyWorkspaceServiceProvider).setTourLink(widget.propertyId, link, kind: widget.kind),
        errorText: 'Could not save the tour link.', message: link.isEmpty ? 'Tour link removed.' : 'Tour link saved.');
  }

  /// The server checks the host; here only that the link is a secure web address.
  static String? _linkProblem(String link) =>
      link.isNotEmpty && !link.toLowerCase().startsWith('https://') ? 'The tour link must start with https://' : null;

  Future<void> _clearLink() => _run(() => ref.read(propertyWorkspaceServiceProvider).setTourLink(widget.propertyId, null, kind: widget.kind),
      errorText: 'Could not remove the tour link.', message: 'Tour link removed.');

  Future<PropertyTour?> _sceneSheet({
    required Key key,
    required String heading,
    String initialTitle = '',
    String? fileName,
    required String submitLabel,
    required Future<PropertyTour> Function(String title) submit,
    required String fallbackError,
  }) {
    return showModalBottomSheet<PropertyTour>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppTheme.surfaceColor,
      builder: (_) => _SceneSheet(
        key: key,
        heading: heading,
        initialTitle: initialTitle,
        fileName: fileName,
        submitLabel: submitLabel,
        submit: submit,
        fallbackError: fallbackError,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final tour = _tour;
    if (tour == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InlineError(_error ?? 'Could not load the 360° tour.', key: const Key('tour-error')),
        TextButton(key: const Key('tour-retry'), onPressed: _load, child: const Text('Try again')),
      ]);
    }
    final scenes = tour.scenes;
    return Column(
      key: const Key('tour-editor'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Add 360° photos, one per room. A 360° photo is twice as wide as it is high (for example 6000 × 3000). Visitors look around the property from its page.',
          style: TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 12),
        if (scenes.isEmpty)
          const Text('No 360° photos yet.', key: Key('tour-empty'), style: TextStyle(color: AppTheme.textSecondary))
        else
          for (final (i, scene) in scenes.indexed) _sceneRow(scene, i, scenes.length),
        if (!_readOnly) ...[
          const SizedBox(height: 10),
          SecondaryAction(
            key: const Key('tour-add-scene'),
            label: _busy ? 'Please wait…' : 'Add a 360° photo',
            icon: LucideIcons.imagePlus,
            onPressed: _busy || scenes.length >= 30 ? null : _addScene,
          ),
        ],
        if (scenes.length >= 30) ...[
          const SizedBox(height: 6),
          const Text('A tour holds at most 30 scenes.', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
        ],
        const SizedBox(height: 20),
        const Text('Or link a tour hosted elsewhere',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        const SizedBox(height: 4),
        const Text('Kuula, Matterport, Momento360, CloudPano, Theasys, Panoee, TourMkr or a YouTube 360° video.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 10),
        TextField(
          key: const Key('tour-link'),
          controller: _link,
          enabled: !_busy && !_readOnly,
          keyboardType: TextInputType.url,
          decoration: orderField('Tour link').copyWith(hintText: 'https://kuula.co/share/…'),
        ),
        if (!_readOnly) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: SecondaryAction(
                key: const Key('tour-link-save'),
                label: 'Save link',
                icon: LucideIcons.link,
                onPressed: _busy ? null : _saveLink,
              ),
            ),
            if (tour.hasExternalUrl) ...[
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryAction(
                  key: const Key('tour-link-clear'),
                  label: 'Remove link',
                  danger: true,
                  onPressed: _busy ? null : _clearLink,
                ),
              ),
            ],
          ]),
        ],
        if (_error != null) ...[const SizedBox(height: 10), InlineError(_error!, key: const Key('tour-error'))],
        if (_notice != null) ...[const SizedBox(height: 10), InlineNotice(_notice!)],
      ],
    );
  }

  Widget _sceneRow(TourScene scene, int index, int count) {
    final url = scene.fullImageUrl;
    return Container(
      key: Key('tour-scene-${scene.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 96,
            height: 48,
            color: AppTheme.violet50,
            child: url == null
                ? const Icon(LucideIcons.rotate3d, color: AppTheme.textMuted)
                : netImage(url,
                    fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(LucideIcons.rotate3d, color: AppTheme.textMuted)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(scene.title.isEmpty ? 'Untitled scene' : scene.title,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
        ),
        if (!_readOnly) ...[
          _icon('tour-up-${scene.id}', LucideIcons.arrowUp, index == 0 ? null : () => _move(index, index - 1), tooltip: 'Move up'),
          _icon('tour-down-${scene.id}', LucideIcons.arrowDown, index == count - 1 ? null : () => _move(index, index + 1),
              tooltip: 'Move down'),
          _icon('tour-rename-${scene.id}', LucideIcons.pencil, () => _rename(scene), tooltip: 'Rename'),
          _icon('tour-delete-${scene.id}', LucideIcons.trash2, () => _delete(scene), tooltip: 'Delete', danger: true),
        ],
      ]),
    );
  }

  Widget _icon(String key, IconData icon, VoidCallback? onTap, {required String tooltip, bool danger = false}) => IconButton(
        key: Key(key),
        tooltip: trn(tooltip),
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 18, color: onTap == null || _busy ? AppTheme.textMuted : (danger ? AppTheme.error : AppTheme.primaryColorDark)),
        onPressed: _busy ? null : onTap,
      );
}

/// The sheet that names a scene: for a new 360° photo (with its file name) or a rename.
class _SceneSheet extends StatefulWidget {
  final String heading;
  final String initialTitle;
  final String? fileName;
  final String submitLabel;
  final Future<PropertyTour> Function(String title) submit;
  final String fallbackError;

  const _SceneSheet({
    super.key,
    required this.heading,
    required this.initialTitle,
    this.fileName,
    required this.submitLabel,
    required this.submit,
    required this.fallbackError,
  });

  @override
  State<_SceneSheet> createState() => _SceneSheetState();
}

class _SceneSheetState extends State<_SceneSheet> {
  late final _title = TextEditingController(text: widget.initialTitle);
  bool _busy = false;
  String? _fieldError;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final title = _title.text.trim();
    final problem = _titleProblem(title);
    if (problem != null) {
      setState(() => _fieldError = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fieldError = null;
    });
    try {
      final tour = await widget.submit(title);
      if (mounted) Navigator.pop(context, tour);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, widget.fallbackError));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String? _titleProblem(String title) {
    if (title.isEmpty) return 'Give the scene a title, for example Living room.';
    if (title.length > tourSceneTitleMax) return 'Keep the title to 80 characters or fewer.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.heading, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
            if (widget.fileName != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(LucideIcons.image, size: 16, color: AppTheme.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(widget.fileName!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.textSecondary)),
                ),
              ]),
            ],
            const SizedBox(height: 14),
            TextField(
              key: const Key('tour-scene-title'),
              controller: _title,
              enabled: !_busy,
              maxLength: tourSceneTitleMax,
              textCapitalization: TextCapitalization.sentences,
              decoration: orderField('Scene title *', error: _fieldError).copyWith(hintText: trn('Living room')),
            ),
            if (_error != null) ...[const SizedBox(height: 6), InlineError(_error!, key: const Key('tour-sheet-error'))],
            const SizedBox(height: 14),
            PrimaryAction(key: const Key('tour-scene-save'), label: widget.submitLabel, loading: _busy, onPressed: _go),
          ],
        ),
      ),
    );
  }
}
