import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/deck_repository.dart';
import 'package:duel_companion/data/ruling_repository.dart';
import 'package:duel_companion/logic/card_search.dart';
import 'package:duel_companion/logic/early_cards.dart';
import 'package:duel_companion/logic/reveal_order.dart';
import 'package:duel_companion/models/card.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

// Pages of YAML Yugi, as they were on 2026-12-25.
const adjat = 1252582; // PASO-JP034, a Fusion Monster
const nun = 1251502; // 26TP-JP401, a Normal Monster
const gate = 1251955; // PASO-JP047, a Link Monster
const papaparty = 1248673; // PASO-JP031, a Fusion Pendulum Monster
const machine = 1237326; // MZMC-EN001, effect not known
const adjatName = 'Tau-Zenet Adjat the Unleashed Divine Light Gear';

List<int> page(int id) =>
    File('test/fixtures/early/$id.json').readAsBytesSync();

String blobSha(List<int> bytes) =>
    '${sha1.convert([...utf8.encode('blob ${bytes.length}\x00'), ...bytes])}';

EarlyCard early(int id, {String? goneOn}) => EarlyCard.fromYamlYugi(
  id,
  'sha',
  jsonDecode(utf8.decode(page(id))) as Map<String, dynamic>,
).leftOn(goneOn);

/// A card of YGOPRODeck that is not out yet.
Map<String, dynamic> upcoming(
  int id,
  String name, {
  int? temporaryId,
  int? konamiId,
}) => {
  'id': id,
  'name': name,
  'humanReadableCardType': 'Effect Monster',
  'frameType': 'effect',
  'desc': 'Text',
  'race': 'Illusion',
  'archetype': 'Zenet',
  'atk': 0,
  'def': 0,
  'level': 1,
  'card_images': [
    {'id': id},
  ],
  'misc_info': [
    {
      'formats': ['OCG'],
      'ocg_date': '2027-01-23',
      'beta_id': ?temporaryId,
      'konami_id': ?konamiId,
    },
  ],
};

/// A page of YAML Yugi for one of those.
List<int> pageFor(String name, String code, {String set = 'Pride and Soul'}) =>
    utf8.encode(
      jsonEncode({
        'konami_id': null,
        'password': null,
        'name': {'en': name},
        'text': {'en': 'Text'},
        'card_type': 'Monster',
        'monster_type_line': 'Illusion / Effect',
        'attribute': 'DARK',
        'level': 1,
        'atk': 0,
        'def': 0,
        'sets': {
          'ja': [
            {'set_number': code, 'set_name': set},
          ],
        },
      }),
    );

