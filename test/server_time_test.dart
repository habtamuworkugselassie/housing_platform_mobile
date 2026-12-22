import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:housing_platform_mobile/core/utils/server_time.dart';

void main() {
  test('a moment from the server is the same instant whatever zone it is written in', () {
    final utc = DateTime.utc(2026, 12, 22, 16, 47, 38);
    expect(serverTime('2026-12-22T16:47:38Z')!.toUtc(), utc);
    expect(serverTime('2026-12-22T16:47:38')!.toUtc(), utc, reason: 'no zone is UTC');
    expect(serverTime('2026-12-22T19:47:38+03:00')!.toUtc(), utc);
    expect(serverTime('2026-12-22T16:47:38Z')!.isUtc, isFalse, reason: 'shown on the phone clock');
    expect(serverTime(null), isNull);
    expect(serverTime(''), isNull);
    expect(serverTime('nonsense'), isNull);
  });

  test('a date with no time stays that calendar day', () {
    final day = serverTime('2027-02-20')!;
    expect([day.year, day.month, day.day], [2027, 2, 20]);
  });

  test('a moment chosen on the phone is sent as UTC and reads back the same', () {
    final chosen = DateTime(2026, 12, 22, 19, 47);
    expect(sendTime(chosen), endsWith('Z'));
    expect(serverTime(sendTime(chosen)), chosen);
  });

  test('no screen or model reads a time from the server by itself', () {
    final faults = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.endsWith('server_time.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        // A calendar date (yyyy-mm-dd) held in a field named ...Date may be parsed where it is.
        if (RegExp(r'DateTime\.(try)?[pP]arse\(').hasMatch(line) && !RegExp(r'Date\b').hasMatch(line)) {
          faults.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(faults, isEmpty, reason: 'use serverTime() from core/utils/server_time.dart');
  });
}
