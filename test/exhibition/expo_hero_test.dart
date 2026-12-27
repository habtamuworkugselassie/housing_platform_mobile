import 'package:flutter/material.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housing_platform_mobile/core/theme/theme.dart';
import 'package:housing_platform_mobile/features/exhibition/widgets/exhibition_info_section.dart';

/// Guards the Expo hero's "View floor plan" button. The app theme fills every OutlinedButton with a
/// white background, so on the violet hero a white-labelled button rendered as a blank white pill.
/// The button must therefore override the fill to transparent.
void main() {
  test('the app theme fills OutlinedButtons (the condition that made the hero button invisible)', () {
    final themeBg = AppTheme.lightTheme.outlinedButtonTheme.style?.backgroundColor?.resolve({});
    expect(themeBg, isNotNull);
    expect(themeBg, isNot(Colors.transparent),
        reason: 'the theme default is a solid fill, so a white-labelled OutlinedButton on a dark surface must set its own transparent background');
  });

  testWidgets('the hero "View floor plan" button sets a transparent background and white label', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1600)); // wide, so the hero's rows don't overflow in the test harness
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: SingleChildScrollView(child: ExhibitionInfoSection())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final finder = find.widgetWithText(OutlinedButton, 'View floor plan');
    expect(finder, findsOneWidget);
    final style = tester.widget<OutlinedButton>(finder).style!;
    expect(style.backgroundColor?.resolve({}), Colors.transparent, reason: 'must not inherit the theme white fill');
    expect(style.foregroundColor?.resolve({}), Colors.white, reason: 'the label and icon stay white on the violet hero');
  });
}
