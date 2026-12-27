import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/reservation_model.dart';
import 'package:housing_platform_mobile/features/exhibition/widgets/hall_map.dart';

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
          body: SizedBox(
            width: 420,
            height: 360,
            child: HallMap(booths: booths, onReveal: onReveal, focusedCode: focusedCode),
          ),
        ),
      );

  testWidgets('draws each booth and reveals the company when its booth is tapped', (tester) async {
    Booth? revealed;
    await tester.pumpWidget(host(onReveal: (b) => revealed = b));
    await tester.pumpAndSettle();

    expect(find.text('B101'), findsOneWidget);
    expect(find.text('A1'), findsOneWidget);

    await tester.tap(find.text('B101'));
    expect(revealed?.code, 'B101');
    expect(revealed?.exhibitorName, 'Dream Team Trading PLC');

    // An available booth holds no exhibitor, so tapping it reveals nothing.
    revealed = null;
    await tester.tap(find.text('A1'), warnIfMissed: false);
    expect(revealed, isNull);
  });
}
