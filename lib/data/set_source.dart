import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../logic/card_codes.dart';
import '../logic/early_cards.dart';
import '../logic/rarities.dart';
import '../logic/reveal_order.dart';
import '../logic/set_catalog.dart';
import '../logic/wiki_picture.dart';
import '../models/card.dart';
import '../models/game_format.dart';
import 'files.dart';
import 'revisions.dart';

const extrasAsset = 'assets/card_extras.json.gz';

const _resources = 'https://db.ygoresources.com';
const _aeLists =
    'https://dawnbrandbots.github.io/yaml-yugi-limit-regulation/ocg-ae';
const _tcgSets = 'https://db.ygoprodeck.com/api/v7/cardsets.php';
const _yamlCards =
    'https://raw.githubusercontent.com/DawnbrandBots/yaml-yugi/master/data/cards';

/// A forbidden list, by Konami id. Some cards are listed by name instead.
class BanList {
  const BanList(this.date, this.limits);

  /// First day it applies, as "yyyy-MM-dd".
  final String date;
  final Map<String, int> limits;

  BanStatus of(YgoCard card) =>
      BanStatus.parse(limits['${card.konamiId}'] ?? limits[card.name]);

  static BanList? fromJson(Object? json) => switch (json) {
    {'date': final String date, 'regulation': final Map<dynamic, dynamic> all}
        when all.isNotEmpty =>
      BanList(date, Map<String, int>.from(all)),
    _ => null,
  };

  Map<String, dynamic> toJson() => {'date': date, 'regulation': limits};
}

/// What the app learned about one set, such as "CR15-AE", after it was built.
class _SetFacts {
  _SetFacts({
    this.cards = const {},
    this.dates = const {},
    Map<String, String>? names,
    Map<String, List<String>>? rarities,
    this.askedOn,
  }) : names = names ?? {},
       rarities = rarities ?? {};

  /// Konami ids by number.
  Map<String, int> cards;

  /// Release dates by part of the set, see [_partOf].
  Map<String, String> dates;

  /// Product names by number. Different ones can share the start of a code.
  Map<String, String> names;

  /// Kinds of print by number, and the day they were last asked for.
  Map<String, List<String>> rarities;
  String? askedOn;

  factory _SetFacts.fromJson(Map<String, dynamic> j) => _SetFacts(
    cards: Map<String, int>.from(j['cards'] as Map),
    dates: Map<String, String>.from(j['dates'] as Map),
    names: Map.from(j['names'] as Map),
    rarities: {
      for (final MapEntry(:key, :value) in (j['rarities'] as Map).entries)
        key as String: List<String>.from(value as List),
    },
    askedOn: j['asked'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'cards': cards,
    'dates': dates,
    'names': names,
    'rarities': rarities,
    'asked': ?askedOn,
  };
}

/// Everything around the cards that YGOPRODeck does not tell: sets, the
/// Asian-English edition, and when cards were revealed.
///
/// The app carries a list from the day it was built. What came after is asked
/// for bit by bit and kept.
class SetSource {
  SetSource({
    required Directory dir,
    required http.Client client,
    AssetBundle? assets,
  }) : _file = File(childPath(dir, 'sets.json')),
       _client = client,
       _assets = assets;

  final File _file;
  final http.Client _client;
  final AssetBundle? _assets;
  final _gate = TaskGate(6);

  RevealOrder reveals = const RevealOrder();

  /// First Asian-English release by Konami id, "" when the day is not known.
  Map<int, String> _pool = {};

  /// Japanese sets the list inside the app has completely.
  Set<String> _known = const {};
  BanList? _aeList;
  BanList? _aeNext;
  int? _revision;

  /// Sets that changed on the server and were not read again yet.
  Set<String> _changed = {};
  Map<String, _SetFacts> _facts = {};
  Map<String, String> _tcgDates = {};
  DateTime? _tcgAt;
  DateTime? _checkedAt;

