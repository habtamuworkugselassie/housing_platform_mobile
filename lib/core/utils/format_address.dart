/// Joins address parts with ", ", dropping blanks and anything an earlier part already covers, so a
/// record whose city, state and address all read "Addis Ababa" shows it once ("Bole, Addis Ababa,
/// Ethiopia", not "Bole, Addis Ababa, Addis Ababa, Addis Ababa, Ethiopia"). Comparison ignores case;
/// a part equal to, or contained in, an already-kept part is dropped.
String formatAddress(List<String?> parts) {
  final kept = <String>[];
  for (final raw in parts) {
    final part = (raw ?? '').trim();
    if (part.isEmpty) continue;
    final lower = part.toLowerCase();
    if (kept.any((k) => k.toLowerCase().contains(lower))) continue;
    kept.add(part);
  }
  return kept.join(', ');
}
