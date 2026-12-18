import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/expo_model.dart';
import 'package:housing_platform_mobile/core/models/live_broadcast_model.dart';
import 'package:housing_platform_mobile/core/network/api_client.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/providers/auth_provider.dart';
import 'package:housing_platform_mobile/core/services/exhibition_service.dart';
import 'package:housing_platform_mobile/core/services/live_service.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/exhibitors_screen.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/live_broadcasts_screen.dart';
import 'package:housing_platform_mobile/features/exhibition/screens/visitor_badge_screen.dart';

class FakeExpo extends ExhibitionService {
  FakeExpo() : super(ApiClient());
  Object? failure;
  VisitorBadge? known;
  final List<Map<String, dynamic>> registrations = [];

  @override
  Future<List<ExhibitorCard>> getExhibitors() async => const [
        ExhibitorCard(organizationId: 'o1', name: 'Merit Properties PLC', organizationType: 'REAL_ESTATE_COMPANY', city: 'Addis Ababa', packageType: 'PLATINUM', boothCodes: ['C101', 'C102']),
        ExhibitorCard(organizationId: 'o2', name: 'Awash Bank', organizationType: 'BANK', city: 'Addis Ababa', packageType: 'GOLD', boothCodes: ['A3']),
        ExhibitorCard(organizationId: 'o3', name: 'Abay Cement', organizationType: 'SUPPLIER', city: 'Dejen'),
      ];

  @override
  Future<VisitorBadge> registerVisitor({
    required String fullName,
    required String email,
    String? phone,
    String? organization,
    required String visitorType,
    String? interests,
  }) async {
    if (failure != null) throw failure!;
    registrations.add({'fullName': fullName, 'email': email, 'visitorType': visitorType});
    return VisitorBadge(code: 'EBC-7K2M', fullName: fullName, visitorType: visitorType);
  }

  @override
  Future<VisitorBadge> getBadge(String code) async => known ?? (throw Exception('offline'));
}

class MemoryBadgeStore extends VisitorBadgeStore {
  MemoryBadgeStore([this.code]) : super(const FlutterSecureStorage());
  String? code;
  @override
  Future<String?> read() async => code;
  @override
  Future<void> save(String value) async => code = value;
}

class FakeLive extends LiveService {
  FakeLive() : super(ApiClient());
  List<LiveBroadcast> live = [];
  List<LiveBroadcast> replays = [];
  bool replaysFail = false;
  @override
  Future<List<LiveBroadcast>> listLive() async => live;
  @override
  Future<List<LiveBroadcast>> listReplays() async => replaysFail ? throw Exception('offline') : replays;
  final reports = <Map<String, String?>>[];
  String? reportFails;
  @override
  Future<void> reportBroadcast(String id, {required String reason, String? details}) async {
    if (reportFails != null) throw Exception(reportFails);
    reports.add({'id': id, 'reason': reason, 'details': details});
  }
}