  /// Pages of cards that came after the app was built, 0 where there is none,
  /// with the day they were found and the picture there. By Konami id.
  Map<int, (int, String, String?)> _pages = {};

  /// The Asian-English list in force.
  BanList? get aeList {
    final next = _aeNext;
    return next != null && next.date.compareTo(_today()) <= 0 ? next : _aeList;
  }

  /// The one after that, once it is announced.
  BanList? get aeNext {
    final next = _aeNext;
    return next != null && next.date.compareTo(_today()) > 0 ? next : null;
  }

  Future<void> load() async {
    try {
      final asset = await (_assets ?? rootBundle).load(extrasAsset);
      final json =
          jsonDecode(
                utf8.decode(
                  await gunzip(
                    asset.buffer.asUint8List(
                      asset.offsetInBytes,
                      asset.lengthInBytes,
                    ),
                  ),
                ),
              )
              as Map<String, dynamic>;
      reveals = RevealOrder.fromJson(json);
      final ae = json['ae'] as Map<String, dynamic>;
      _aeList = BanList(ae['date'] as String, Map.from(ae['list'] as Map));
      _pool = {
        for (final MapEntry(key: date, value: ids)
            in (ae['pool'] as Map<String, dynamic>).entries)
          for (final id in ids as List) id as int: date,
      };
      _known = Set.from(json['known'] as List);
      _revision = ae['revision'] as int;
    } catch (e) {
      debugPrint('Set data is unavailable: $e');
      return;
    }
    try {
      if (!await _file.exists()) return;
      final json =
          jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      // A newer app knows more than what was fetched for the one before.
      if ((json['revision'] as int) >= _revision!) {
        _revision = json['revision'] as int;
        _changed = Set.from(json['changed'] as List);
      }
      final list = BanList.fromJson(json['aeList']);
      if (list != null && list.date.compareTo(_aeList!.date) >= 0) {
        _aeList = list;
      }
      _aeNext = BanList.fromJson(json['aeNext']);
      _facts = {
        for (final MapEntry(:key, :value)
            in (json['sets'] as Map<String, dynamic>).entries)
          key: _SetFacts.fromJson(value as Map<String, dynamic>),
      };
      _tcgDates = Map.from(json['tcg'] as Map);
      _tcgAt = DateTime.tryParse(json['tcgAt'] as String? ?? '');
      _checkedAt = DateTime.tryParse(json['at'] as String? ?? '');
      _pages = {
        for (final MapEntry(:key, :value)
            in (json['pages'] as Map<String, dynamic>).entries)
          int.parse(key): (
            value[0] as int,
            value[1] as String,
            (value as List).elementAtOrNull(2) as String?,
          ),
      };
      _facts.forEach(_addToPool);
    } catch (e) {
      debugPrint('Stored set data is unreadable: $e');
    }
  }

  /// Fills in what the card data itself does not have. [early] is its page, if
  /// known from before the card got its passcode.
  void apply(YgoCard card, {EarlyCard? early}) {
    final id = card.konamiId;
    final aeDate = _pool[id];
    card.inAe = aeDate != null;
    card.aeDate = aeDate == '' ? null : aeDate;
    card.banAe = aeList?.of(card) ?? BanStatus.unlimited;
    card.nextBanAe = aeNext?.of(card);
    final found = _pages[id];
    final known = early == null && found != null && found.$1 > 0;
    card.wikiPicture = early?.picture ?? found?.$3;
    reveals.apply(
      card,
      page: known ? found.$1 : early?.page,
      seenOn: known ? found.$2 : early?.seenOn,
      today: _today(),
    );
  }

  /// Printings found since the app was built, by Konami id.
  Map<int, List<DatedCode>> get codes {
    final result = <int, List<DatedCode>>{};
    for (final MapEntry(key: start, value: facts) in _facts.entries) {
      for (final MapEntry(key: number, value: id) in facts.cards.entries) {
        (result[id] ??= []).add(
          DatedCode(
            _formatOf(start),
            '$start$number',
            facts.dates[_partOf(start, number)],
            facts.names[number] ?? _nameOf(start, _partOf(start, number)),
            facts.rarities[number] ?? const [],
          ),
        );
      }
    }
    return result;
  }

