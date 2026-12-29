import '../models/card.dart';
import '../models/game_format.dart';
import 'card_codes.dart';
import 'rarities.dart';
import 'text_normalizer.dart';
import 'wiki_picture.dart';

/// A card from YAML Yugi that has no passcode yet, often days before
/// YGOPRODeck lists it. Known by the number of its page on the Yugipedia wiki.
class EarlyCard {
  const EarlyCard({
    required this.page,
    required this.sha,
    required this.name,
    this.slim,
    this.series = const [],
    this.codes = const [],
    this.setNames = const {},
    this.picture,
    this.goneOn,
    this.seenOn,
  });

  final int page;

  /// Version of the file it was read from.
  final String sha;
  final String name;

  /// The card in the stored form, without a number. null while hardly anything
  /// is known about it.
  final Map<String, dynamic>? slim;
  final List<String> series;
  final List<DatedCode> codes;

  /// Product names by the first part of their codes.
  final Map<String, String> setNames;

  /// Name of its picture on the wiki.
  final String? picture;

  /// Day the page left the list, as "yyyy-MM-dd". That happens when the card
  /// gets its passcode.
  final String? goneOn;

  /// Day this device first read the page, as "yyyy-MM-dd".
  final String? seenOn;

  /// Stands in for the passcode. Far above the numbers YGOPRODeck gives out.
  int get localId => 2000000000 + page;

  EarlyCard leftOn(String? day) => _copy(goneOn: day, seenOn: seenOn);
  EarlyCard firstSeen(String? day) => _copy(goneOn: goneOn, seenOn: day);

  EarlyCard _copy({String? goneOn, String? seenOn}) => EarlyCard(
    page: page,
    sha: sha,
    name: name,
    slim: slim,
    series: series,
    codes: codes,
    setNames: setNames,
    picture: picture,
    goneOn: goneOn,
    seenOn: seenOn,
  );

