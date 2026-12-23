import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/sponsored_organization_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/sponsorship_service.dart';
import 'package:housing_platform_mobile/core/widgets/logo_draw.dart';
import 'package:housing_platform_mobile/features/splash/screens/splash_screen.dart';
import 'package:dio/dio.dart';

/// The opening screen draws the company's logo, then the logos of the top sponsors, one after the
/// other. Which sponsors those are is the server's answer, not a choice made in the app.
class _Sponsors extends SponsorshipService {
  final List<SponsoredOrganizationModel> onSplash;
  _Sponsors(this.onSplash) : super(ApiClient());

  @override
  Future<List<SponsoredOrganizationModel>> getSplashOrganizations() async => onSplash;
}

/// A server that answers each address with what the test gives it, and notes what was asked.
class _Server extends ApiClient {
  final Map<String, Object> answers;
  final asked = <String>[];
  _Server(this.answers);

  @override
  Future<Response> getContent(String path, {Map<String, dynamic>? queryParameters}) async {
    asked.add(path);
    final answer = answers[path];
    if (answer == null) throw Exception('404');
    return Response(requestOptions: RequestOptions(path: path), data: answer, statusCode: 200);
  }
}

Widget _splash(List<SponsoredOrganizationModel> sponsors, {bool still = false}) => ProviderScope(
      overrides: [sponsorshipServiceProvider.overrideWithValue(_Sponsors(sponsors))],
      child: MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: const SplashScreen(),
          ),
        ),
      ),
    );

void main() {
  const sponsors = [
    SponsoredOrganizationModel(id: '1', name: 'Exclusive Co', sponsorshipType: 'EXCLUSIVE'),
    SponsoredOrganizationModel(id: '2', name: 'Platinum Co', sponsorshipType: 'PLATINUM'),
    SponsoredOrganizationModel(id: '3', name: 'Premium Co', sponsorshipType: 'PLATINUM'),
  ];

  double uncovered(WidgetTester tester, int index) {
    final clip = tester.widget<ClipRect>(
        find.descendant(of: find.byType(DrawnIn).at(index), matching: find.byType(ClipRect)));
    return clip.clipper!.getClip(const Size(100, 100)).width;
  }

  testWidgets('the logo is drawn first, then each sponsor in turn', (tester) async {
    await tester.pumpWidget(_splash(sponsors));
    await tester.pump();

    expect(find.byType(BrandLogoDraw), findsOneWidget);
    expect(find.bySemanticsLabel('Ethio Build Connect'), findsOneWidget);
    expect(find.byType(DrawnIn), findsNWidgets(3));
    expect(find.text('Exclusive Co'), findsOneWidget);
    expect(find.text('Premium Co'), findsOneWidget);

    // While the logo is being drawn no sponsor shows yet.
    await tester.pump(const Duration(milliseconds: 600));
    expect(uncovered(tester, 0), 0);

    // Then the first is ahead of the last.
    await tester.pump(const Duration(milliseconds: 1250));
    expect(uncovered(tester, 0), greaterThan(uncovered(tester, 2)));

    // And all are shown well before the screen closes itself.
    await tester.pump(const Duration(milliseconds: 1200));
    for (var i = 0; i < 3; i++) {
      expect(uncovered(tester, i), 100);
    }

    // Let the screen's own timer end.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nothing moves for a reader who asked for less motion', (tester) async {
    await tester.pumpWidget(_splash(sponsors, still: true));
    await tester.pump();

    expect(uncovered(tester, 0), 100);
    expect(uncovered(tester, 2), 100);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with no top sponsor the logo stands alone', (tester) async {
    await tester.pumpWidget(_splash(const []));
    await tester.pump();

    expect(find.byType(BrandLogoDraw), findsOneWidget);
    expect(find.byType(DrawnIn), findsNothing);
    expect(find.text('Enter'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('the server names the sponsors; an older server is asked for the Exclusive ones', () async {
    final current = _Server({
      '/sponsorships/splash-organizations': [
        {'id': '1', 'name': 'Exclusive Co', 'sponsorshipType': 'EXCLUSIVE'},
        {'id': '2', 'name': 'Platinum Co', 'sponsorshipType': 'PLATINUM'},
      ],
    });
    expect((await SponsorshipService(current).getSplashOrganizations()).map((o) => o.name),
        ['Exclusive Co', 'Platinum Co']);

    final older = _Server({
      '/sponsorships/exclusive-organizations': [
        {'id': '1', 'name': 'Exclusive Co', 'sponsorshipType': 'EXCLUSIVE'},
      ],
    });
    expect((await SponsorshipService(older).getSplashOrganizations()).map((o) => o.name), ['Exclusive Co']);
    expect(older.asked, ['/sponsorships/splash-organizations', '/sponsorships/exclusive-organizations']);
  });
}