  /// Release dates of sets that the list inside the app may lack.
  SetDates get dates => {
    for (final MapEntry(:key, :value) in _tcgDates.entries) 'tcg|$key': value,
    for (final MapEntry(key: start, value: facts) in _facts.entries)
      // The bonus pack, listed after the main part, has no date of its own.
      for (final part
          in facts.dates.keys.toList()..sort((a, b) => b.compareTo(a)))
        '${_formatOf(start).name}|${start.split('-').first}|'
                '${_nameOf(start, part) ?? ''}':
            facts.dates[part]!,
  };

  /// Looks for changes around [cards], at most every six hours unless [force]
  /// is set. Returns whether anything changed.
  Future<bool> check(Iterable<YgoCard> cards, {bool force = false}) async {
    if (_revision == null) return false; // No list to start from.
    final last = _checkedAt;
    final now = DateTime.now();
    if (!force &&
        last != null &&
        now.difference(last) < const Duration(hours: 6)) {
      return false;
    }
    final results = await Future.wait(
      [
        _checkSets(),
        _checkAeLists(),
        _checkTcgDates(),
        _checkPages(cards),
      ].map(_quietly),
    );
    final changed = results.contains(true);
    // Without an answer from the first, all of them try again next time.
    if (_online) _checkedAt = now;
    await _save();
    return changed;
  }

  /// Whether the last check for sets reached the server.
  bool _online = false;

  /// These are extras, so none of them may stop the others.
  static Future<bool> _quietly(Future<bool> check) async {
    try {
      return await check;
    } catch (e) {
      debugPrint('Set check: $e');
      return false;
    }
  }

  /// Runs [task] for every item, a few at a time, and gives up after some
  /// failures in a row. Returns whether any of them changed something.
  static Future<bool> _each<T>(
    Iterable<T> items,
    Future<bool> Function(T item) task, {
    int workers = 3,
  }) async {
    final queue = items.iterator;
    var failures = 0;
    var changed = false;
    Future<void> work() async {
      while (failures < 3 && queue.moveNext()) {
        final item = queue.current;
        try {
          if (await task(item)) changed = true;
          failures = 0;
        } catch (e) {
          debugPrint('Set check: $e');
          failures++;
        }
      }
    }

    await Future.wait([for (var i = 0; i < workers; i++) work()]);
    return changed;
  }

  Future<bool> _checkAeLists() async {
    final current = BanList.fromJson(
      _json(await _get('$_aeLists/current.vector.json')),
    );
    final next = await _getIfThere('$_aeLists/upcoming.vector.json');
    final before = jsonEncode([_aeList, _aeNext]);
    if (current != null) _aeList = current;
    _aeNext = next == null ? null : BanList.fromJson(_json(next));
    return before != jsonEncode([_aeList, _aeNext]);
  }

  Future<bool> _checkSets() async {
    _online = false;
    final response = await _get('$_resources/manifest/$_revision');
    final latest = await latestRevision(
      response,
      _revision!,
      (revision) => _get('$_resources/manifest/$revision'),
    );
    // The answer is null when nothing changed.
    if (_json(response) case {
      'data': {'idx': {'printcode': final Map<dynamic, dynamic> changed}},
    }) {
      _changed.addAll(
        changed.keys.cast<String>().where(
          (start) => start.endsWith('-AE') || start.endsWith('-JP'),
        ),
      );
    }
    _revision = latest;
    _online = true;

    // The card pool depends on the Asian-English sets. Of the others, only new
    // ones are read right away, and the rest when somebody opens them.
    final wanted = [
      for (final start in _changed)
        if (start.endsWith('-AE')) start,
      for (final start in _changed)
        if (!start.endsWith('-AE') && !_known.contains(start)) start,
    ];
    return _each(wanted.take(40), _read);
  }