  factory EarlyCard.fromJson(int page, Map<String, dynamic> j) => EarlyCard(
    page: page,
    sha: j['sha'] as String,
    name: j['name'] as String,
    slim: j['card'] as Map<String, dynamic>?,
    series: List<String>.from(j['series'] as List),
    codes: [for (final c in j['codes'] as List) DatedCode.fromJson(c as List)],
    setNames: Map<String, String>.from(j['sets'] as Map),
    picture: j['picture'] as String?,
    goneOn: j['gone'] as String?,
    seenOn: j['seen'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'sha': sha,
    'name': name,
    'card': ?slim,
    'series': series,
    'codes': [for (final code in codes) code.toJson()],
    'sets': setNames,
    'picture': ?picture,
    'gone': ?goneOn,
    'seen': ?seenOn,
  };

  /// Reads one `yugipedia<page>.json` file of YAML Yugi.
  factory EarlyCard.fromYamlYugi(
    int page,
    String sha,
    Map<String, dynamic> raw,
  ) {
    final codes = <DatedCode>[];
    final setNames = <String, String>{};
    for (final MapEntry(key: language, :value)
        in (raw['sets'] as Map<String, dynamic>? ?? const {}).entries) {
      final format = formatOfLanguage(language);
      for (final set in (value as List?) ?? const []) {
        final code = set['set_number'] as String?;
        // "SDHF-EN???": the number is not known yet.
        if (code == null || code.contains('?')) continue;
        final name = set['set_name'] as String?;
        final rarities = [
          for (final rarity in (set['rarities'] as List?) ?? const [])
            ?cleanRarity(rarity as String?),
        ];
        codes.add(DatedCode(format, code, null, name, rarities));
        if (name != null) setNames[code.split('-').first] = name;
      }
    }
    final name = _english(raw['name']) ?? '';
    return EarlyCard(
      page: page,
      sha: sha,
      name: name,
      slim: name.isEmpty ? null : slimFromYamlYugi(raw),
      series: [...?(raw['series'] as List?)?.whereType<String>()],
      codes: codes,
      setNames: setNames,
      picture: wikiPicture(raw),
    );
  }
}

const _arrows = {
  '⬆': 'Top',
  '⬇': 'Bottom',
  '⬅': 'Left',
  '➡': 'Right',
  '↖': 'Top-Left',
  '↗': 'Top-Right',
  '↙': 'Bottom-Left',
  '↘': 'Bottom-Right',
};

const _extraFrames = ['Fusion', 'Synchro', 'Xyz', 'Link', 'Ritual'];

final _treatedAs = RegExp(r'always treated as "([^"]+)"(?! card)');

String? _english(Object? texts) {
  final text = (texts as Map<String, dynamic>?)?['en'] as String?;
  return text == null || text.trim().isEmpty ? null : text.trim();
}

/// Reduces a YAML Yugi card to the stored form of [slimFromApi], without a
/// number, dates or archetype. The text is empty while its effect is not known.
/// null when there is not even a name.
Map<String, dynamic>? slimFromYamlYugi(Map<String, dynamic> raw) {
  final name = _english(raw['name']);
  final text = _english(raw['text']) ?? '';
  final kind = raw['card_type'] as String?;
  if (name == null) return null;
  final treatedAs = _treatedAs.firstMatch(text)?[1];
  final common = {
    'n': name,
    if (treatedAs != null && treatedAs != name) 'ta': treatedAs,
  };

  if (kind == 'Spell' || kind == 'Trap') {
    final property = raw['property'] as String? ?? 'Normal';
    return {
      ...common,
      't': '$property $kind',
      'f': kind!.toLowerCase(),
      'd': text,
      'r': property,
    };
  }
  if (kind != 'Monster') return null;

  // "Dragon / Fusion / Effect": the race, then what the card is.
  final [race, ...words] = [
    for (final part in (raw['monster_type_line'] as String? ?? '').split('/'))
      part.trim(),
  ];
  final pendulum = words.contains('Pendulum');
  final extra = _extraFrames.where(words.contains).firstOrNull;
  if (extra == null && !words.contains('Effect') && !words.contains('Normal')) {
    final plain = words.every((w) => w.isEmpty || w == 'Pendulum');
    words.add(plain ? 'Normal' : 'Effect');
  }
  final frame =
      extra?.toLowerCase() ?? (words.contains('Normal') ? 'normal' : 'effect');
  final pendulumText = _english(raw['pendulum_effect']);
  final arrows = [
    for (final arrow in (raw['link_arrows'] as List?) ?? const [])
      ?_arrows[(arrow as String).replaceAll('\uFE0F', '')],
  ];

  return {
    ...common,
    't': [...words.where((w) => w.isNotEmpty), 'Monster'].join(' '),
    'f': pendulum ? '${frame}_pendulum' : frame,
    'd': pendulumText == null
        ? text
        : '[ Pendulum Effect ]\n$pendulumText\n\n'
              '[ ${frame == 'normal' ? 'Flavor Text' : 'Monster Effect'} ]\n'
              '$text',
    'r': race,
    'at': ?raw['attribute'],
    'a': _stat(raw['atk']),
    if (extra != 'Link') ...{
      'df': _stat(raw['def']),
      'l': ?(raw['level'] ?? raw['rank']),
    } else ...{
      'lk': arrows.length,
      'lm': arrows,
    },
    's': ?raw['pendulum_scale'],
  };
}

/// -1 stands for "?", as in the YGOPRODeck data.
int _stat(Object? value) => value is int ? value : -1;

/// What the early cards add to those of YGOPRODeck.
class EarlyCards {
  const EarlyCards({
    this.cards = const [],
    this.aliases = const {},
    this.codes = const {},
    this.setNames = const {},
    this.pages = const {},
  });

  /// Cards YGOPRODeck does not have.
  final List<YgoCard> cards;

  /// Cards by a number they went by before, which decks may still hold.
  final Map<int, YgoCard> aliases;

  /// Set codes by card number, also of cards YGOPRODeck has by now.
  final Map<int, List<DatedCode>> codes;
  final Map<String, String> setNames;