/// Three cards both sources have, which is enough to see how numbers work.
final known = {
  for (final (i, number) in ['001', '002', '003'].indexed)
    100 + i: ('Known $number', 'PASO-JP$number', 101404001 + i),
};
final knownCards = [
  for (final (name, _, id) in known.values) upcoming(id, name),
];
List<YgoCard> parsed(List<Map<String, dynamic>> raw) => [
  for (final c in raw)
    YgoCard.fromSlim(
      jsonDecode(jsonEncode(slimFromApi(c))) as Map<String, dynamic>,
    ),
];
final knownPages = [
  for (final MapEntry(key: id, value: (name, code, _)) in known.entries)
    EarlyCard.fromYamlYugi(
      id,
      'sha',
      jsonDecode(utf8.decode(pageFor(name, code))) as Map<String, dynamic>,
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 12, 25);

  group('reading a page', () {
    test('a Fusion Monster', () {
      final card = early(adjat).slim!;
      expect(card['n'], adjatName);
      expect(card['t'], 'Fusion Effect Monster');
      expect(card['f'], 'fusion');
      expect((card['r'], card['at'], card['l']), ('Zombie', 'DARK', 8));
      expect((card['a'], card['df']), (2500, 3200));
      expect(card['d'], startsWith('1 "Zenet" monster + 1 Normal Monster'));
    });

    test('a Normal Monster', () {
      final card = early(nun).slim!;
      expect((card['t'], card['f']), ('Normal Monster', 'normal'));
      expect((card['a'], card['df'], card['l']), (0, 0, 2));
    });

    test('a Link Monster has arrows, and neither Level nor DEF', () {
      final card = early(gate).slim!;
      expect((card['t'], card['f']), ('Link Effect Monster', 'link'));
      expect(card['lk'], 3);
      expect(card['lm'], ['Bottom-Left', 'Bottom-Right', 'Top']);
      expect(card.containsKey('df') || card.containsKey('l'), isFalse);
    });

    test('a Pendulum Monster has both texts', () {
      final card = early(papaparty).slim!;
      expect(card['f'], 'fusion_pendulum');
      expect(card['s'], 0);
      expect(card['d'], startsWith('[ Pendulum Effect ]\n'));
      expect(card['d'], contains('\n\n[ Monster Effect ]\n'));
    });

    test('codes keep their region, without those not known yet', () {
      expect(early(adjat).codes.map((c) => (c.format, c.code)), [
        (GameFormat.ocg, 'PASO-JP034'),
        (GameFormat.ocg, 'PASO-SC034'),
      ]);
      final vague = EarlyCard.fromYamlYugi(
        1,
        'sha',
        jsonDecode(utf8.decode(pageFor('Vague', 'SDHF-EN???')))
            as Map<String, dynamic>,
      );
      expect(vague.codes, isEmpty);
    });

    test('is the same after storing it', () {
      final card = early(adjat, goneOn: '2026-12-25');
      final json = jsonDecode(jsonEncode(card.toJson()));
      final again = EarlyCard.fromJson(adjat, json as Map<String, dynamic>);
      expect(jsonEncode(again.toJson()), jsonEncode(card.toJson()));
      expect(again.goneOn, '2026-12-25');
    });
  });

  group('merging', () {
    EarlyCards merge(
      List<EarlyCard> pages, [
      List<Map<String, dynamic>> more = const [],
    ]) => mergeEarly(parsed([...knownCards, ...more]), [
      ...knownPages,
      ...pages,
    ], today: today);

    test('adds only what YGOPRODeck lacks', () {
      final merged = merge([early(adjat), early(machine)]);
      // The effect of the machine is not known, but its name and picture are.
      expect(merged.cards.map((c) => c.name), [
        'Pendulum Machine of Misery',
        adjatName,
      ]);
      final unknown = merged.cards.first;
      expect((unknown.desc, unknown.atk, unknown.level), ('', 1750, 6));
      expect(merged.pages[unknown.id]!.picture, endsWith('-OW.png'));
      final card = merged.cards.last;
      expect(card.early, isTrue);
      expect((card.inOcg, card.inTcg), (true, false));
      expect(card.isExtraDeck && card.canBeInDeck, isTrue);
      expect(card.archetype, 'Zenet');
    });

    test('foresees the number and the date from the set code', () {
      final card = merge([early(adjat)]).cards.single;
      expect(card.id, 101404034);
      expect(card.ocgDate, '2027-01-23');
      expect(card.temporaryId, 2000000000 + adjat);
    });

    test('makes a number up when the set is new', () {
      final card = merge([early(nun)]).cards.single;
      expect(card.id, 2000000000 + nun);
      expect(card.newestDate(GameFormat.ocg), isNull);
    });

    test('does not trust sets whose numbers do not line up', () {
      final odd = EarlyCard.fromYamlYugi(
        200,
        'sha',
        jsonDecode(utf8.decode(pageFor('Odd', 'PASO-JP050')))
            as Map<String, dynamic>,
      );
      final merged = merge([early(adjat), odd], [upcoming(100461007, 'Odd')]);
      expect(merged.cards.single.id, 2000000000 + adjat);
    });

    test('knows a card under another name by its number', () {
      final merged = merge(
        [early(adjat)],
        [upcoming(101404034, 'Adjat, Gear of Light')],
      );
      expect(merged.cards, isEmpty);
      expect(merged.aliases[2000000000 + adjat]?.name, 'Adjat, Gear of Light');
      expect(merged.codes[101404034]!.first.code, 'PASO-JP034');
    });

    test('a card that left the list goes away, but not from decks', () {
      final recent = merge([early(adjat, goneOn: '2026-12-20')]);
      expect(recent.cards, hasLength(1));
      final old = merge([early(adjat, goneOn: '2026-11-01')]);
      expect(old.cards, isEmpty);
      expect(old.aliases[101404034]?.name, adjatName);
      expect(old.aliases[2000000000 + adjat]?.name, adjatName);
    });

    test('a bonus pack does not rename the product', () {
      final bonus = EarlyCard.fromYamlYugi(
        999,
        'sha',
        jsonDecode(utf8.decode(pageFor('Bonus', 'PASO-JPS13', set: 'Bonus')))
            as Map<String, dynamic>,
      );
      expect(merge([bonus]).setNames['PASO'], 'Pride and Soul');
    });

    test('the page number decides which card was revealed last', () {
      final merged = merge([early(nun), early(adjat)]);
      final all = [...parsed(knownCards), ...merged.cards];
      final order = RevealOrder.fromJson(
        jsonDecode(fixture('card_extras.json')) as Map<String, dynamic>,
      );
      for (final card in all) {
        order.apply(
          card,
          page: merged.pages[card.id]?.page,
          today: '2026-12-25',
        );
      }
      final names = searchCards(all, '').cards.map((c) => c.name).toList();
      expect(names.take(2), [adjatName, 'Nun of Eternal Decay']);
    });
  });

  group('in the app', () {
    late Directory dir;
    late Map<int, List<int>> files;
    late List<Map<String, dynamic>> extra;
    late String version;
    late int listStatus;
    late Set<int> stale;
    late List<String> asked;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('duel_companion_early');
      files = {
        for (final MapEntry(key: id, value: (name, code, _)) in known.entries)
          id: pageFor(name, code),
        adjat: page(adjat),
        nun: page(nun),
        machine: page(machine),
      };
      extra = [...knownCards];
      version = '1.0';
      listStatus = 200;
      stale = {};
      asked = [];
    });
    tearDown(() => dir.deleteSync(recursive: true));

    http.Response ok(Object json) =>
        http.Response.bytes(utf8.encode(jsonEncode(json)), 200);

    /// Changes whenever a file does.
    String listSha() => blobSha([
      for (final MapEntry(:key, :value) in files.entries) ...[key, ...value],
    ]);

    final client = MockClient((r) async {
      final path = r.url.path;
      if (path.endsWith('checkDBVer.php')) {
        return ok([
          {'database_version': version},
        ]);
      }
      if (path.endsWith('cardinfo.php')) {
        final data = jsonDecode(fixture('api_cards.json'))['data'] as List;
        return ok({
          'data': [...data, ...extra],
        });
      }
      asked.add(r.url.pathSegments.last);
      if (r.url.host == 'api.github.com') {
        if (listStatus != 200) return http.Response('', listStatus);
        if (path.endsWith('master:data')) {
          return ok({
            'tree': [
              {'path': 'cards', 'sha': listSha()},
              {'path': 'rush', 'sha': 'other'},
            ],
          });
        }
        expect(path, endsWith('/${listSha()}'));
        return ok({
          'truncated': false,
          'tree': [
            {'path': '00010000.json', 'sha': 'x'},
            {'path': 'yugipedia$adjat.yaml', 'sha': 'x'},
            for (final MapEntry(:key, :value) in files.entries)
              {'path': 'yugipedia$key.json', 'sha': blobSha(value)},
          ],
        });
      }
      final id = int.tryParse(
        RegExp(r'yugipedia(\d+)\.json$').firstMatch(path)?[1] ?? '',
      );
      final bytes = files[id];
      if (bytes == null) return http.Response('', 404);
      return http.Response.bytes(
        stale.contains(id) ? [...bytes, 32] : bytes,
        200,
      );
    });

    CardRepository repository() =>
        CardRepository(dir: dir, client: client, dataUrl: '');

    Future<CardRepository> updated() async {
      final repo = repository();
      await repo.download();
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      return repo;
    }

    test('new cards arrive, and are there offline later', () async {
      final repo = await updated();
      expect(repo.addedCards, 3);
      expect(repo.earlyCount, 3);
      expect(repo.byName(adjatName)?.wikiPicture, startsWith('TauZenetAdjat'));
      expect(repo.byName(adjatName)?.id, 101404034);
      expect(repo.byId(2000000000 + adjat)?.name, adjatName);

      final again = repository();
      await again.load();
      expect(again.byId(101404034)?.name, adjatName);
      expect(again.byName(adjatName)?.wikiPicture, startsWith('TauZenetAdjat'));
      expect(again.earlyCount, 3);
      expect(again.earlyCheckedAt, isNotNull);
      expect(again.addedCards, 0);
    });

    test('asks for nothing else while the list is the same', () async {
      final repo = await updated();
      asked.clear();
      expect(await repo.checkForUpdate(), UpdateResult.upToDate);
      expect(asked, ['master:data']);
      asked.clear();
      expect(await repo.checkIfDue(), UpdateResult.upToDate);
      expect(asked, isEmpty);
    });

    test('fetches only the pages that changed', () async {
      final repo = await updated();
      final json = jsonDecode(utf8.decode(files[nun]!)) as Map<String, dynamic>;
      (json['name'] as Map)['en'] = 'Nun of Endless Change';
      files[nun] = utf8.encode(jsonEncode(json));
      asked.clear();
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      expect(asked.where((p) => p.startsWith('yugipedia')), [
        'yugipedia$nun.json',
      ]);
      expect(repo.byName('Nun of Endless Change'), isNotNull);
      expect(repo.byName('Nun of Eternal Decay'), isNull);
      expect(repo.addedCards, 0);
    });

    test('an outdated copy is asked for again', () async {
      stale.add(adjat);
      final repo = await updated();
      expect(repo.byName(adjatName), isNull);
      expect(repo.earlyCount, 2);
      stale.clear();
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      expect(repo.byName(adjatName), isNotNull);
    });

    test('pages stored by an older app are read again', () async {
      await updated();
      final file = File('${dir.path}/early.json');
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
        ..remove('format');
      for (final card in (json['cards'] as Map).values) {
        for (final code in card['codes'] as List) {
          (code as List).length = 3;
        }
      }
      file.writeAsStringSync(jsonEncode(json));

      final next = repository();
      await next.load();
      final id = next.byName(adjatName)!.id;
      expect(next.earlyCodes[id]!.first.set, isNull);
      asked.clear();
      expect(await next.checkForUpdate(), UpdateResult.updated);
      expect(next.earlyCodes[id]!.first.set, 'Pride and Soul');
      expect(next.addedCards, 0);
      asked.clear();
      expect(await next.checkForUpdate(), UpdateResult.upToDate);
      expect(asked, contains('master:data'));
      expect(asked.where((a) => a.startsWith('yugipedia')), isEmpty);
    });

    test('works without YAML Yugi', () async {
      listStatus = 403;
      final repo = repository();
      await repo.download();
      expect(await repo.checkForUpdate(), UpdateResult.upToDate);
      expect(repo.earlyCount, 0);
      expect(repo.byId(101404001), isNotNull);
      // Its server had enough, so it is left alone for a while.
      asked.clear();
      await repo.checkIfDue();
      expect(asked, isEmpty);
    });

    test('decks follow a card until its passcode', () async {
      final repo = await updated();
      final decks = DeckRepository(dir: Directory('${dir.path}/decks'))
        ..follow(repo);
      final nunId = repo.byName('Nun of Eternal Decay')!.id;
      final deck = await decks.create(
        'Zenet',
        GameFormat.ocg,
        main: [nunId, nunId],
        extra: [101404034],
      );

      // YGOPRODeck lists both, one under another name.
      extra = [
        ...knownCards,
        upcoming(101404034, 'Adjat, Gear of Light'),
        upcoming(100465401, 'Nun of Eternal Decay'),
      ];
      version = '2.0';
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      expect(repo.addedCards, 0);
      expect(repo.cards.where((c) => c.early).map((c) => c.name), [
        'Pendulum Machine of Misery', // Still missing there.
      ]);
      expect(repo.byId(101404034)?.name, 'Adjat, Gear of Light');
      expect(repo.byId(101404034)?.early, isFalse);
      expect(deck.main, [100465401, 100465401]);

      // Both get their passcodes, and leave the list.
      extra = [
        ...knownCards,
        upcoming(11111111, 'Adjat, Gear of Light', temporaryId: 101404034),
        upcoming(22222222, 'Nun of Eternal Decay', temporaryId: 100465401),
      ];
      files
        ..remove(adjat)
        ..remove(nun);
      version = '3.0';
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      expect(deck.main, [22222222, 22222222]);
      expect(deck.extra, [11111111]);
      expect(repo.earlyCount, 1); // The machine.
    });

    test('codes of early and upcoming cards can be searched', () async {
      final repo = await updated();
      final codes = CodeRepository(
        cards: repo,
        rulings: RulingRepository(
          dir: Directory('${dir.path}/rulings'),
          client: client,
        ),
        dir: dir,
        assets: CodeAssets(),
      );
      addTearDown(codes.dispose);
      for (var i = 0; i < 1000 && !codes.ready; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(codes.search('paso-jp034').keys, [101404034]);
      // One YGOPRODeck has, but without its Japanese code.
      expect(codes.search('PASO-JP002').keys, [101404002]);
      expect(codes.search('PASO').keys, [
        101404001,
        101404002,
        101404003,
        101404034,
      ]);
      // Four products share these letters, so only the card itself knows.
      final nunCard = repo.byName('Nun of Eternal Decay')!;
      expect(codes.prints(nunCard).single.set, 'Tournament Pack 2026 Vol.4');
      final card = repo.byId(101404034)!;
      expect(codes.prints(card).single.set, 'Pride and Soul');
      expect(codes.saved(card).first.date, '2027-01-23');
    });
  });
}
