import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/card_codes.dart';
import '../logic/code_table.dart';
import '../logic/set_catalog.dart';
import '../models/card.dart';
import '../models/game_format.dart';
import 'card_repository.dart';
import 'files.dart';
import 'ruling_repository.dart';

const codesAsset = 'assets/card_codes.json.gz';

/// Set codes of every card, and the sets they add up to.
///
/// The list inside the app covers all regions up to the day the app was built.
/// The card data adds English codes of newer cards, and all codes of those that
/// are not out yet. The rest, such as Japanese codes, is fetched card by card
/// and kept.
class CodeRepository extends ChangeNotifier {
  CodeRepository({
    required CardRepository cards,
    required RulingRepository rulings,
    required Directory dir,
    AssetBundle? assets,
  }) : _cards = cards,
       _rulings = rulings,
       _file = File(childPath(dir, 'codes.json')),
       _assets = assets ?? rootBundle {
    _cards.addListener(_update);
    _update();
  }

  final CardRepository _cards;
  final RulingRepository _rulings;
  final File _file;
  final AssetBundle _assets;

  List<YgoCard>? _source;

  /// What [_table] was made of.
  List<YgoCard>? _builtFrom;
  CodeTable _table = CodeTable();
  SetCatalog _catalog = SetCatalog.empty;
  Object _revision = Object();
  Future<void> _building = Future.value();

  /// Cards in the list inside the app, by Konami id, and the day it was made.
  Set<int> _listed = const {};
  DateTime? _listedOn;

  /// Codes fetched so far, by Konami id.
  Map<int, _Fetched>? _fetched;
  Future<void>? _fetching;
  DateTime? _completeAt;
  bool _disposed = false;

  /// Most cards asked about in one go. The rest follow next time.
  static const _batch = 200;

  /// Changes whenever other codes are in use.
  Object get revision => _revision;
  bool get ready => !_table.isEmpty;

  /// Every product, newest first.
  List<CardSet> get sets => _catalog.sets;
  List<SetEntry> entries(CardSet set) => _catalog.entries(set, _table);
  CardSet? setOf(CardPrint print) => _catalog.setOf(print);

  /// [set] as it is now, after its contents or its name may have changed.
  CardSet current(CardSet set) =>
      sets.where((s) => s.key == set.key).firstOrNull ??
      sets
          .where((s) => s.region == set.region && s.code == set.code)
          .firstOrNull ??
      set;

  /// Asks for what is missing about [set]: cards, name and kinds of print.
  Future<void> refreshSet(CardSet set) async {
    final plain = {
      for (final entry in entries(set))
        if (entry.rarities.isEmpty) entry.number: ?_cards.byId(entry.cardId),
    };
    if (!await _cards.sets.refresh(set, plain) || _disposed) return;
    if (set.region == GameFormat.ae) {
      _cards.reapply(); // The cards themselves tell if they are in this pool.
    } else {
      _builtFrom = null;
      await _rebuild();
    }
  }

  List<CardPrint> prints(YgoCard card) => _table.prints(card.id);
  Map<int, String> search(String query) => _table.search(query);
  String printed(YgoCard card, String key) => _table.printed(card.id, key);

  /// What was fetched for [card] before, with release dates.
  List<DatedCode> saved(YgoCard card) =>
      _fetched?[card.konamiId]?.codes ?? _cards.earlyCodes[card.id] ?? const [];

  @override
  void dispose() {
    _disposed = true;
    _cards.removeListener(_update);
    super.dispose();
  }

  void _changed() {
    if (_disposed) return;
    _revision = Object();
    notifyListeners();
  }

  void _update() {
    final cards = _cards.cards;
    if (identical(cards, _source) || cards.isEmpty) return;
    _source = cards;
    _completeAt = null;
    _rebuild().then((_) async {
      await _fetching; // One for the previous cards ends early.
      await fetchNew();
    });
  }

