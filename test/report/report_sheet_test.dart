import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/models/review_model.dart';
import 'package:housing_platform_mobile/core/network/api_exceptions.dart';
import 'package:housing_platform_mobile/core/services/report_service.dart';
import 'package:housing_platform_mobile/core/widgets/record_sections.dart';
import 'package:housing_platform_mobile/core/widgets/report_sheet.dart';

/// Both app stores require a way to report what other people wrote or broadcast, and that the
/// reported thing leaves the reporter's sight.
class _Reports implements ReportService {
  final Object? failure;
  final sent = <Map<String, String?>>[];
  _Reports({this.failure});
  @override
  Future<void> send({required ReportTarget target, required String targetId, String? title, required String reason, String? details}) async {
    if (failure != null) throw failure!;
    sent.add({'target': target.apiName, 'id': targetId, 'title': title, 'reason': reason, 'details': details});
  }
}

class _Memory extends HiddenContentStore {
  List<String> kept = [];
  @override
  Future<List<String>> read() async => kept;
  @override
  Future<void> write(List<String> keys) async => kept = keys;
}

Widget _app(_Reports reports, Widget child, [_Memory? memory]) => ProviderScope(
      overrides: [
        reportServiceProvider.overrideWithValue(reports),
        hiddenContentStoreProvider.overrideWithValue(memory ?? _Memory()),
      ],
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
    );

ReviewModel _review(String id, String comment) =>
    ReviewModel(id: id, userId: 'u-$id', userName: 'Abebe', rating: 4, comment: comment, createdAt: DateTime(2026, 12, 1));

void main() {
  testWidgets('a report needs a reason, then is sent with the details and confirmed', (tester) async {
    final reports = _Reports();
    await tester.pumpWidget(_app(reports, const ReportForm(target: ReportTarget.listing, targetId: 'rebar-12', title: 'Rebar 12mm')));

    await tester.tap(find.byKey(const Key('report-send')));
    await tester.pump();
    expect(find.byKey(const Key('report-reason-error')), findsOneWidget);
    expect(reports.sent, isEmpty);

    await tester.tap(find.byKey(const Key('report-reason-FRAUD')));
    await tester.enterText(find.byKey(const Key('report-details')), 'Asks for payment outside the app.');
    await tester.tap(find.byKey(const Key('report-send')));
    await tester.pumpAndSettle();

    expect(reports.sent.single, {
      'target': 'LISTING',
      'id': 'rebar-12',
      'title': 'Rebar 12mm',
      'reason': 'FRAUD',
      'details': 'Asks for payment outside the app.',
    });
    expect(find.byKey(const Key('report-sent')), findsOneWidget);
  });

  testWidgets('"Something else" is not sent with nothing written: it tells the admin nothing', (tester) async {
    final reports = _Reports();
    await tester.pumpWidget(_app(reports, const ReportForm(target: ReportTarget.organization, targetId: 'o1', title: 'Abay')));
    await tester.tap(find.byKey(const Key('report-reason-OTHER')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-send')));
    await tester.pump();
    expect(find.byKey(const Key('report-error')), findsOneWidget);
    expect(find.byKey(const Key('report-sent')), findsNothing);

    await tester.enterText(find.byKey(const Key('report-details')), 'The phone number belongs to someone else.');
    await tester.tap(find.byKey(const Key('report-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('report-sent')), findsOneWidget);
  });

  testWidgets('a failure is shown in the form, which stays open to try again', (tester) async {
    final reports = _Reports(failure: const ApiException('Rate limit exceeded.'));
    await tester.pumpWidget(_app(reports, const ReportForm(target: ReportTarget.organization, targetId: 'o1', title: 'Abay')));
    await tester.tap(find.byKey(const Key('report-reason-SPAM')));
    await tester.tap(find.byKey(const Key('report-send')));
    await tester.pumpAndSettle();
    expect(find.text('Rate limit exceeded.'), findsOneWidget);
    expect(find.byKey(const Key('report-sent')), findsNothing);
    expect(find.byKey(const Key('report-send')), findsOneWidget);
  });

  testWidgets('a reported review disappears for the person who reported it, and stays gone', (tester) async {
    final reports = _Reports();
    final memory = _Memory();
    Future<List<ReviewModel>> load() async => [_review('r1', 'Great builder.'), _review('r2', 'Insulting words.')];
    await tester.pumpWidget(_app(reports, ReviewsSection(load: load, submit: (_, __) async {}), memory));
    await tester.pumpAndSettle();
    expect(find.text('Insulting words.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('report-review-r2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('report-reason-OFFENSIVE')));
    await tester.tap(find.byKey(const Key('report-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(reports.sent.single['target'], 'REVIEW');
    expect(reports.sent.single['id'], 'r2');
    expect(find.text('Insulting words.'), findsNothing);
    expect(find.text('Great builder.'), findsOneWidget);
    // Remembered on the phone, so it is still hidden after the app restarts.
    expect(memory.kept, ['REVIEW:r2']);
  });
}
