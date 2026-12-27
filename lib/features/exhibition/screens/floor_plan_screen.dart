import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/i18n.dart';
import '../../../core/i18n/text.dart';
import '../../../core/models/reservation_model.dart';
import '../../../core/providers/reservation_provider.dart';
import '../../../core/widgets/browse_widgets.dart';
import '../widgets/booth_picker.dart';

/// The Expo hall's floor plan for a visitor: the booths, their blocks and the fixtures, read-only
/// (nothing is pickable here). Mirrors the website's public floor plan. The booths carry a code,
/// type and status, not the exhibitor's name.
class FloorPlanScreen extends ConsumerStatefulWidget {
  const FloorPlanScreen({super.key});

  @override
  ConsumerState<FloorPlanScreen> createState() => _FloorPlanScreenState();
}

class _FloorPlanScreenState extends ConsumerState<FloorPlanScreen> {
  BoothMapData? _data;
  bool _loading = false;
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
      final data = await ref.read(reservationServiceProvider).boothMap();
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: const Text('Floor plan')),
      body: _loading && data == null
          ? const Center(child: CircularProgressIndicator())
          : _failed && data == null
              ? LoadErrorView(message: 'Could not load the floor plan.', onRetry: _load)
              : data == null
                  ? const SizedBox.shrink()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                            '${data.availableCount} / ${data.totalCount} ${tr('booths free')}',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Addis Convention Center',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 12),
                          BoothPicker(booths: data.booths, readOnly: true),
                        ],
                      ),
                    ),
    );
  }
}
