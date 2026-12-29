import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/set_source.dart';
import 'package:duel_companion/logic/card_codes.dart';
import 'package:duel_companion/logic/card_search.dart';
import 'package:duel_companion/logic/code_table.dart';
import 'package:duel_companion/logic/early_cards.dart';
import 'package:duel_companion/logic/rarities.dart';
import 'package:duel_companion/logic/reveal_order.dart';
import 'package:duel_companion/logic/set_catalog.dart';
import 'package:duel_companion/logic/set_search.dart';
import 'package:duel_companion/models/card.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const today = '2026-12-25';

Map<String, dynamic> shipped(String asset) =>
    jsonDecode(utf8.decode(gzip.decode(File(asset).readAsBytesSync())))
        as Map<String, dynamic>;

/// "Premium Pack 2027" (out) and "Pride and Soul" (being revealed), as they
/// were on 2026-12-25, with the lists that ship with the app.
final _official = [
  for (final raw in jsonDecode(fixture('set_cards.json')) as List)
    YgoCard.fromSlim(
      jsonDecode(jsonEncode(slimFromApi(raw as Map<String, dynamic>)))
          as Map<String, dynamic>,
    ),
];
final _pages = [
  for (final MapEntry(:key, :value)
      in (jsonDecode(fixture('paso_pages.json')) as Map<String, dynamic>)
          .entries)
    EarlyCard.fromYamlYugi(
      int.parse(key),
      'sha',
      value as Map<String, dynamic>,
    ),
];
final _early = mergeEarly(_official, _pages, today: DateTime(2026, 12, 25));
final all = [..._official, ..._early.cards];
final byId = {for (final c in all) c.id: c};

final codes = shipped(codesAsset);
final table = () {
  final table = CodeTable(
    sets: List.from(codes['sets'] as List),
    rarities: List.from(codes['rarities'] as List),
  );
  for (final c in all) {
    final stored =
        codes['konami']['${c.konamiId}'] ?? codes['passcode']['${c.id}'];
    table.addCard(
      c.id,
      stored: stored == null ? null : List.from(stored as List),
    );
  }
  _early.codes.forEach(table.addOnline);
  return table;
}();
late final SetCatalog catalog;

CardSet set(String code, GameFormat region, [SetCatalog? from]) =>
    (from ?? catalog).sets.singleWhere(
      (s) => s.code == code && s.region == region,
    );

