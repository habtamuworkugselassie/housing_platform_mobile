import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/models/property_model.dart';
import '../../core/providers/property_provider.dart';
import '../../core/providers/saved_properties_provider.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/browse_widgets.dart';
import '../../core/widgets/custom_back_button.dart';
import '../marketplace/widgets/property_card.dart';
import '../property/screens/property_detail_screen.dart';

/// The properties saved on this phone. Each is read fresh, so a price or status change shows;
/// one that can no longer be read (sold and removed, or offline) is left out of the list.
class SavedPropertiesScreen extends ConsumerStatefulWidget {
  const SavedPropertiesScreen({super.key});

  @override
  ConsumerState<SavedPropertiesScreen> createState() => _SavedPropertiesScreenState();
}

class _SavedPropertiesScreenState extends ConsumerState<SavedPropertiesScreen> {
  final Map<String, PropertyModel> _loaded = {};
  final Set<String> _tried = {};
  bool _loading = false;

  /// Reads the saved properties that have not been read yet. The ids can arrive after this page
  /// opens (they are read from the phone's storage), so this runs whenever they change.
  Future<void> _load({bool again = false}) async {
    if (again) _tried.clear();
    final ids = ref.read(savedPropertiesProvider).where((id) => !_tried.contains(id)).toList();
    if (ids.isEmpty) return;
    _tried.addAll(ids);
    setState(() => _loading = true);
    final service = ref.read(propertyServiceProvider);
    await Future.wait(ids.map((id) async {
      try {
        _loaded[id] = await service.getPropertyById(id);
      } catch (_) {}
    }));
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    // Watching the ids means un-saving a card removes it at once.
    final ids = ref.watch(savedPropertiesProvider);
    if (ids.any((id) => !_tried.contains(id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
    final properties = [for (final id in ids) if (_loaded[id] != null) _loaded[id]!];
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: const CustomBackButton(),
        backgroundColor: AppTheme.scaffoldBackgroundColor,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(again: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const SectionHeader(
              eyebrow: 'Saved',
              title: 'Saved properties',
              subtitle: 'Kept on this phone. Tap the heart on a property to add or remove it.',
            ),
            const SizedBox(height: 16),
            if ((_loading || ids.any((id) => !_tried.contains(id))) && properties.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()))
            else if (ids.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: EmptyView(icon: LucideIcons.heart, message: 'Nothing saved yet.\nTap the heart on a property to keep it here.'),
              )
            else if (properties.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: LoadErrorView(message: 'Could not load your saved properties.', onRetry: () => _load(again: true)),
              )
            else
              for (final property in properties)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PropertyCard(
                    property: property,
                    isHorizontal: false,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PropertyDetailScreen(property: property))),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