  /// Reads which cards a set such as "CR15-AE" has.
  Future<bool> _read(String start) async {
    final response = await _getIfThere('$_resources/data/idx/printcode/$start');
    if (response == null) {
      _changed.remove(start);
      return false;
    }
    final cards = Map<String, int>.from(_json(response) as Map);
    final facts = _facts[start] ??= _SetFacts();
    final isNew = !mapEquals(facts.cards, cards);
    if (isNew) {
      final dates = {...facts.dates};
      final asked = <String, int>{};
      for (final MapEntry(key: number, value: id) in cards.entries) {
        final part = _partOf(start, number);
        if (dates.containsKey(part)) continue;
        // Some cards have no date. Then another one of that part may.
        if ((asked[part] = (asked[part] ?? 0) + 1) > 3) continue;
        final card = _json(await _get('$_resources/data/card/$id'));
        final date = DatedCode.listFromJson(
          card as Map<String, dynamic>,
        ).where((c) => c.code == '$start$number').firstOrNull?.date;
        if (date != null) dates[part] = date;
      }
      facts
        ..cards = cards
        ..dates = dates;
      _addToPool(start, facts);
    }
    _changed.remove(start);
    return isNew;
  }

  void _addToPool(String start, _SetFacts facts) {
    if (!start.endsWith('-AE')) return;
    for (final MapEntry(key: number, value: id) in facts.cards.entries) {
      final date = facts.dates[_partOf(start, number)] ?? '';
      final known = _pool[id];
      if (known == null ||
          known.isEmpty ||
          date.isNotEmpty && date.compareTo(known) < 0) {
        _pool[id] = date;
      }
    }
  }

  Future<bool> _checkTcgDates() async {
    final last = _tcgAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(days: 2)) {
      return false;
    }
    final sets = _json(await _get(_tcgSets)) as List;
    final dates = {
      for (final set in sets)
        if (set case {
          'set_name': final String name,
          'tcg_date': final String date,
        })
          plainName(name): date,
    };
    _tcgAt = DateTime.now();
    if (mapEquals(dates, _tcgDates)) return false;
    _tcgDates = dates;
    return true;
  }

  /// Cards that are newer than the list and were never seen without a passcode
  /// do have a page, only it is not known here yet.
  Future<bool> _checkPages(Iterable<YgoCard> cards) async {
    final retry = _daysAgo(3);
    bool isNew(YgoCard card) {
      final dates = [?card.tcgDate, ?card.ocgDate];
      return dates.isNotEmpty &&
          dates.every((date) => date.compareTo(reveals.madeOn) > 0);
    }

    bool due(int id) => switch (_pages[id]) {
      null => true,
      (0, final day, _) => day.compareTo(retry) <= 0,
      _ => false,
    };
    final wanted = [
      for (final card in cards)
        if (card.konamiId case final id?)
          if (!card.early &&
              card.revealPage == 0 &&
              card.id < 100000000 &&
              isNew(card) &&
              due(id))
            card,
    ];
    return _each(wanted.take(100), (card) async {
      final raw = await _yaml(card);
      final page = raw?['yugipedia_page_id'] as int? ?? 0;
      _pages[card.konamiId!] = (
        page,
        _today(),
        raw == null ? null : wikiPicture(raw),
      );
      return page > 0;
    });
  }

