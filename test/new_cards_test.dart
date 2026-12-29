import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/deck_repository.dart';
import 'package:duel_companion/data/files.dart';
import 'package:duel_companion/data/ruling_repository.dart';
import 'package:duel_companion/logic/ydk_codec.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

const temporary = 101404061;
const printed = 12345678;
const decodeTalker = 1861629;

/// "Amazoness Pride" before its release, and after it.
Map<String, dynamic> _pride({required bool released}) => {
  'id': released ? printed : temporary,
  'name': 'Amazoness Pride',
  'type': 'Spell Card',
  'humanReadableCardType': 'Continuous Spell',
  'frameType': 'spell',
  'desc': 'Text',
  'race': 'Continuous',
  'card_images': [
    {'id': released ? printed : temporary},
  ],
  'misc_info': [
    {
      'formats': ['OCG'],
      'ocg_date': '2027-01-23',
      if (released) ...{'beta_id': temporary, 'konami_id': 23999},
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late bool released;
  late bool online;
  late List<String> asked;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('duel_companion_new');
    released = false;
    online = true;
    asked = [];
  });
  tearDown(() => dir.deleteSync(recursive: true));

  http.Response ok(Object json) =>
      http.Response.bytes(utf8.encode(jsonEncode(json)), 200);

  final client = MockClient((r) async {
    if (!online) throw const SocketException('offline');
    final path = r.url.path;
    if (path.endsWith('checkDBVer.php')) {
      return ok([
        {'database_version': released ? '2.0' : '1.0'},
      ]);
    }
    if (path.endsWith('cardinfo.php')) {
      final data = jsonDecode(fixture('api_cards.json'))['data'] as List;
      return ok({
        'data': [...data, _pride(released: released)],
      });
    }
    if (r.url.host == 'api.github.com') return http.Response('', 404);
    asked.add(path);
    if (path != '/data/card/23999') return http.Response('', 404);
    return ok({
      'cardData': {
        'ko': {
          'prints': [
            {'code': 'ST17-KR999', 'date': '2027-06-01'},
          ],
        },
        'ja': {
          'prints': [
            {'code': 'ST17-JP999', 'date': '2027-01-23'},
          ],
        },
      },
    });
  });

  CardRepository cardRepository() =>
      CardRepository(dir: dir, client: client, dataUrl: '');

  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 1000 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue);
  }

  group('a card that gets its passcode', () {
    late CardRepository repo;
    late DeckRepository decks;

    Directory folder() => Directory('${dir.path}/decks');

    setUp(() async {
      repo = cardRepository();
      await repo.download();
      decks = DeckRepository(dir: folder())..follow(repo);
      await decks.create(
        'Amazoness',
        GameFormat.ocg,
        main: [temporary, decodeTalker, temporary],
        side: [temporary],
      );
      await decks.create('Other', GameFormat.ocg, main: [decodeTalker]);
    });

    void expectCorrected(DeckRepository decks) {
      final deck = decks.decks.firstWhere((d) => d.name == 'Amazoness');
      expect(deck.main, [printed, decodeTalker, printed]);
      expect(deck.side, [printed]);
      expect(deck.count(printed), 3);
      // Correcting a deck is not the same as working on it.
      expect(decks.decks.first.name, 'Other');
    }

    test('stays in the deck when the update arrives', () async {
      expect(repo.byId(temporary)?.name, 'Amazoness Pride');
      released = true;
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      expect(repo.byId(printed)?.name, 'Amazoness Pride');
      expect(repo.addedCards, 0); // It only changed its number.
      expectCorrected(decks);

      // Saved that way, too.
      await decks.save(decks.decks.first);
      final next = DeckRepository(dir: folder());
      await next.load();
      expectCorrected(next);
    });

    test('is corrected in decks that load after the cards', () async {
      await decks.save(decks.decks.first);
      released = true;
      final nextCards = cardRepository();
      await nextCards.download();
      final next = DeckRepository(dir: folder())..follow(nextCards);
      await next.load();
      expectCorrected(next);
      await next.save(next.decks.first);
    });

    test('is found in deck files with the old number', () async {
      released = true;
      await repo.checkForUpdate();
      final deck = parseYdk('#main\n$temporary\n!side\n$temporary', repo.byId);
      expect(deck.main, [printed]);
      expect(deck.side, [printed]);
      expect(deck.unknown, isEmpty);
      await decks.save(decks.decks.first);
    });
  });

  group('codes of a card the app does not list', () {
    CodeRepository codeRepository(CardRepository cards) => CodeRepository(
      cards: cards,
      rulings: RulingRepository(
        dir: Directory('${dir.path}/rulings'),
        client: client,
      ),
      dir: dir,
      assets: CodeAssets(),
    );

    test('are fetched after the update, and kept', () async {
      final repo = cardRepository();
      await repo.download();
      final codes = codeRepository(repo);
      await until(() => codes.ready);
      await codes.fetchNew();
      expect(asked, isEmpty); // Not out yet, and the others are listed.

      released = true;
      await repo.checkForUpdate();
      await until(() => codes.search('ST17-JP999').isNotEmpty);
      expect(codes.search('ST17-999').keys, [printed]);
      final card = repo.byId(printed)!;
      final print = codes.prints(card).single;
      expect(print.codes, ['ST17-JP999', 'ST17-KR999']);
      expect(print.format, GameFormat.ocg);
      // Known from the other cards of that product.
      expect(print.set, 'Starter Deck 2017');
      expect(codes.saved(card).map((c) => c.date), contains('2027-01-23'));
      expect(asked, ['/data/card/23999']);
      // Rulings are only stored for cards that were opened.
      expect(Directory('${dir.path}/rulings').existsSync(), isFalse);
      await codes.fetchNew();
      await until(() => File('${dir.path}/codes.json').existsSync());

      online = false;
      final nextCards = cardRepository();
      await nextCards.load();
      final next = codeRepository(nextCards);
      await until(() => next.ready);
      expect(next.search('st17 jp999').keys, [printed]);
      await next.fetchNew();
      expect(asked, hasLength(1));
    });

    test('are asked for again after a lost connection', () async {
      released = true;
      final repo = cardRepository();
      await repo.download();
      online = false;
      final codes = codeRepository(repo);
      await until(() => codes.ready);
      await codes.fetchNew();
      expect(codes.search('ST17-JP999'), isEmpty);
      online = true;
      await codes.fetchNew();
      expect(codes.search('ST17-JP999').keys, [printed]);
    });

    test('found on a card page can be searched for', () async {
      final repo = cardRepository();
      await repo.download();
      final codes = codeRepository(repo);
      await until(() => codes.ready);
      final card = repo.byId(decodeTalker)!;
      final rulings = File('${dir.path}/rulings/card_${card.konamiId}.json');
      await writeAtomically(
        rulings,
        utf8.encode(
          '{"cardData":{"ja":{"prints":[{"code":"NEW9-JP001","date":null}]}}}',
        ),
      );
      final before = codes.revision;
      await codes.refresh(card);
      expect(codes.search('NEW9').keys, [decodeTalker]);
      expect(codes.search('YS17-EN041').keys, [decodeTalker]);
      expect(codes.revision, isNot(before));
    });
  });
}
