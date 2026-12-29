import 'dart:math';

import '../models/card.dart';
import 'text_normalizer.dart';

/// Typing mistakes forgiven in a text of [length] letters.
int _allowed(int length) => switch (length) {
  < 4 => 0,
  < 8 => 1,
  < 14 => 2,
  _ => 3,
};

/// Finds card names despite typing mistakes, e.g. "decod taker".
class FuzzyNames {
  FuzzyNames(List<YgoCard> cards) {
    for (final card in cards) {
      _add(card.id, card.name, card.searchName);
    }
  }

  /// Knows the names by their position in the list.
  FuzzyNames.ofNames(List<String> names) {
    for (final (i, name) in names.indexed) {
      _add(i, name, compactText(name));
    }
  }

  void _add(int id, String name, String joined) {
    _words[id] = [
      for (final word in nameWords(name)) _vocabulary[word] ??= word,
    ];
    _joined[id] = joined;
    _nameLetters[id] = _letters(joined);
  }

  static final _cache = Expando<FuzzyNames>();

  /// Kept for as long as the card list itself.
  static FuzzyNames of(List<YgoCard> cards) =>
      _cache[cards] ??= FuzzyNames(cards);

  final _words = <int, List<String>>{};

  /// Whole names without spaces.
  final _joined = <int, String>{};
  final _nameLetters = <int, int>{};
  final _vocabulary = <String, String>{};
  late final _wordLetters = [
    for (final word in _vocabulary.keys) (word, _letters(word)),
  ];

  /// Scores the names close to [query]; lower is better. Far ones are left out.
  Map<int, int> scores(String query) {
    final typed = nameWords(query);
    final whole = compactText(query);
    if (whole.length < 4) return const {};

    // Each different word is compared once, however many cards use it.
    final near = [
      for (final (i, word) in typed.indexed)
        // The last word may still be unfinished.
        _closeWords(word, prefix: i == typed.length - 1),
    ];
    final wholeLetters = _letters(whole);
    final wholeLimit = _allowed(whole.length);

    final scores = <int, int>{};
    for (final MapEntry(key: id, value: name) in _joined.entries) {
      final words = _words[id]!;
      int? mistakes = 0;
      for (final distances in near) {
        int? best;
        for (final word in words) {
          final d = distances[word];
          if (d != null && (best == null || d < best)) best = d;
        }
        if (best == null) {
          mistakes = null;
          break;
        }
        mistakes = mistakes! + best;
      }
      // Catches gaps in the wrong place: "blueyes", "darkmagican".
      final joined = _tooDifferent(wholeLetters, _nameLetters[id]!, wholeLimit)
          ? null
          : typoDistance(whole, name, wholeLimit, prefix: true);
      if (joined != null && (mistakes == null || joined < mistakes)) {
        mistakes = joined;
      }
      if (mistakes == null) continue;
      // Among equals, the shorter name is the more likely one.
      final extra = (name.length - whole.length).abs();
      scores[id] = mistakes * 100 + min(extra, 99);
    }
    return scores;
  }

  Map<String, int> _closeWords(String typed, {required bool prefix}) {
    final limit = min(_allowed(typed.length), 2);
    final letters = _letters(typed);
    return {
      for (final (word, wordLetters) in _wordLetters)
        if (!_tooDifferent(letters, wordLetters, limit))
          word: ?typoDistance(typed, word, limit, prefix: prefix),
    };
  }
}

/// Scores those of [names] that are close to [query]; lower is better.
Map<String, int> closeNames(List<String> names, String query) {
  final fuzzy = FuzzyNames.ofNames(names);
  return {
    for (final MapEntry(:key, :value) in fuzzy.scores(query).entries)
      names[key]: value,
  };
}

/// One bit for each letter and digit that occurs in [text].
int _letters(String text) {
  var bits = 0;
  for (final c in text.codeUnits) {
    bits |= 1 << (c <= 0x39 ? c - 0x30 : c - 0x61 + 10);
  }
  return bits;
}

/// Quick check that settles most comparisons: every typed letter the name does
/// not have at all is a mistake of its own.
bool _tooDifferent(int typed, int name, int limit) {
  var missing = typed & ~name;
  for (var i = 0; i <= limit; i++) {
    if (missing == 0) return false;
    missing &= missing - 1;
  }
  return true;
}

/// Letters to add, drop, change or swap to turn [typed] into [word], or null
/// when it takes more than [limit]. With [prefix], the start of [word] is
/// enough.
int? typoDistance(String typed, String word, int limit, {bool prefix = false}) {
  final n = typed.length;
  final m = word.length;
  if (n - m > limit || (!prefix && m - n > limit)) return null;
  if (limit == 0) {
    return (prefix ? word.startsWith(typed) : word == typed) ? 0 : null;
  }
  // Only cells within [limit] of the diagonal can matter.
  final width = min(m, n + limit);
  final far = limit + 1;
  var beforeLast = List.filled(width + 1, far);
  var last = [for (var j = 0; j <= width; j++) min(j, far)];
  var row = List.filled(width + 1, far);
  for (var i = 1; i <= n; i++) {
    final from = max(1, i - limit);
    final to = min(width, i + limit);
    row.fillRange(0, width + 1, far);
    row[0] = min(i, far);
    var best = row[0];
    final a = typed.codeUnitAt(i - 1);
    for (var j = from; j <= to; j++) {
      final b = word.codeUnitAt(j - 1);
      var d = last[j - 1] + (a == b ? 0 : 1);
      d = min(d, min(last[j], row[j - 1]) + 1);
      if (i > 1 &&
          j > 1 &&
          a == word.codeUnitAt(j - 2) &&
          typed.codeUnitAt(i - 2) == b) {
        d = min(d, beforeLast[j - 2] + 1);
      }
      row[j] = min(d, far);
      best = min(best, row[j]);
    }
    if (best > limit) return null;
    (beforeLast, last, row) = (last, row, beforeLast);
  }
  final result = prefix ? last.reduce(min) : last[width];
  return result <= limit ? result : null;
}