  /// One at a time, as the table takes a lot of memory while it is made. Those
  /// that waited find the latest cards, or nothing left to do.
  Future<void> _rebuild() => _building = _building.then((_) => _build());

  Future<void> _build() async {
    final cards = _source;
    if (_disposed || cards == null || identical(cards, _builtFrom)) return;
    try {
      final fetched = _fetched ??= await _readFetched();
      final asset = await _assets.load(codesAsset);
      final included = Map.of(fetched);
      final built = await _buildTable(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
        [for (final c in cards) (c.id, c.alternateIds, c.konamiId, c.tcgCodes)],
        _cards.setNames,
        {
          for (final MapEntry(:key, :value) in included.entries)
            key: value.codes,
        },
        _cards.earlyCodes,
        _cards.sets.codes,
        _cards.sets.dates,
        {
          for (final c in cards)
            if ((c.tcgDate ?? c.ocgDate ?? c.aeDate) != null)
              c.id: [for (final f in GameFormat.values) c.dateIn(f)],
        },
      );
      if (!identical(cards, _source)) return; // Newer cards came meanwhile.
      _builtFrom = cards;
      _table = built.table;
      _catalog = built.catalog;
      _listed = built.listed;
      _listedOn = built.on;
      for (final MapEntry(key: konamiId, :value) in fetched.entries) {
        if (identical(included[konamiId], value)) continue;
        final card = _cards.byKonamiId(konamiId);
        if (card != null) _table.addOnline(card.id, value.codes);
      }
      _changed();
    } catch (e) {
      debugPrint('Card codes are unavailable: $e');
    }
  }

  /// Asks for all codes of [card], and remembers those that were missing.
  Future<List<DatedCode>> refresh(YgoCard card) async {
    final konamiId = card.konamiId;
    if (konamiId == null) return const [];
    final codes = await _rulings.codes(konamiId);
    await _building;
    if (_table.addOnline(card.id, codes)) {
      _fetched?[konamiId] = _Fetched(DateTime.now(), codes);
      _changed();
      await _save();
    }
    return codes;
  }

  /// Fetches the codes of cards that came out after the app was built, so they
  /// can be searched for too. Does nothing once it has them all.
  Future<void> fetchNew() => _fetching ??= _fetchNew()
      .catchError((Object e) => debugPrint('New codes: $e'))
      .whenComplete(() => _fetching = null);

  Future<void> _fetchNew() async {
    final last = _completeAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(hours: 1)) {
      return;
    }
    final source = _source;
    final waiting = _cardsToAsk();
    var failures = 0;
    var changed = false;
    for (final (i, card) in waiting.take(_batch).indexed) {
      // With newer cards, it starts over.
      if (_disposed || !identical(source, _source)) break;
      final konamiId = card.konamiId!;
      try {
        final codes = await _rulings.codes(konamiId, keep: false);
        _fetched![konamiId] = _Fetched(DateTime.now(), codes);
        if (_table.addOnline(card.id, codes)) changed = true;
        failures = 0;
      } on HttpStatusError catch (e) {
        if (e.status != 404) break; // The server has a problem, or enough.
        _fetched![konamiId] = _Fetched(DateTime.now(), const []);
      } catch (_) {
        if (++failures >= 3) break; // Offline. The next time will do.
        continue;
      }
      if (i % 25 == 24) await _save();
      if (i == waiting.length - 1) _completeAt = DateTime.now();
    }
    if (waiting.isEmpty) _completeAt = DateTime.now();
    if (waiting.isNotEmpty) await _save();
    if (changed) _changed();
  }

  /// Newest first: cards the list inside the app is too old to have.
  List<YgoCard> _cardsToAsk() {
    final listedOn = _listedOn;
    if (listedOn == null) return const [];
    // Some time before that day, as cards take a while to be listed.
    final since = listedOn
        .subtract(const Duration(days: 90))
        .toIso8601String()
        .substring(0, 10);
    String date(YgoCard c) => c.newestDate(GameFormat.ocg) ?? '';
    final retry = DateTime.now().subtract(const Duration(days: 7));
    return [
      for (final card in _source ?? const <YgoCard>[])
        if (card.konamiId case final konamiId?)
          if (!_listed.contains(konamiId) &&
              date(card).compareTo(since) >= 0 &&
              (_fetched?[konamiId]?.isDue(retry) ?? true))
            card,
    ]..sort((a, b) => date(b).compareTo(date(a)));
  }

  Future<Map<int, _Fetched>> _readFetched() async {
    try {
      if (!await _file.exists()) return {};
      final json = jsonDecode(await _file.readAsString());
      return {
        for (final MapEntry(:key, :value) in (json as Map).entries)
          int.parse(key as String): _Fetched.fromJson(value as Map),
      };
    } catch (e) {
      debugPrint('Fetched codes are unreadable: $e');
      return {};
    }
  }

  Future<void> _save() => writeAtomically(
    _file,
    utf8.encode(
      jsonEncode({
        for (final MapEntry(:key, :value) in (_fetched ?? const {}).entries)
          '$key': value.toJson(),
      }),
    ),
  );
}

