import '../models/card.dart';
import '../models/game_format.dart';
import 'fuzzy_names.dart';
import 'reveal_order.dart';
import 'text_normalizer.dart';

enum CardSort { newest, released, relevance, name, atk, def, level }

/// Latest reveals first until something is typed, then the best match.
CardSort defaultSort(String query) =>
    compactText(query).isEmpty ? CardSort.newest : CardSort.relevance;

/// Inclusive bounds; null means open on that side.
class IntRange {
  const IntRange([this.min, this.max]);
  final int? min;
  final int? max;

  bool get isEmpty => min == null && max == null;

  bool contains(int? value) {
    if (isEmpty) return true;
    if (value == null || value < 0) return false;
    return (min == null || value >= min!) && (max == null || value <= max!);
  }
}

/// The parts of a [CardFilter] that can be dropped one by one.
enum FilterPart {
  kind,
  frames,
  abilities,
  spellTrapTypes,
  attributes,
  races,
  level,
  atk,
  def,
  archetype,
  banStatus,
  releasedOnly,
}

class CardFilter {
  const CardFilter({
    this.kind,
    this.frames = const {},
    this.abilities = const {},
    this.spellTrapTypes = const {},
    this.attributes = const {},
    this.races = const {},
    this.level = const IntRange(),
    this.atk = const IntRange(),
    this.def = const IntRange(),
    this.archetype,
    this.banStatus,
    this.format = GameFormat.tcg,
    this.releasedOnly = false,
  });

  final CardKind? kind;

  /// Base frames, plus "pendulum" which can combine with any of them.
  final Set<String> frames;
  final Set<String> abilities;
  final Set<String> spellTrapTypes;
  final Set<String> attributes;
  final Set<String> races;

  /// Matches Level, Rank or Link Rating.
  final IntRange level;
  final IntRange atk;
  final IntRange def;
  final String? archetype;
  final BanStatus? banStatus;

  /// Format used by [banStatus] and [releasedOnly].
  final GameFormat format;
  final bool releasedOnly;

  static const _monsterParts = {
    FilterPart.frames,
    FilterPart.abilities,
    FilterPart.attributes,
    FilterPart.races,
    FilterPart.level,
    FilterPart.atk,
    FilterPart.def,
  };

  CardFilter without(Set<FilterPart> parts) => _copy(kind, parts);

  /// Another kind of card, without the parts that are not about that kind.
  CardFilter withKind(CardKind? kind) => _copy(kind, {
    FilterPart.spellTrapTypes,
    if (kind == CardKind.spell || kind == CardKind.trap) ..._monsterParts,
  });

  CardFilter _copy(CardKind? kind, Set<FilterPart> without) {
    T keep<T>(FilterPart part, T value, T none) =>
        without.contains(part) ? none : value;
    return CardFilter(
      kind: keep(FilterPart.kind, kind, null),
      frames: keep(FilterPart.frames, frames, const {}),
      abilities: keep(FilterPart.abilities, abilities, const {}),
      spellTrapTypes: keep(FilterPart.spellTrapTypes, spellTrapTypes, const {}),
      attributes: keep(FilterPart.attributes, attributes, const {}),
      races: keep(FilterPart.races, races, const {}),
      level: keep(FilterPart.level, level, const IntRange()),
      atk: keep(FilterPart.atk, atk, const IntRange()),
      def: keep(FilterPart.def, def, const IntRange()),
      archetype: keep(FilterPart.archetype, archetype, null),
      banStatus: keep(FilterPart.banStatus, banStatus, null),
      releasedOnly: keep(FilterPart.releasedOnly, releasedOnly, false),
      format: format,
    );
  }

  int get activeCount =>
      (kind != null ? 1 : 0) +
      [
        frames,
        abilities,
        spellTrapTypes,
        attributes,
        races,
      ].where((s) => s.isNotEmpty).length +
      [level, atk, def].where((r) => !r.isEmpty).length +
      (archetype != null ? 1 : 0) +
      (banStatus != null ? 1 : 0) +
      (releasedOnly ? 1 : 0);

  bool matches(YgoCard c) {
    if (kind != null && c.kind != kind) return false;
    if (frames.isNotEmpty) {
      final base = frames.where((f) => f != 'pendulum');
      if (frames.contains('pendulum') && !c.isPendulum) return false;
      if (base.isNotEmpty && !base.contains(c.baseFrame)) return false;
    }
    if (abilities.isNotEmpty && !abilities.any(c.type.contains)) return false;
    if (spellTrapTypes.isNotEmpty) {
      if (c.kind != CardKind.spell && c.kind != CardKind.trap) return false;
      if (!spellTrapTypes.contains(c.race)) return false;
    }
    if (attributes.isNotEmpty && !attributes.contains(c.attribute)) {
      return false;
    }
    if (races.isNotEmpty &&
        (c.kind != CardKind.monster || !races.contains(c.race))) {
      return false;
    }
    if (!level.contains(c.isLink ? c.link : c.level)) return false;
    if (!atk.contains(c.atk) || !def.contains(c.def)) return false;
    if (archetype != null && c.archetype != archetype) return false;
    if (banStatus != null && c.ban(format) != banStatus) return false;
    if (releasedOnly && !c.isReleasedIn(format)) return false;
    return true;
  }
}

