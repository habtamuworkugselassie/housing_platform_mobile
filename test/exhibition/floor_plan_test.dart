import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/reservation_model.dart';
import 'package:housing_platform_mobile/features/exhibition/widgets/booth_picker.dart';

void main() {
  final booths = [
    const Booth(
      code: 'B101',
      block: 'B',
      col: 3,
      row: 1,
      boothType: 'PREMIUM',
      status: 'SOLD',
      exhibitorId: 'o1',
      exhibitorName: 'Dream Team Trading PLC',
      exhibitorSlug: 'dream-team',
    ),
    const Booth(code: 'A1', block: 'A', col: 1, row: 1, status: 'AVAILABLE'),
  ];

  Widget host({required void Function(Booth) onReveal, String? focusedCode}) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BoothPicker(booths: booths, readOnly: true, onReveal: onReveal, focusedCode: focusedCode),
          ),
        ),
      );

  testWidgets('a read-only booth a confirmed exhibitor holds is tappable and reports the reveal', (tester) async {
    Booth? revealed;
    await tester.pumpWidget(host(onReveal: (b) => revealed = b));

    await tester.tap(find.byKey(const Key('booth-B101')));
    expect(revealed?.code, 'B101');
    expect(revealed?.exhibitorName, 'Dream Team Trading PLC');

    // An available booth has no exhibitor, so tapping it reveals nothing.
    revealed = null;
    await tester.tap(find.byKey(const Key('booth-A1')), warnIfMissed: false);
    expect(revealed, isNull);
  });
}