class _Fetched {
  const _Fetched(this.at, this.codes);
  final DateTime at;
  final List<DatedCode> codes;

  /// Asked before [retry] and still without Japanese codes.
  bool isDue(DateTime retry) =>
      at.isBefore(retry) && !codes.any((c) => c.format == GameFormat.ocg);

  factory _Fetched.fromJson(Map<dynamic, dynamic> json) =>
      _Fetched(DateTime.parse(json['at'] as String), [
        for (final code in json['codes'] as List)
          DatedCode.fromJson(code as List),
      ]);

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'codes': [for (final code in codes) code.toJson()],
  };
}

/// Runs elsewhere, with nothing but plain data captured.
Future<({CodeTable table, SetCatalog catalog, Set<int> listed, DateTime? on})>
_buildTable(
  Uint8List asset,
  List<(int, List<int>, int?, String?)> cards,
  Map<String, String> setNames,
  Map<int, List<DatedCode>> fetched,
  Map<int, List<DatedCode>> early,
  Map<int, List<DatedCode>> later,
  SetDates dates,
  Map<int, CardDates> cardDates,
) => inBackground(() async {
  final today = DateTime.now().toIso8601String().substring(0, 10);
  final json =
      jsonDecode(utf8.decode(await gunzip(asset))) as Map<String, dynamic>;
  final byKonamiId = json['konami'] as Map<String, dynamic>;
  final byPasscode = json['passcode'] as Map<String, dynamic>;
  final table = CodeTable(
    sets: List.from(json['sets'] as List),
    rarities: List.from(json['rarities'] as List),
    setNames: setNames,
  );
  for (final (id, alternateIds, konamiId, english) in cards) {
    final stored = byKonamiId['$konamiId'] ?? byPasscode['$id'];
    table.addCard(
      id,
      alternateIds: alternateIds,
      stored: stored == null ? null : List<String>.from(stored as List),
      english: english,
    );
    if (pause() case final turn?) await turn;
  }
  // Last, when the names of all products are known.
  for (final (id, _, konamiId, _) in cards) {
    if (early[id] case final codes?) table.addOnline(id, codes);
    if (later[konamiId] case final codes?) table.addOnline(id, codes);
    if (fetched[konamiId] case final codes?) table.addOnline(id, codes);
  }
  return (
    table: table,
    catalog: await SetCatalog.build(
      table,
      dates: {...Map.from(json['dates'] as Map), ...dates},
      cardDates: cardDates,
      today: today,
      pause: pause,
    ),
    listed: {for (final id in byKonamiId.keys) int.parse(id)},
    on: DateTime.tryParse(json['made'] as String? ?? ''),
  );
});
