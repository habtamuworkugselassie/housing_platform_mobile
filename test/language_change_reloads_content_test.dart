import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Public content comes from the server in the reader's language, so what the app keeps of it must
/// be read again when the language changes; otherwise it stays in the old language until restart.
void main() {
  const holders = {
    'lib/core/providers/property_provider.dart': ['propertyProvider', 'explorePropertyProvider'],
    'lib/core/providers/market_provider.dart': ['marketCategoriesProvider', 'marketSummaryProvider'],
    'lib/core/providers/sponsorship_provider.dart': ['exclusiveSponsorSlidesProvider', 'premiumSponsorSlidesProvider'],
    'lib/features/directory/screens/directory_screen.dart': ['directorySponsorsProvider'],
  };

  holders.forEach((path, names) {
    for (final name in names) {
      test('$name is read again when the language changes', () {
        final source = File(path).readAsStringSync();
        final start = source.indexOf('final $name = ');
        expect(start, greaterThanOrEqualTo(0), reason: '$name is not in $path');
        final body = source.substring(start, source.indexOf('});', start));
        expect(body, contains('ref.watch(languageProvider)'));
      });
    }
  });
}
