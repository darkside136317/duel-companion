import 'dart:math';

import '../models/card.dart';
import '../models/game_format.dart';
import 'card_codes.dart';
import 'code_table.dart';
import 'rarities.dart';

/// A product of one region: a booster, a deck, a tin or a single promo.
class CardSet {
  const CardSet({
    required this.region,
    required this.code,
    required this.cards,
    this.name,
    this.date,
  });

  final GameFormat region;

  /// Start of its codes, e.g. "PASO".
  final String code;

  /// null for a new product whose name no source has given yet.
  final String? name;

  /// First release as "yyyy-MM-dd", or null when not known.
  final String? date;

  /// Numbers of the cards in it.
  final List<int> cards;

  String get title => name ?? code;

  /// Tells it apart from every other set.
  String get key => '${region.name}|$code|${name ?? ''}';

  bool isUpcoming(String today) => (date ?? '').compareTo(today) > 0;
}

/// A card as part of a set, under one number.
class SetEntry {
  const SetEntry(this.cardId, this.number, this.rarities);
  final int cardId;

  /// "034", or "S12" for a card of the bonus pack that comes with the set. "0??"
  /// is one that nobody has seen the rest of yet.
  final String number;

  /// From common to rare. Empty when not known.
  final List<String> rarities;

  /// Letters in front of the number, which mark a part of the set, or
  /// [unnumbered].
  String get part =>
      number.contains('?') ? unnumbered : number.replaceFirst(_digits, '');
  int get position => int.tryParse(number.substring(part.length)) ?? 0;
}

final _digits = RegExp(r'\d.*$');

/// Stands for the part of cards whose number is not known yet.
const unnumbered = '?';

int compareNumbers(SetEntry a, SetEntry b) {
  final byPart = a.part.compareTo(b.part);
  if (byPart != 0) return byPart;
  final byPosition = a.position.compareTo(b.position);
  return byPosition != 0 ? byPosition : a.number.compareTo(b.number);
}

/// Release dates of products: by "region|code|name", then by "region|name".
typedef SetDates = Map<String, String>;

/// First releases of a card, in the order of [GameFormat].
typedef CardDates = List<String?>;

/// The codes of all cards, turned around into the sets they come from.
class SetCatalog {
  const SetCatalog(this.sets, this._names);
  static const empty = SetCatalog([], {});

  /// Newest first. Those without a date come last.
  final List<CardSet> sets;

  /// Which set a product name belongs to, by region and code. Bonus packs, for
  /// one, are part of the set they come with.
  final Map<(GameFormat, String), Map<String?, String?>> _names;

  /// This takes a while. [pause] is asked after every card whether to wait.
  static Future<SetCatalog> build(
    CodeTable table, {
    SetDates dates = const {},
    Map<int, CardDates> cardDates = const {},
    String today = '9999',
    Future<void>? Function()? pause,
  }) async {
    // Region and code, then product name, then the cards.
    final found = <(GameFormat, String), Map<String?, Set<int>>>{};
    for (final id in table.cardIds) {
      for (final print in table.prints(id)) {
        if (!_counts(print)) continue;
        final products = found[(print.format, print.setCode)] ??= {};
        (products[print.set] ??= {}).add(id);
      }
      if (pause?.call() case final turn?) await turn;
    }

    final sets = <CardSet>[];
    final names = <(GameFormat, String), Map<String?, String?>>{};
    for (final MapEntry(key: start, value: products) in found.entries) {
      final (region, code) = start;
      final belongsTo = names[start] = _group(products, table);
      final merged = <String?, Set<int>>{};
      for (final MapEntry(key: name, value: cards) in products.entries) {
        (merged[belongsTo[name]] ??= {}).addAll(cards);
      }
      for (final MapEntry(key: name, value: cards) in merged.entries) {
        sets.add(
          CardSet(
            region: region,
            code: code,
            name: name,
            cards: cards.toList(),
            date:
                dates['${region.name}|$code|$name'] ??
                dates['${region.name}|$name'] ??
                (merged.length == 1 ? dates['${region.name}|$code|'] : null) ??
                _likelyDate(region, cards, cardDates, today),
          ),
        );
      }
    }
    sets.sort((a, b) {
      final byDate = (b.date ?? '').compareTo(a.date ?? '');
      return byDate != 0 ? byDate : a.title.compareTo(b.title);
    });
    return SetCatalog(sets, names);
  }

  /// Cards of [set] in number order.
  List<SetEntry> entries(CardSet set, CodeTable table) {
    final belongsTo = _names[(set.region, set.code)] ?? const {};
    final found = <(int, String), Set<String>>{};
    for (final id in set.cards) {
      final prints = [
        for (final print in table.prints(id))
          if (print.format == set.region &&
              print.setCode == set.code &&
              belongsTo[print.set] == set.name &&
              _counts(print))
            print,
      ];
      final main = prints.where(_isMain);
      for (final print in main.isEmpty ? prints : main) {
        (found[(id, print.number)] ??= {}).addAll(print.rarities);
      }
    }
    return [
      for (final MapEntry(key: (id, number), value: rarities) in found.entries)
        SetEntry(id, number, rarities.toList()..sort(compareRarities)),
    ]..sort(compareNumbers);
  }

