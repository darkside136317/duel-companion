import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/ruling_repository.dart';
import 'package:duel_companion/logic/deck_validator.dart';
import 'package:duel_companion/logic/set_catalog.dart';
import 'package:duel_companion/models/deck.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

const ashBlossom = 12950;
const potOfGreed = 4844;
const solemnJudgment = 4861;
const utopia = 9575;
const albion = 16195;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late bool online;
  late List<String> asked;

  /// What the servers answer besides the card data, by the end of the address.
  late Map<String, Object?> answers;

  final client = MockClient((r) async {
    if (!online) throw const SocketException('offline');
    final path = r.url.path;
    if (path.endsWith('cardinfo.php')) {
      return http.Response.bytes(utf8.encode(fixture('api_cards.json')), 200);
    }
    asked.add(path);
    for (final MapEntry(key: end, value: answer) in answers.entries) {
      if (!path.endsWith(end)) continue;
      return http.Response.bytes(
        utf8.encode(jsonEncode(answer)),
        200,
        headers: {'x-cache-revision': '33700'},
      );
    }
    return http.Response('', 404);
  });

  CardRepository repository() => CardRepository(
    dir: dir,
    client: client,
    dataUrl: '',
    assets: CodeAssets(),
  );

  Future<CodeRepository> codesOf(CardRepository repo) async {
    final codes = CodeRepository(
      cards: repo,
      rulings: RulingRepository(
        dir: Directory('${dir.path}/rulings'),
        client: client,
      ),
      dir: dir,
      assets: CodeAssets(),
    );
    while (!codes.ready) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return codes;
  }

  Map<String, dynamic> changed(List<String> starts) => {
    'data': {
      'idx': {
        'printcode': {for (final s in starts) s: 1},
      },
    },
  };

  Map<String, dynamic> printed(String language, String code, String date) => {
    'cardData': {
      language: {
        'prints': [
          {'code': code, 'date': date},
        ],
      },
    },
  };

  setUp(() {
    dir = Directory.systemTemp.createTempSync('duel_companion_sets');
    online = true;
    asked = [];
    answers = {
      'checkDBVer.php': [
        {'database_version': '1.0'},
      ],
      '/manifest/33684': null, // What the server says when nothing changed.
      'ocg-ae/current.vector.json': jsonDecode(fixture('ae_list.json')),
      'cardsets.php': <dynamic>[],
    };
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the AE edition works offline from the start', () async {
    final repo = repository();
    await repo.load();
    await repo.download();
    online = false;
    final next = repository();
    await next.load();
    final ash = next.byKonamiId(ashBlossom)!;
    expect(ash.inAe, isTrue);
    expect(ash.aeDate, '2024-01-20');
    expect(ash.ban(GameFormat.ae), BanStatus.semiLimited);
    // The two editions do not have the same list.
    final called = next.byName('Called by the Grave')!;
    expect(called.ban(GameFormat.ae), BanStatus.semiLimited);
    expect(called.ban(GameFormat.ocg), BanStatus.forbidden);
    expect(next.byKonamiId(potOfGreed)!.ban(GameFormat.ae).maxCopies, 0);
    expect(next.byKonamiId(solemnJudgment)!.ban(GameFormat.ae).maxCopies, 3);

    final missing = next.cards.firstWhere((c) => c.inOcg && !c.inAe);
    final deck = Deck(
      id: '1',
      name: 'x',
      format: GameFormat.ae,
      main: [ash.id, ash.id, ash.id, missing.id],
    );
    final issues = validateDeck(deck, next.byId);
    expect({
      for (final i in issues) i.type: i.cardName,
    }, containsPair(DeckIssueType.notReleased, missing.name));
    expect({
      for (final i in issues) i.type: i.limit,
    }, containsPair(DeckIssueType.tooManyCopies, 2));
  });

  test('a new AE set and a new list arrive by themselves', () async {
    final repo = repository();
    await repo.load();
    await repo.download();
    final card = repo.cards.firstWhere((c) => c.konamiId != null && !c.inAe);
    answers.addAll({
      '/manifest/33684': changed(['CR15-AE', 'QCCU-JP', 'GONE-AE']),
      '/printcode/CR15-AE': {'001': card.konamiId, 'S01': ashBlossom},
      '/data/card/${card.konamiId}': printed('ae', 'CR15-AE001', '2027-03-01'),
      '/data/card/$ashBlossom': printed('ae', 'CR15-AES01', '2027-03-01'),
      'ocg-ae/current.vector.json': {
        'date': '2027-01-01',
        'regulation': {'$ashBlossom': 0},
      },
      'ocg-ae/upcoming.vector.json': {
        'date': '2999-01-01',
        'regulation': {'$ashBlossom': 1},
      },
    });
    expect(await repo.checkForUpdate(), UpdateResult.updated);
    expect(repo.addedCards, 0);
    final now = repo.byKonamiId(card.konamiId!)!;
    expect((now.inAe, now.aeDate), (true, '2027-03-01'));
    final ash = repo.byKonamiId(ashBlossom)!;
    expect(ash.aeDate, '2024-01-20'); // Its first release stays.
    expect(
      (ash.banAe, ash.nextBanAe),
      (BanStatus.forbidden, BanStatus.limited),
    );
    // A set that is out for long is only read again when somebody opens it.
    expect(asked, isNot(contains(endsWith('QCCU-JP'))));

    final codes = await codesOf(repo);
    final set = codes.sets.singleWhere((s) => s.code == 'CR15');
    expect(set.name, 'Creation Pack 15');
    expect(set.date, '2027-03-01');
    expect(codes.entries(set).map((e) => e.number), ['001', 'S01']);

    // The same again after a restart without a connection.
    online = false;
    final next = repository();
    await next.load();
    expect(next.byKonamiId(card.konamiId!)!.inAe, isTrue);
    expect(next.byKonamiId(ashBlossom)!.banAe, BanStatus.forbidden);
    expect(next.sets.aeNext?.date, '2999-01-01');
  });

  test('checks rest for some hours, unless the user asks', () async {
    final repo = repository();
    await repo.load();
    await repo.download();
    await repo.checkIfDue();
    expect(asked, contains('/manifest/33684'));
    asked.clear();
    await repo.sets.check(repo.cards);
    expect(asked, isEmpty);
    answers['/manifest/33700'] = {'data': <String, dynamic>{}};
    await repo.checkForUpdate();
    expect(asked, contains('/manifest/33700'));
  });

  test('opening a Japanese set brings its kinds of print', () async {
    final repo = repository();
    await repo.load();
    await repo.download();
    final card = repo.byKonamiId(utopia)!;
    final file = '${card.id}'.padLeft(8, '0');
    answers.addAll({
      '/manifest/33684': changed(['NEWS-JP']),
      '/printcode/NEWS-JP': {'001': utopia},
      '/data/card/$utopia': printed('ja', 'NEWS-JP001', '2027-02-01'),
      '/data/cards/$file.json': {
        'yugipedia_page_id': 1,
        'sets': {
          'ja': [
            {
              'set_number': 'NEWS-JP001',
              'set_name': 'News Pack',
              'rarities': ['Ultra Rare', 'Common'],
            },
          ],
        },
      },
    });
    await repo.checkForUpdate();
    final codes = await codesOf(repo);
    final before = codes.sets.singleWhere((s) => s.code == 'NEWS');
    expect((before.name, before.date), (null, '2027-02-01'));
    expect(codes.entries(before).single.rarities, isEmpty);

    await codes.refreshSet(before);
    final after = codes.current(before);
    expect((after.name, after.date), ('News Pack', '2027-02-01'));
    expect(codes.entries(after).single.rarities, ['Common', 'Ultra Rare']);
    asked.clear();
    await codes.refreshSet(after);
    expect(asked, isEmpty);
  });

  test('a card that came later gets its place among the reveals', () async {
    final raw = jsonDecode(fixture('api_cards.json')) as Map<String, dynamic>;
    final late = (raw['data'] as List).firstWhere(
      (c) => c['name'] == 'Albion the Branded Dragon',
    );
    (late['misc_info'] as List).first
      ..['tcg_date'] = '2027-05-01'
      ..['ocg_date'] = '2027-04-01';
    final file = '${late['id']}'.padLeft(8, '0');
    answers['/data/cards/$file.json'] = {'yugipedia_page_id': 1300000};
    final repo = CardRepository(
      dir: dir,
      client: MockClient((r) async {
        if (r.url.path.endsWith('cardinfo.php')) {
          return http.Response.bytes(utf8.encode(jsonEncode(raw)), 200);
        }
        final request = http.Request('GET', r.url);
        return http.Response.fromStream(await client.send(request));
      }),
      dataUrl: '',
      assets: CodeAssets(),
    );
    await repo.load();
    await repo.download();
    expect(repo.byName('Albion the Branded Dragon')!.revealPage, 0);
    await repo.checkForUpdate();
    expect(repo.byName('Albion the Branded Dragon')!.revealPage, 1300000);
  });

  test('without any of these servers the rest still works', () async {
    answers.removeWhere((key, _) => key != 'checkDBVer.php');
    final repo = repository();
    await repo.load();
    await repo.download();
    expect(await repo.checkForUpdate(), UpdateResult.upToDate);
    expect(repo.byKonamiId(ashBlossom)!.banAe, BanStatus.semiLimited);
    final codes = await codesOf(repo);
    expect(codes.sets, isNotEmpty);
    await codes.refreshSet(
      codes.sets.firstWhere((s) => s.region == GameFormat.ae),
    );
    expect(isIncomplete(codes.sets.first, repo.byId, '2026-12-25'), isFalse);
  });
}