  /// By card number: the page that tells when the card was revealed, and which
  /// picture it has.
  final Map<int, EarlyCard> pages;
}

final _numberedCode = RegExp(r'^([A-Z0-9]+-[A-Z]{2})(\d{3})$');

/// Compares [early] with the [official] cards from YGOPRODeck, and keeps the
/// ones it lacks.
///
/// The temporary numbers of YGOPRODeck follow the set codes: PASO-JP051 became
/// 101404051. Where cards known to both agree on that, a card that only YAML
/// Yugi has gets the number it is going to have. Decks then need no change
/// when it arrives, even under another name.
EarlyCards mergeEarly(
  List<YgoCard> official,
  Iterable<EarlyCard> early, {
  required DateTime today,
}) {
  final pages = early.toList()..sort((a, b) => a.page.compareTo(b.page));
  if (pages.isEmpty) return const EarlyCards();

  final byName = {for (final c in official) c.searchName: c}..remove('');
  final byNumber = {
    for (final c in official) ?c.temporaryId: c,
    for (final c in official) c.id: c,
  };
  final archetypes = {for (final c in official) ?c.archetype};

  // Cards both have show how codes, numbers and dates belong together.
  final matches = <EarlyCard, YgoCard>{};
  final bases = <String, List<int>>{};
  final dates = <String, Map<String, int>>{};
  for (final page in pages) {
    final card = byName[compactText(page.name)];
    if (card == null) continue;
    matches[page] = card;
    final number = card.temporaryId ?? card.id;
    for (final code in page.codes) {
      final match = _numberedCode.firstMatch(code.code);
      if (match == null) continue;
      if (number > 99999999) {
        (bases[match[1]!] ??= []).add(number - int.parse(match[2]!));
      }
      if (card.dateIn(code.format) case final date?) {
        final counts = dates[match[1]!] ??= {};
        counts[date] = (counts[date] ?? 0) + 1;
      }
    }
  }

  int? expectedNumber(EarlyCard page) {
    for (final code in page.codes) {
      final match = _numberedCode.firstMatch(code.code);
      final known = bases[match?[1]];
      if (known == null || known.length < 3 || known.toSet().length > 1) {
        continue;
      }
      return known.first + int.parse(match![2]!);
    }
    return null;
  }

  String mostly(Map<String, int> counts) =>
      counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;

  String? dateOf(DatedCode code) {
    final counts = dates[_numberedCode.firstMatch(code.code)?[1]];
    return counts == null ? null : mostly(counts);
  }

  final cards = <YgoCard>[];
  final aliases = <int, YgoCard>{};
  final codes = <int, List<DatedCode>>{};
  final pageOf = <int, EarlyCard>{};
  final setNames = <String, Map<String, int>>{};
  final taken = {for (final card in matches.values) card.id};
  final longAgo = _day(today.subtract(const Duration(days: 30)));

  for (final page in pages) {
    // A bonus pack can share the code of the product it comes with.
    for (final MapEntry(:key, value: name) in page.setNames.entries) {
      final counts = setNames[key] ??= {};
      counts[name] = (counts[name] ?? 0) + 1;
    }
    final dated = [
      for (final code in page.codes)
        DatedCode(
          code.format,
          code.code,
          dateOf(code),
          code.set,
          code.rarities,
        ),
    ];
    var number = expectedNumber(page);
    var card = matches[page];
    if (card == null && number != null) {
      // Under another name, unless that one is a different early card.
      final there = byNumber[number];
      if (there != null && !taken.add(there.id)) {
        number = null;
      } else {
        card = there;
      }
    }

    if (card == null) {
      final slim = page.slim;
      if (slim == null) continue;
      if (number != null && !taken.add(number)) number = null;
      String? firstDate(GameFormat format) => dated
          .where((c) => c.format == format)
          .map((c) => c.date)
          .nonNulls
          .firstOrNull;
      final inTcg = dated.any((c) => c.format == GameFormat.tcg);
      final inOcg = dated.any((c) => c.format == GameFormat.ocg);
      card = YgoCard.fromSlim({
        ...slim,
        'id': number ?? page.localId,
        if (number != null) 'b': page.localId,
        'ar': page.series.where(archetypes.contains).firstOrNull,
        // Without any code, the OCG is the safe guess: it comes first.
        if (inTcg) 'tcg': 1,
        if (inOcg || !inTcg) 'ocg': 1,
        'td': firstDate(GameFormat.tcg),
        'od': firstDate(GameFormat.ocg),
        'e': 1,
      });
      // It has its passcode by now. If YGOPRODeck still seems to lack it, the
      // name must have changed, so only decks may need this one.
      final listed = page.goneOn == null || page.goneOn!.compareTo(longAgo) > 0;
      if (listed) {
        cards.add(card);
      } else {
        aliases[card.id] = card;
      }
    }

    aliases[page.localId] = card;
    pageOf[card.id] = page;
    if (number != null) aliases[number] = card;
    if (dated.isNotEmpty) codes[card.id] = dated;
  }
  return EarlyCards(
    cards: cards,
    aliases: aliases,
    codes: codes,
    pages: pageOf,
    setNames: {
      for (final MapEntry(:key, :value) in setNames.entries) key: mostly(value),
    },
  );
}

String _day(DateTime time) => time.toIso8601String().substring(0, 10);