  /// The set a printing of a card belongs to.
  CardSet? setOf(CardPrint print) {
    final belongsTo = _names[(print.format, print.setCode)];
    if (belongsTo == null) return null;
    final name = belongsTo[print.set];
    return sets
        .where(
          (s) =>
              s.region == print.format &&
              s.code == print.setCode &&
              s.name == name,
        )
        .firstOrNull;
  }

  /// Editions in other languages have the same cards, so the English, Japanese
  /// and Asian-English ones stand for all.
  static bool _counts(CardPrint print) =>
      print.setCode.length < print.before.length &&
      (_isMain(print) ||
          print.format == GameFormat.tcg &&
              print.tags.any(const {'E', 'A'}.contains));

  /// Some old English sets were numbered anew for Europe and Australia. Those
  /// numbers only count for cards that have no other in the set.
  static bool _isMain(CardPrint print) => switch (print.format) {
    GameFormat.tcg => print.tags.any(const {'EN', ''}.contains),
    GameFormat.ocg => print.tags.any(const {'JP', 'JA', ''}.contains),
    GameFormat.ae => true,
  };

  /// Products under one code that are really the same one.
  static Map<String?, String?> _group(
    Map<String?, Set<int>> products,
    CodeTable table,
  ) {
    final names = products.keys.nonNulls.toList()
      ..sort((a, b) => products[b]!.length.compareTo(products[a]!.length));
    final main = names.where((n) => !n.contains(' +1 ')).firstOrNull;
    final listed = names.where(table.isListed).toList();
    return {
      for (final name in names)
        name: name.contains(' +1 ')
            ? main ?? name
            // The two card databases do not always agree on a name.
            : !table.isListed(name) && listed.length == 1
            ? listed.single
            : name,
      if (products.containsKey(null)) null: main ?? names.firstOrNull,
    };
  }

  /// New cards come out with the set, so most of their dates are its date.
  static String? _likelyDate(
    GameFormat region,
    Set<int> cards,
    Map<int, CardDates> cardDates,
    String today,
  ) {
    final counts = <String, int>{};
    for (final id in cards) {
      final date = cardDates[id]?[region.index];
      if (date != null) counts[date] = (counts[date] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final best = counts.entries.reduce(
      (a, b) =>
          b.value > a.value || b.value == a.value && b.key.compareTo(a.key) > 0
          ? b
          : a,
    );
    // A card that is still to come cannot be a reprint.
    final coming = counts.keys.where((date) => date.compareTo(today) > 0);
    if (coming.isNotEmpty) {
      return coming.reduce((a, b) => counts[b]! > counts[a]! ? b : a);
    }
    // Old cards in a set of reprints say nothing about it.
    return best.value * 4 >= cards.length && best.value > 2 ? best.key : null;
  }
}

/// Whether [card] was new in its region when [set] came out. null when a date
/// is missing.
bool? isNewIn(CardSet set, YgoCard card) {
  if (card.early || !card.isReleasedIn(set.region)) return true;
  final date = set.date;
  final first = card.dateIn(set.region);
  if (date == null || first == null) return null;
  final day = DateTime.tryParse(date);
  final firstDay = DateTime.tryParse(first);
  if (day == null || firstDay == null) return null;
  // Release dates differ by some days between sources.
  return day.difference(firstDay).inDays <= 7;
}

/// Whether some cards of [set] may still be unknown.
bool isIncomplete(
  CardSet set,
  YgoCard? Function(int id) lookup,
  String today,
) =>
    set.isUpcoming(today) ||
    set.date == null && set.cards.any((id) => lookup(id)?.early ?? false);

/// How many cards of a set are known, and how many there may be.
typedef SetProgress = ({int known, int total});

/// null when there is no telling whether something is missing.
SetProgress? progressOf(List<SetEntry> entries) {
  final missing = missingNumbers(entries).length;
  if (missing == 0) return null;
  final known = {
    for (final entry in entries)
      if (entry.part.isEmpty) entry.position,
  }.length;
  // These fill some of the gaps, but there is no telling which.
  final waiting = {
    for (final entry in entries)
      if (entry.part == unnumbered) entry.cardId,
  }.length;
  return (known: known + waiting, total: known + max(missing, waiting));
}

/// Numbers of the main part that nobody has seen yet, for a set that is still
/// being revealed. How far it goes is a guess: sets end on a full ten. Without
/// any gap, the set may as well be complete.
List<int> missingNumbers(List<SetEntry> entries) {
  final known = {
    for (final entry in entries)
      if (entry.part.isEmpty) entry.position,
  };
  if (known.length < 5) return const [];
  final highest = known.reduce((a, b) => a > b ? a : b);
  if (known.where((n) => n > 0).length == highest) return const [];
  final end = (highest / 10).ceil() * 10;
  return [
    for (var i = 1; i <= end; i++)
      if (!known.contains(i)) i,
  ];
}
