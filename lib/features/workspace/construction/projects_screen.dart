import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/models/construction_model.dart';
import '../../../core/models/order_model.dart' show orderMoney;
import '../../../core/providers/construction_provider.dart';
import '../../../core/providers/join_request_provider.dart';
import '../../../core/providers/seller_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/action_buttons.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../../../core/widgets/custom_back_button.dart';
import '../../../core/widgets/record_sections.dart';
import '../../orders/widgets/order_widgets.dart';
import '../widgets/workspace_widgets.dart';
import 'construction_widgets.dart';
import 'project_detail_screen.dart';

/// The company's construction projects, filtered by status, 20 at a time.
class ConstructionProjectsScreen extends ConsumerStatefulWidget {
  const ConstructionProjectsScreen({super.key});

  @override
  ConsumerState<ConstructionProjectsScreen> createState() => _ConstructionProjectsScreenState();
}

class _ConstructionProjectsScreenState extends ConsumerState<ConstructionProjectsScreen> {
  List<ConstructionProject>? _rows;
  String? _loadError;
  String? _moreError;
  String _status = '';
  int _page = 0;
  int _totalPages = 1;
  bool _loadingMore = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _moreError = null;
    });
    final status = _status;
    try {
      final page = await ref.read(constructionServiceProvider).projects(status: status.isEmpty ? null : status);
      if (mounted && status == _status) {
        setState(() {
          _rows = page.rows;
          _page = 0;
          _totalPages = page.totalPages;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = failureText(e, 'Could not load the projects.'));
    }
  }

  Future<void> _more() async {
    setState(() {
      _loadingMore = true;
      _moreError = null;
    });
    try {
      final page = await ref.read(constructionServiceProvider).projects(page: _page + 1, status: _status.isEmpty ? null : _status);
      if (mounted) {
        setState(() {
          _rows = [...?_rows, ...page.rows];
          _page++;
          _totalPages = page.totalPages;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _moreError = failureText(e, 'Could not load more projects.'));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _filter(String s) {
    setState(() {
      _status = s;
      _rows = null;
    });
    _load();
  }

  Future<void> _create() async {
    final created = await Navigator.push<ConstructionProject>(context, MaterialPageRoute(builder: (_) => const ProjectFormScreen()));
    if (created != null && mounted) {
      setState(() => _notice = 'Project "${created.name}" created.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    // Waiting for the company admin's approval: shown, nothing can be changed.
    final readOnly = ref.watch(myJoinRequestProvider).valueOrNull != null;
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        title: const Text('Projects'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      floatingActionButton: readOnly
          ? null
          : FloatingActionButton.extended(
              key: const Key('project-add'),
              onPressed: _create,
              icon: const Icon(LucideIcons.plus),
              label: const Text('New project'),
            ),
      body: Column(children: [
        const SizedBox(height: 8),
        PillChoices<String>(
          key: const Key('project-filter'),
          values: const ['', ...projectStatuses],
          selected: _status,
          label: (s) => s.isEmpty ? 'All' : enumLabel(s),
          onSelected: _filter,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _loadError != null && rows == null
              ? LoadErrorView(message: _loadError, onRetry: _load)
              : rows == null
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        children: [
                          if (_notice != null) ...[InlineNotice(_notice!), const SizedBox(height: 12)],
                          // The rows stay when they cannot be read again; the reader is told they may be out of date.
                          if (_loadError != null) ...[InlineError(_loadError!), const SizedBox(height: 12)],
                          if (rows.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 80),
                              child: EmptyView(icon: LucideIcons.hardHat, message: 'No projects found.'),
                            )
                          else
                            for (final p in rows) _row(p),
                          if (_moreError != null) InlineError(_moreError!),
                          if (rows.isNotEmpty && _page + 1 < _totalPages)
                            SecondaryAction(key: const Key('projects-more'), label: _loadingMore ? 'Loading…' : 'Show more', onPressed: _loadingMore ? null : _more),
                        ],
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _row(ConstructionProject p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: workspaceCard(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('project-${p.id}'),
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: p.id, initial: p)));
            if (mounted) _load();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary))),
                  const SizedBox(width: 8),
                  ConstructionStatusChip(p.status),
                ]),
                const SizedBox(height: 4),
                Text(
                  [
                    if (p.type != null) enumLabel(p.type),
                    if (p.place.isNotEmpty) p.place,
                    if (p.budget != null) 'Budget ${orderMoney(p.budget!, p.currency)}',
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                if (p.overallCompletionPercentage != null) ...[const SizedBox(height: 8), ProgressLine(p.overallCompletionPercentage!)],
                if (p.totalPhases != null && p.totalPhases! > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${p.completedPhases ?? 0} of ${p.totalPhases} phases completed',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Creates a project with the website's fields. Returns the new project.
class ProjectFormScreen extends ConsumerStatefulWidget {
  const ProjectFormScreen({super.key});

  @override
  ConsumerState<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends ConsumerState<ProjectFormScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _budget = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _country = TextEditingController(text: 'Ethiopia');
  String? _type;
  String _currency = 'ETB';
  DateTime? _start;
  DateTime? _end;
  bool _saving = false;
  String? _error;
  String? _nameError;
  String? _typeError;
  String? _budgetError;
  String? _endError;

  @override
  void dispose() {
    for (final c in [_name, _description, _budget, _address, _city, _country]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime? current) {
    final now = DateTime.now();
    return showDatePicker(context: context, initialDate: current ?? now, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 15));
  }

  Future<void> _save() async {
    final budget = parseAmount(_budget.text);
    setState(() {
      _nameError = _name.text.trim().isEmpty ? 'Enter a name.' : null;
      _typeError = _type == null ? 'Choose a type.' : null;
      _budgetError = _budget.text.trim().isNotEmpty && (budget == null || budget < 0) ? 'Enter an amount.' : null;
      _endError = _start != null && _end != null && _end!.isBefore(_start!) ? 'Not before the start date.' : null;
      _error = [_nameError, _typeError, _budgetError, _endError].any((e) => e != null) ? 'Please check the fields marked in red.' : null;
    });
    if (_error != null) return;
    setState(() => _saving = true);
    try {
      final org = await ref.read(myOrganizationProvider.future).catchError((Object _) => null);
      final created = await ref.read(constructionServiceProvider).createProject(ProjectRequest(
            name: _name.text.trim(),
            description: _description.text.trim(),
            type: _type!,
            currency: _currency,
            budget: budget,
            startDate: _start == null ? null : isoDay(_start!),
            plannedEndDate: _end == null ? null : isoDay(_end!),
            locationAddress: _address.text.trim(),
            locationCity: _city.text.trim(),
            locationCountry: _country.text.trim(),
            companyId: org?.id,
          ));
      if (mounted) Navigator.pop(context, created);
    } catch (e) {
      if (mounted) setState(() => _error = failureText(e, 'Could not create the project. Please try again.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _date(String key, String label, DateTime? value, ValueChanged<DateTime> onPicked, {String? error}) {
    return InkWell(
      key: Key(key),
      onTap: _saving
          ? null
          : () async {
              final d = await _pick(value);
              if (d != null) onPicked(d);
            },
      child: InputDecorator(
        decoration: orderField(label, error: error),
        child: Text(value == null ? 'Choose a date' : shortDay(value), style: TextStyle(color: value == null ? AppTheme.textMuted : AppTheme.textPrimary)),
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
        title: const Text('New project'),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(key: const Key('project-name'), controller: _name, enabled: !_saving, decoration: orderField('Project name *', error: _nameError)),
          const SizedBox(height: 12),
          TextField(controller: _description, enabled: !_saving, minLines: 2, maxLines: 5, decoration: orderField('Description')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('project-type'),
            initialValue: _type,
            isExpanded: true,
            decoration: orderField('Type *', error: _typeError),
            items: [for (final t in projectTypes) DropdownMenuItem(value: t, child: Text(enumLabel(t)))],
            onChanged: _saving ? null : (v) => setState(() => _type = v),
          ),
          const SectionTitle('Budget'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 110,
              child: DropdownButtonFormField<String>(
                initialValue: _currency,
                decoration: orderField('Currency'),
                items: const [DropdownMenuItem(value: 'ETB', child: Text('ETB')), DropdownMenuItem(value: 'USD', child: Text('USD'))],
                onChanged: _saving ? null : (v) => setState(() => _currency = v ?? _currency),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('project-budget'),
                controller: _budget,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: orderField('Budget', error: _budgetError),
              ),
            ),
          ]),
          const SectionTitle('Dates'),
          _date('project-start', 'Start date', _start, (d) => setState(() => _start = d)),
          const SizedBox(height: 12),
          _date('project-end', 'Planned end date', _end, (d) => setState(() => _end = d), error: _endError),
          const SectionTitle('Location'),
          TextField(controller: _address, enabled: !_saving, decoration: orderField('Address')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(key: const Key('project-city'), controller: _city, enabled: !_saving, decoration: orderField('City'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _country, enabled: !_saving, decoration: orderField('Country'))),
          ]),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: InlineError(_error!)),
          BottomActionBar(children: [
            PrimaryAction(key: const Key('project-save'), label: 'Create the project', loading: _saving, onPressed: readOnly ? null : _save),
          ]),
        ],
      ),
    );
  }
}