Future<void> main() async {
  catalog = await SetCatalog.build(
    table,
    dates: Map.from(codes['dates'] as Map),
    cardDates: {
      for (final c in all) c.id: [c.tcgDate, c.ocgDate, c.aeDate],
    },
    today: today,
  );

  group('a set that is out', () {
    final pack = set('27PP', GameFormat.ocg);
    final entries = catalog.entries(pack, table);

    test('has its name, date and cards in number order', () {
      expect(pack.name, 'Premium Pack 2027');
      expect(pack.date, '2026-12-19');
      expect(pack.isUpcoming(today), isFalse);
      expect(entries.map((e) => e.number), [
        for (var i = 1; i <= 32; i++) '$i'.padLeft(3, '0'),
      ]);
    });

    test('knows the kinds of print', () {
      int count(String rarity) =>
          entries.where((e) => e.rarities.contains(rarity)).length;
      expect(count('Common'), 20);
      expect(count('Normal Parallel Rare'), 20);
      expect(count('Super Rare'), 20);
      expect(count('Secret Rare'), 32);
      expect(count('Secret Rare (Special Red Version)'), 32);
      expect(entries.first.rarities.first, 'Common');
    });

    test('tells new cards from reprints', () {
      final fresh = [for (final e in entries) isNewIn(pack, byId[e.cardId]!)];
      expect(fresh.where((n) => n == true), hasLength(20));
      expect(fresh.where((n) => n == false), hasLength(12));
      expect(fresh.first, isTrue); // Bau the Black Dog Beast
    });
  });

  group('a set that is being revealed', () {
    final pride = set('PASO', GameFormat.ocg);
    final entries = catalog.entries(pride, table);

    test('includes its bonus pack and gets the date of its cards', () {
      expect(pride.name, 'Pride and Soul');
      expect(pride.date, '2027-01-23');
      expect(entries.map((e) => e.part).toSet(), {'', 'S'});
      expect(entries.last.number, 'S14');
    });

    test('shows which numbers are missing', () {
      expect(isIncomplete(pride, (id) => byId[id], today), isTrue);
      final missing = missingNumbers(entries);
      expect(missing.take(9), [5, 6, 7, 8, 9, 21, 23, 25, 26]);
      expect(missing.last, 80);
      expect(progressOf(entries), (known: 52, total: 80));
    });

    test('its cards are new, those of the bonus pack are not', () {
      for (final entry in entries) {
        expect(
          isNewIn(pride, byId[entry.cardId]!),
          entry.part.isEmpty,
          reason: entry.number,
        );
      }
    });
  });

  test('a card that is not out in the region yet is new there', () {
    final pack = set('27PP', GameFormat.ocg);
    final card = all.firstWhere((c) => c.inOcg && !c.inTcg && !c.early);
    final tcg = CardSet(
      region: GameFormat.tcg,
      code: 'IMPH',
      name: 'Immortal Phoenix',
      cards: [card.id],
      date: '2027-01-28',
    );
    expect(isNewIn(tcg, card), isTrue);
    expect(isNewIn(pack, card), isNotNull);
  });

  test('cards without a number yet count as known', () {
    SetEntry entry(int id, String number) => SetEntry(id, number, const []);
    final entries = [
      for (final i in [0, 1, 2, 3, 5, 9]) entry(i, '00$i'),
      entry(20, '0??'),
      entry(21, '???'),
    ];
    expect(progressOf(entries), (known: 8, total: 11));
    expect(missingNumbers(entries), [4, 6, 7, 8, 10]);
    expect(entries.last.part, unnumbered);

    // The number turns up elsewhere: that is one card, not two.
    CardPrint print(String after) =>
        CardPrint(GameFormat.tcg, 'MZMC-', const ['EN'], after, null, const []);
    expect(
      withoutPlaceholders([print('0??'), print('036')]).map((p) => p.after),
      ['036'],
    );
    expect(withoutPlaceholders([print('0??')]), hasLength(1));
  });

  test('a set without gaps is not called incomplete', () {
    SetEntry entry(int i) => SetEntry(i, '$i'.padLeft(3, '0'), const []);
    expect(progressOf([for (var i = 1; i <= 43; i++) entry(i)]), isNull);
    expect(progressOf([for (var i = 0; i <= 43; i++) entry(i)]), isNull);
    expect(
      progressOf([
        for (final i in [1, 2, 3, 5, 6]) entry(i),
      ]),
      (known: 5, total: 10),
    );
  });

  test('latest reveals come first, whatever their release date', () {
    final order = RevealOrder.fromJson(shipped(extrasAsset));
    for (final card in all) {
      order.apply(card, page: _early.pages[card.id]?.page, today: today);
    }
    final names = [for (final c in searchCards(all, '').cards) c.name];
    // Revealed on 24 December.
    expect(names.first, contains('Zenet'));
    final pages = [
      for (final c in searchCards(all, '').cards)
        if (c.revealPage > 0) c.revealPage,
    ];
    expect(pages.take(50), pages.take(50).toList()..sort((a, b) => b - a));
    // Cards of the pack that is out were revealed before all of these.
    int first(String code) => searchCards(
      all,
      '',
    ).cards.indexWhere((c) => table.prints(c.id).any((p) => p.setCode == code));
    expect(first('PASO'), lessThan(first('27PP')));
  });

  test('latest releases start with cards that are out', () {
    List<YgoCard> sorted(GameFormat format) => searchCards(
      all,
      '',
      sort: CardSort.released,
      format: format,
      today: today,
    ).cards;
    final ocg = [for (final c in sorted(GameFormat.ocg)) c.ocgDate];
    expect(ocg.first, '2026-12-19');
    final out = ocg.takeWhile((d) => d != null && d.compareTo(today) <= 0);
    final coming = ocg.skip(out.length).nonNulls.toList();
    expect(out, isNotEmpty);
    expect(coming, isNotEmpty);
    expect(coming.every((d) => d.compareTo(today) > 0), isTrue);
    expect(coming, [...coming]..sort());
    // What is not in the format at all goes last.
    expect(sorted(GameFormat.tcg).last.inTcg, isFalse);
  });

  group('finding sets', () {
    CardSet named(String code, String name, [GameFormat? region]) => CardSet(
      region: region ?? GameFormat.ocg,
      code: code,
      name: name,
      cards: const [1],
    );
    final sets = [
      named('PASO', 'Pride and Soul'),
      named('RA05', 'Rarity Collection 5', GameFormat.tcg),
      named('LOB', 'Legend of Blue Eyes White Dragon', GameFormat.tcg),
      named('LOB', 'Legend of Blue Eyes White Dragon', GameFormat.ae),
      named('SOVR', 'Stardust Overdrive'),
    ];
    List<String> find(String query) => [
      for (final s in searchSets(sets, query).sets) s.code,
    ];

    test('by code, name, words, or the code of a card', () {
      expect(find('paso'), ['PASO']);
      expect(find('LOB'), ['LOB', 'LOB']);
      expect(find('PASO-JP034'), ['PASO']);
      expect(find('pride'), ['PASO']);
      expect(find('white legend'), ['LOB', 'LOB']);
      expect(find(''), hasLength(5));
      expect(find('zzzzzz'), isEmpty);
    });

    test('despite a typing mistake', () {
      final found = searchSets(sets, 'startdust overdrive');
      expect(found.approximate, isTrue);
      expect(found.sets.single.code, 'SOVR');
    });
  });

  test('editions of one product are counted once', () async {
    final table =
        CodeTable(
            sets: ['Set A', 'Set B', 'Set A +1 Bonus Pack', 'Promo'],
            rarities: ['Common', 'Ultra Rare'],
          )
          // Numbered anew for Europe, and printed in other languages.
          ..addCard(1, stored: ['AAA-;EN,DE;001;0;1|AAA-;E;007;0;1'])
          ..addCard(2, stored: ['AAA-;FR;002;0;'])
          ..addCard(3, stored: ['', 'AAA-;JP;003;1;0|AAA-;JP;S01;2;1'])
          ..addCard(4, stored: ['', 'AAA-;KR;004;1;0'])
          ..addCard(5, stored: ['', 'AAA-;JP;005;1;0.1', 'AAA-;AE;005;1;'])
          ..addCard(6, stored: ['AAA-;EN;SP1;3;0']);
    final catalog = await SetCatalog.build(
      table,
      dates: {'tcg|Set A': '2020-01-01', 'ocg|AAA|Set B': '2019-01-01'},
    );
    List<String> numbers(CardSet set) => [
      for (final e in catalog.entries(set, table)) e.number,
    ];
    final tcg = catalog.sets.where((s) => s.region == GameFormat.tcg);
    expect(
      {for (final s in tcg) s.name: numbers(s)},
      {
        'Set A': ['001'],
        'Promo': ['SP1'],
      },
    );
    final ocg = set('AAA', GameFormat.ocg, catalog);
    expect(ocg.name, 'Set B');
    expect(ocg.date, '2019-01-01');
    expect(numbers(ocg), ['003', '005', 'S01']);
    final ae = set('AAA', GameFormat.ae, catalog);
    expect(numbers(ae), ['005']);
    expect(catalog.entries(ae, table).single.rarities, isEmpty);
    // The tab with the codes of a card leads to these.
    expect(catalog.setOf(table.prints(3).last)?.name, 'Set B');
    expect(catalog.setOf(table.prints(4).single)?.cards, isNot(contains(4)));
  });

  group('rarities', () {
    test('slips in the source are put right', () {
      expect(cleanRarity('PLatinum Secret Rare'), 'Platinum Secret Rare');
      expect(cleanRarity('Starfoil'), 'Starfoil Rare');
      for (final other in ['New', '2', 'Reprint', 'European debut', '', null]) {
        expect(cleanRarity(other), isNull, reason: '$other');
      }
      expect(cleanRarity('Diamond Rare'), 'Diamond Rare');
    });

    test('go from common to rare', () {
      final list = ['Starlight Rare', 'Common', 'Ultra Rare', 'Super Rare'];
      expect(list..sort(compareRarities), [
        'Common',
        'Super Rare',
        'Ultra Rare',
        'Starlight Rare',
      ]);
      expect(rarityLetters('Quarter Century Secret Rare'), 'QCScR');
      expect(rarityLetters('Diamond Rare'), 'DR');
    });

    test('of the card data are kept with its codes', () {
      final slim = slimFromApi({
        'id': 1,
        'name': 'x',
        'card_sets': [
          for (final (code, rarity) in [
            ('RA05-EN001', 'Ultra Rare'),
            ('RA05-EN001', 'Secret Rare'),
            ('AB01-EN001', 'New'),
          ])
            {'set_code': code, 'set_name': 'x', 'set_rarity': rarity},
        ],
      });
      expect(slim['c'], 'RA05-EN001=Ultra_Rare,Secret_Rare AB01-EN001');
      final table = CodeTable()..addCard(1, english: slim['c'] as String);
      expect(table.prints(1).map((p) => (p.codes.single, p.rarities.length)), [
        ('RA05-EN001', 2),
        ('AB01-EN001', 0),
      ]);
      expect(table.search('RA05-EN001').keys, [1]);
    });

    test('found online are added to a code without any', () {
      final table = CodeTable()
        ..addOnline(1, const [DatedCode(GameFormat.ocg, 'NEW1-JP001', null)]);
      const found = DatedCode(GameFormat.ocg, 'NEW1-JP001', null, 'New Set', [
        'Super Rare',
      ]);
      expect(table.addOnline(1, const [found]), isTrue);
      expect(table.prints(1).single.rarities, ['Super Rare']);
      expect(table.prints(1).single.set, 'New Set');
      expect(table.addOnline(1, const [found]), isFalse);
    });
  });

  test('codes stored by an older app are still understood', () {
    // It counted Asian-English codes as OCG, and kept no rarities.
    final old = DatedCode.fromJson(['ocg', 'CR13-AE001', '2026-10-10']);
    expect((old.format, old.set), (GameFormat.ae, null));
    expect(old.rarities, isEmpty);
    final code = DatedCode.fromJson(['ocg', 'PASO-JP001', null, 'Pride']);
    expect((code.format, code.set), (GameFormat.ocg, 'Pride'));
    const full = DatedCode(GameFormat.ocg, 'A-JP001', null, null, ['Common']);
    final back = DatedCode.fromJson(
      jsonDecode(jsonEncode(full.toJson())) as List,
    );
    expect((back.set, back.rarities.single), (null, 'Common'));
  });
}
