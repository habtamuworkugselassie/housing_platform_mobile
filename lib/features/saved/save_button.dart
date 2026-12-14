import 'package:housing_platform_mobile/core/i18n/i18n.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:housing_platform_mobile/core/i18n/text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/saved_properties_provider.dart';
import '../../core/theme/theme.dart';

/// The heart on a property: filled and red once saved. Saving needs no account.
class SaveButton extends ConsumerWidget {
  final String propertyId;
  final double size;

  /// A white disc behind the heart, for use over a photo.
  final bool onPhoto;
  const SaveButton({super.key, required this.propertyId, this.size = 20, this.onPhoto = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedPropertiesProvider).contains(propertyId);
    final button = IconButton(
      key: Key('save-$propertyId'),
      tooltip: trn(saved ? 'Remove from saved' : 'Save'),
      constraints: const BoxConstraints(),
      padding: const EdgeInsets.all(8),
      icon: Icon(saved ? Icons.favorite : LucideIcons.heart, size: size, color: saved ? AppTheme.error : AppTheme.textSecondary),
      onPressed: () {
        final nowSaved = ref.read(savedPropertiesProvider.notifier).toggle(propertyId);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(nowSaved ? 'Saved. Find it under the heart at the top.' : 'Removed from saved.'),
          ));
      },
    );
    if (!onPhoto) return button;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4)],
      ),
      child: button,
    );
  }
}