class SearchResults {
  const SearchResults(this.cards, {this.approximate = false, this.codes});
  final List<YgoCard> cards;

  /// Nothing matched as typed, so these are the names that come close.
  final bool approximate;

  /// Key of the matching code by passcode, after a search by code.
  final Map<int, String>? codes;
}

/// Whether [query] has both letters and digits, as set codes do and only few
/// names.
bool looksLikeCode(String query) =>
    query.contains(RegExp('[A-Za-z]')) && query.contains(RegExp('[0-9]'));

/// Finds cards by name first, then by effect text. When there are none, looks
/// for names that differ by a typing mistake, unless [fuzzy] is off.
///
/// With [codes], shows those cards instead, in that order, and [query] only
/// decides whether something was typed. [format] decides which release date
/// counts for [CardSort.released], and [today] which of them are over.
SearchResults searchCards(
  List<YgoCard> cards,
  String query, {
  CardFilter filter = const CardFilter(),
  bool deckOnly = false,
  CardSort? sort,
  GameFormat format = GameFormat.tcg,
  Map<int, String>? codes,
  bool fuzzy = true,
  String? today,
}) {
  final order = sort ?? defaultSort(query);
  final whole = compactText(query);
  final words = query
      .split(RegExp(r'\s+'))
      .map(compactText)
      .where((w) => w.isNotEmpty)
      .toList();
  final passcode = int.tryParse(query.trim());

  final byCode = codes != null && whole.isNotEmpty;
  final codeOrder = {
    if (byCode)
      for (final (i, id) in codes.keys.indexed) id: i,
  };

  bool allowed(YgoCard c) => (!deckOnly || c.canBeInDeck) && filter.matches(c);

  final hits = <(int, YgoCard)>[];
  for (final c in cards) {
    if (!allowed(c)) continue;
    final rank = byCode ? codeOrder[c.id] : _rank(c, whole, words, passcode);
    if (rank != null) hits.add((rank, c));
  }

  var approximate = false;
  if (fuzzy && hits.isEmpty && whole.isNotEmpty && !byCode) {
    final scores = FuzzyNames.of(cards).scores(query);
    for (final c in cards) {
      final score = scores[c.id];
      if (score != null && allowed(c)) hits.add((score, c));
    }
    approximate = hits.isNotEmpty;
  }

  int byName(YgoCard a, YgoCard b) => a.searchName.compareTo(b.searchName);
  int high(int? a, int? b) => (b ?? -2).compareTo(a ?? -2);
  final now = today ?? DateTime.now().toIso8601String().substring(0, 10);

  hits.sort((x, y) {
    final (rankA, a) = x;
    final (rankB, b) = y;
    // Tokens and skills stay last while nothing is typed.
    if (words.isEmpty && rankA != rankB) return rankA.compareTo(rankB);
    final result = switch (order) {
      CardSort.newest => compareReveals(a, b),
      CardSort.released => _compareReleases(a, b, format, now),
      CardSort.relevance => rankA.compareTo(rankB),
      CardSort.name => 0,
      CardSort.atk => high(a.atk, b.atk),
      CardSort.def => high(a.def, b.def),
      CardSort.level => high(a.link ?? a.level, b.link ?? b.level),
    };
    return result != 0 ? result : byName(a, b);
  });
  return SearchResults(
    [for (final (_, c) in hits) c],
    approximate: approximate,
    codes: byCode ? codes : null,
  );
}

/// Last release first. Cards still to come follow, the next one first, and then
/// those that are not in [format] at all.
int _compareReleases(YgoCard a, YgoCard b, GameFormat format, String today) {
  int group(YgoCard c) => switch (c.dateIn(format)) {
    final date? when date.compareTo(today) <= 0 => 0,
    _? => 1,
    null => c.isReleasedIn(format) ? 2 : 3,
  };
  final (groupA, groupB) = (group(a), group(b));
  if (groupA != groupB) return groupA.compareTo(groupB);
  if (groupA > 1) return 0;
  final result = b.dateIn(format)!.compareTo(a.dateIn(format)!);
  return groupA == 0 ? result : -result;
}

int? _rank(YgoCard c, String whole, List<String> words, int? passcode) {
  // With nothing typed, tokens and skills come after the playable cards.
  if (words.isEmpty) return c.canBeInDeck ? 0 : 1;
  if (passcode != null &&
      (c.id == passcode || c.alternateIds.contains(passcode))) {
    return 0;
  }
  if (c.searchName == whole) return 0;
  if (c.searchName.startsWith(whole)) return 1;
  if (c.searchName.contains(whole)) return 2;
  if (words.every(c.searchName.contains)) return 3;
  if (words.every(c.searchText.contains)) return 4;
  return null;
}
