import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/providers/root_tab_provider.dart';
import 'package:housing_platform_mobile/core/theme/theme.dart';
import 'package:housing_platform_mobile/core/widgets/brand.dart';
import 'package:housing_platform_mobile/core/widgets/custom_bottom_nav.dart';
import 'package:housing_platform_mobile/core/update/app_update.dart';

void main() {
  _buildNumberTests();
  Widget wrap(Widget child) => MaterialApp(theme: AppTheme.lightTheme, home: Scaffold(body: child));

  testWidgets('brand primitives render their copy', (tester) async {
    await tester.pumpWidget(wrap(const Column(children: [
      EyebrowPill('Ethio Build Connect Expo'),
      SectionHeader(eyebrow: 'Properties', title: 'Explore', subtitle: 'Browse every listing'),
      TierBadge('Exclusive', gold: true),
    ])));
    expect(find.text('ETHIO BUILD CONNECT EXPO'), findsOneWidget);
    expect(find.text('PROPERTIES'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Browse every listing'), findsOneWidget);
    expect(find.text('EXCLUSIVE'), findsOneWidget);
  });

  testWidgets('gold button fires and shows a spinner while loading', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(GoldButton(label: 'Register', onPressed: () => taps++)));
    await tester.tap(find.text('Register'));
    expect(taps, 1);

    await tester.pumpWidget(wrap(GoldButton(label: 'Register', loading: true, onPressed: () => taps++)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Register'), findsNothing);
  });

  testWidgets('bottom nav shows four public tabs and Profile when signed in', (tester) async {
    int? tapped;
    await tester.pumpWidget(wrap(CustomBottomNavBar(currentIndex: 0, isAuthenticated: false, onTap: (i) => tapped = i)));
    for (final label in ['Home', 'Marketplace', 'Directory', 'Live']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Profile'), findsNothing);
    // The tabs the separation replaced are gone.
    for (final label in ['Explore', 'Enquiry', 'Saved']) {
      expect(find.text(label), findsNothing);
    }
    await tester.tap(find.text('Marketplace'));
    expect(tapped, RootTab.marketplace);
    await tester.tap(find.text('Directory'));
    expect(tapped, RootTab.directory);
    await tester.tap(find.text('Live'));
    expect(tapped, RootTab.live);

    await tester.pumpWidget(wrap(CustomBottomNavBar(currentIndex: 4, isAuthenticated: true, onTap: (i) => tapped = i)));
    await tester.tap(find.text('Profile'));
    expect(tapped, RootTab.profile);
  });

  testWidgets('theme buttons are pills', (tester) async {
    await tester.pumpWidget(wrap(ElevatedButton(onPressed: () {}, child: const Text('Go'))));
    final style = tester.widget<ElevatedButton>(find.byType(ElevatedButton)).style ??
        Theme.of(tester.element(find.byType(ElevatedButton))).elevatedButtonTheme.style!;
    expect(style.shape?.resolve({}), isA<StadiumBorder>());
  });
}

// Sideload builds carry Flutter's per-ABI versionCode offset; the update check compares
// against the pubspec build number, so the offset has to be stripped.
void _buildNumberTests() {
  test('per-ABI versionCode maps back to the pubspec build number', () {
    expect(AppUpdateChecker.flutterBuildNumber(2006), 6);
    expect(AppUpdateChecker.flutterBuildNumber(1006), 6);
    expect(AppUpdateChecker.flutterBuildNumber(6), 6);
    expect(AppUpdateChecker.flutterBuildNumber(0), 0);
  });
}
