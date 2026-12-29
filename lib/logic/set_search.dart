import 'fuzzy_names.dart';
import 'set_catalog.dart';
import 'text_normalizer.dart';

/// Finds sets by name or by the start of their code, best match first. When
/// there are none, looks for names that differ by a typing mistake.
({List<CardSet> sets, bool approximate}) searchSets(
  List<CardSet> sets,
  String query,
) {
  final whole = compactText(query);
  if (whole.isEmpty) return (sets: sets, approximate: false);
  final words = [
    for (final word in query.split(RegExp(r'\s+')))
      if (compactText(word) case final w when w.isNotEmpty) w,
  ];

  int? rank(CardSet set) {
    final code = set.code.toLowerCase();
    final name = compactText(set.name ?? '');
    if (code == whole) return 0;
    if (code.startsWith(whole)) return 1;
    // A whole card code: "PASO-JP034".
    if (whole.startsWith(code) && query.contains('-')) return 2;
    if (name.startsWith(whole)) return 3;
    if (name.contains(whole)) return 4;
    return words.every((w) => name.contains(w) || code == w) ? 5 : null;
  }

  final ranked = <(int, int, CardSet)>[];
  for (final (i, set) in sets.indexed) {
    if (rank(set) case final r?) ranked.add((r, i, set));
  }
  final exact = ranked.isNotEmpty;
  if (!exact) {
    final names = {for (final set in sets) ?set.name}.toList();
    final scores = closeNames(names, query);
    for (final (i, set) in sets.indexed) {
      if (scores[set.name] case final score?) ranked.add((score, i, set));
    }
  }
  // Equally good ones stay in the order they came in: newest first.
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 - b.$2);
  return (
    sets: [for (final (_, _, set) in ranked) set],
    approximate: !exact && ranked.isNotEmpty,
  );
}