Future<void> pump(WidgetTester tester, Widget screen, {FakeExpo? expo, MemoryBadgeStore? store, FakeLive? live}) async {
  tester.view.physicalSize = const Size(1080, 4200);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      exhibitionServiceProvider.overrideWithValue(expo ?? FakeExpo()),
      visitorBadgeStoreProvider.overrideWithValue(store ?? MemoryBadgeStore()),
      liveServiceProvider.overrideWithValue(live ?? FakeLive()),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('exhibitor labels', () {
    const e = ExhibitorCard(organizationId: 'o', name: 'n', packageType: 'PLATINUM', boothCodes: ['C101', 'C102']);
    expect(e.tierLabel, 'Platinum');
    expect(e.boothLabel, 'Booths C101, C102');
    expect(const ExhibitorCard(organizationId: 'o', name: 'n', boothCodes: ['A3']).boothLabel, 'Booth A3');
    expect(const ExhibitorCard(organizationId: 'o', name: 'n').boothLabel, isNull);
    expect(const VisitorBadge(code: 'EBC 7/K', fullName: 'x').qrUrl, endsWith('/visitors/EBC%207%2FK/qr?size=440'));
  });

  testWidgets('exhibitors: booths and tier are shown; search and sector narrow the list', (tester) async {
    await pump(tester, const ExhibitorsScreen());
    expect(find.text('Merit Properties PLC'), findsOneWidget);
    expect(find.text('Booths C101, C102'), findsOneWidget);
    expect(find.text('Platinum'), findsOneWidget);
    await tester.ensureVisible(find.text('Bank'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    expect(find.text('Awash Bank'), findsOneWidget);
    expect(find.text('Merit Properties PLC'), findsNothing);
    await tester.ensureVisible(find.text('All'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'dejen');
    await tester.pump();
    expect(find.text('Abay Cement'), findsOneWidget);
    expect(find.text('Awash Bank'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No exhibitor matches your search.'), findsOneWidget);
  });

  group('visitor badge', () {
    testWidgets('registers, shows the badge and remembers it on this phone', (tester) async {
      final expo = FakeExpo();
      final store = MemoryBadgeStore();
      await pump(tester, const VisitorBadgeScreen(), expo: expo, store: store);
      await tester.tap(find.byKey(const Key('visitor-submit')));
      await tester.pump();
      expect(find.text('Enter your full name.'), findsOneWidget);
      expect(expo.registrations, isEmpty);

      await tester.enterText(find.byKey(const Key('visitor-name')), 'Abebe Kebede');
      await tester.enterText(find.byKey(const Key('visitor-email')), 'abebe@example.com');
      await tester.tap(find.byKey(const Key('visitor-submit')));
      await tester.pumpAndSettle();
      expect(expo.registrations.single, {'fullName': 'Abebe Kebede', 'email': 'abebe@example.com', 'visitorType': 'HOMEBUYER'});
      expect(find.byKey(const Key('visitor-badge')), findsOneWidget);
      expect(find.text('EBC-7K2M'), findsOneWidget);
      expect(store.code, 'EBC-7K2M');
    });

    testWidgets('a phone that already registered opens on its badge', (tester) async {
      final expo = FakeExpo()..known = const VisitorBadge(code: 'EBC-7K2M', fullName: 'Abebe Kebede', status: 'CHECKED_IN');
      await pump(tester, const VisitorBadgeScreen(), expo: expo, store: MemoryBadgeStore('EBC-7K2M'));
      expect(find.byKey(const Key('visitor-badge')), findsOneWidget);
      expect(find.text('Checked in. Welcome to the expo.'), findsOneWidget);
      expect(find.byKey(const Key('visitor-submit')), findsNothing);
    });

    testWidgets('a failure is shown in the form and what was typed is kept', (tester) async {
      final expo = FakeExpo()..failure = const ApiException('Registration is closed.');
      await pump(tester, const VisitorBadgeScreen(), expo: expo);
      await tester.enterText(find.byKey(const Key('visitor-name')), 'Abebe Kebede');
      await tester.enterText(find.byKey(const Key('visitor-email')), 'abebe@example.com');
      await tester.tap(find.byKey(const Key('visitor-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Registration is closed.'), findsOneWidget);
      expect(find.text('Abebe Kebede'), findsOneWidget);
      expect(find.byKey(const Key('visitor-badge')), findsNothing);
    });
  });

  group('live tab', () {
    const replay = LiveBroadcast(id: 'r1', title: 'Opening ceremony', broadcasterName: 'Organizers', status: 'ENDED', recordingUrl: '/api/v1/uploads/live/r1.mp4');

    testWidgets('replays are listed when nobody is live', (tester) async {
      await pump(tester, const LiveBroadcastsScreen(showBackButton: false), live: FakeLive()..replays = [replay]);
      expect(find.text('Replays'), findsOneWidget);
      expect(find.byKey(const Key('replay-r1')), findsOneWidget);
      expect(find.text('No live streams right now'), findsNothing);
    });

    testWidgets('a replay can be reported: a reason is required, and the report is sent', (tester) async {
      final live = FakeLive()..replays = [replay];
      await pump(tester, const LiveBroadcastsScreen(showBackButton: false), live: live);
      await tester.tap(find.byKey(const Key('report-replay-r1')));
      await tester.pumpAndSettle();
      expect(find.text('Report this broadcast'), findsOneWidget);

      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pump();
      expect(find.text('Choose a reason.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('report-reason-OTHER')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pump();
      expect(find.text('Tell us what is wrong with this broadcast.'), findsOneWidget);
      expect(live.reports, isEmpty);

      await tester.enterText(find.byKey(const Key('report-details')), 'Shows a fake offer');
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();
      expect(live.reports.single, {'id': 'r1', 'reason': 'OTHER', 'details': 'Shows a fake offer'});
      expect(find.text('Thank you. Your report was sent.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('report-done')));
      await tester.pumpAndSettle();
      expect(find.text('Report this broadcast'), findsNothing);
    });

    testWidgets('a report the server refuses shows its message in the form', (tester) async {
      final live = FakeLive()
        ..replays = [replay]
        ..reportFails = 'You have sent several reports already. We are looking at them.';
      await pump(tester, const LiveBroadcastsScreen(showBackButton: false), live: live);
      await tester.tap(find.byKey(const Key('report-replay-r1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-reason-HARASSMENT')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('report-send')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-error')), findsOneWidget);
      expect(find.text('Report this broadcast'), findsOneWidget);
    });

    testWidgets('with no live stream and no replay the empty state stays; a replay failure does not break the tab', (tester) async {
      await pump(tester, const LiveBroadcastsScreen(showBackButton: false), live: FakeLive()..replaysFail = true);
      expect(find.text('No live streams right now'), findsOneWidget);
      expect(find.text('Replays'), findsNothing);
    });
  });
}