  /// Brings [set] up to date when it is opened. [plain] are its cards whose
  /// kinds of print are not known, by number. Returns whether that changed
  /// anything.
  Future<bool> refresh(CardSet set, Map<String, YgoCard> plain) async {
    final tag = switch (set.region) {
      GameFormat.ocg => 'JP',
      GameFormat.ae => 'AE',
      GameFormat.tcg => null, // These come with the card data.
    };
    if (tag == null || _revision == null) return false;
    final start = '${set.code}-$tag';
    var changed = false;
    if (_changed.contains(start)) changed = await _quietly(_read(start));

    // YAML Yugi has no Asian-English prints.
    final asked = DateTime.tryParse(_facts[start]?.askedOn ?? '');
    if (tag == 'JP' &&
        plain.isNotEmpty &&
        (asked == null ||
            DateTime.now().difference(asked) >= const Duration(days: 1))) {
      final facts = _facts[start] ??= _SetFacts();
      final found = {...facts.cards};
      final news = await _each(plain.entries, workers: 6, (entry) async {
        final MapEntry(key: number, value: card) = entry;
        final raw = await _yaml(card);
        final sets = ((raw?['sets'] as Map?)?['ja'] as List?) ?? const [];
        for (final set in sets) {
          if (set['set_number'] != '$start$number') continue;
          if (set['set_name'] case final String name) {
            facts.names[number] = name;
          }
          final rarities = [
            for (final rarity in (set['rarities'] as List?) ?? const [])
              ?cleanRarity(rarity as String?),
          ];
          if (rarities.isEmpty) continue;
          facts.rarities[number] = rarities;
          if (card.konamiId case final id?) found[number] = id;
          return true;
        }
        return false;
      });
      changed |= news;
      facts
        ..cards = found
        ..askedOn = _today();
    }
    await _save();
    return changed;
  }

  Future<Map<String, dynamic>?> _yaml(YgoCard card) async {
    if (card.id > 99999999) return null;
    final name = '${card.id}'.padLeft(8, '0');
    final response = await _getIfThere('$_yamlCards/$name.json');
    return response == null ? null : _json(response) as Map<String, dynamic>;
  }

  Future<http.Response> _get(String url) async {
    final response = await _gate.run(
      () => _client
          .get(Uri.parse(url), headers: httpHeaders)
          .timeout(const Duration(seconds: 20)),
    );
    if (response.statusCode != 200) throw HttpStatusError(response.statusCode);
    return response;
  }

  Future<http.Response?> _getIfThere(String url) async {
    try {
      return await _get(url);
    } on HttpStatusError catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  static Object? _json(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes));

  Future<void> _save() => writeAtomically(
    _file,
    utf8.encode(
      jsonEncode({
        'revision': _revision,
        'changed': _changed.toList(),
        'aeList': _aeList?.toJson(),
        'aeNext': _aeNext?.toJson(),
        'sets': {
          for (final MapEntry(:key, :value) in _facts.entries)
            key: value.toJson(),
        },
        'tcg': _tcgDates,
        'tcgAt': _tcgAt?.toIso8601String(),
        'at': _checkedAt?.toIso8601String(),
        'pages': {
          for (final MapEntry(key: id, value: (page, day, picture))
              in _pages.entries)
            '$id': [page, day, ?picture],
        },
      }),
    ),
  );

  static GameFormat _formatOf(String start) =>
      start.endsWith('-AE') ? GameFormat.ae : GameFormat.ocg;

  /// The letters in front of the number. The packs of a tournament season
  /// share a code, and there the first digit tells them apart.
  static String _partOf(String start, String number) {
    final letters = number.replaceFirst(RegExp(r'\d.*$'), '');
    return letters.isEmpty && _tournament.hasMatch(start) ? number[0] : letters;
  }

  /// Names of products without a Japanese edition that could provide one.
  static String? _nameOf(String start, String part) {
    final booster = _booster.firstMatch(start);
    if (booster != null) return 'Creation Pack ${booster[1]}';
    final tournament = _tournament.firstMatch(start);
    return tournament == null || int.tryParse(part) == null
        ? null
        : 'Tournament Pack 20${tournament[1]} Vol.$part';
  }

  static final _booster = RegExp(r'^CR(\d\d)-AE$');
  static final _tournament = RegExp(r'^(\d\d)AT-AE$');

  static String _today() => _daysAgo(0);
  static String _daysAgo(int days) => DateTime.now()
      .subtract(Duration(days: days))
      .toIso8601String()
      .substring(0, 10);
}
