/// Time in the app: the phone's own time (the owner, 2026-12-22).
///
/// The server keeps every moment in UTC and sends it marked so (`2026-12-22T16:47:38Z`). A moment
/// is read with [serverTime], which gives it on the phone's clock, and sent with [sendTime]. No
/// screen or model parses a time itself: one that did took a UTC time for the phone's own and
/// showed it three hours early in Addis Ababa.
library;

final _hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false);

/// A moment from the server, on the phone's clock. One with no zone (an older server) is UTC. A
/// date with no time (`2026-12-20`) is a calendar day and stays that day wherever the phone is.
DateTime? serverTime(dynamic value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty) return null;
  if (!text.contains('T') && !text.contains(' ')) return DateTime.tryParse(text);
  return DateTime.tryParse(_hasZone.hasMatch(text) ? text : '${text}Z')?.toLocal();
}

/// A moment the person chose on the phone, as it is sent: `2026-12-22T16:47:00.000Z`.
String sendTime(DateTime moment) => moment.toUtc().toIso8601String();
