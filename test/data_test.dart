import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/data/deck_repository.dart';
import 'package:duel_companion/data/image_store.dart';
import 'package:duel_companion/data/ruling_repository.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:duel_companion/models/ruling.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('duel_companion_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  http.Response ok(String body, [Map<String, String> headers = const {}]) =>
      http.Response.bytes(utf8.encode(body), 200, headers: headers);

  group('CardRepository', () {
    var version = '1.0';
    var online = true;
    final requests = <String>[];
    final client = MockClient((r) async {
      requests.add(r.url.path);
      if (!online) throw const SocketException('offline');
      if (r.url.path.endsWith('checkDBVer.php')) {
        return ok('[{"database_version":"$version"}]');
      }
      if (r.url.path.endsWith('cardinfo.php')) {
        return ok(fixture('api_cards.json'));
      }
      return http.Response('', 404);
    });
    setUp(() {
      version = '1.0';
      online = true;
      requests.clear();
    });

    test('downloads once, then loads offline', () async {
      final repo = CardRepository(dir: dir, client: client, dataUrl: '');
      await repo.load();
      expect(repo.status, CardDataStatus.missing);
      expect(await repo.download(), isTrue);
      expect(repo.status, CardDataStatus.ready);

      online = false;
      final next = CardRepository(dir: dir, client: client, dataUrl: '');
      await next.load();
      expect(next.status, CardDataStatus.ready);
      expect(next.version, '1.0');
      expect(next.cards, hasLength(cards.length));
      expect(next.byId(1861630)?.name, 'Decode Talker');
      expect(next.byKonamiId(4007)?.name, 'Blue-Eyes White Dragon');
      expect(await next.checkForUpdate(), UpdateResult.failed);
      expect(next.cards, isNotEmpty);
    });

    test('only downloads again when the version changes', () async {
      final repo = CardRepository(dir: dir, client: client, dataUrl: '');
      await repo.download();
      requests.clear();
      expect(await repo.checkForUpdate(), UpdateResult.upToDate);
      expect(requests, isNot(contains(endsWith('cardinfo.php'))));
      version = '1.1';
      expect(await repo.checkForUpdate(), UpdateResult.updated);
      expect(repo.version, '1.1');
    });

    test('data saved by an older app is fetched again', () async {
      final repo = CardRepository(dir: dir, client: client, dataUrl: '');
      await repo.download();
      // What the first app version stored: no schema, no dates, fewer cards.
      final file = File('${dir.path}/cards.json');
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
        ..remove('schema');
      (json['cards'] as List).removeRange(0, 3);
      file.writeAsStringSync(jsonEncode(json));

      final next = CardRepository(dir: dir, client: client, dataUrl: '');
      await next.load();
      expect(next.status, CardDataStatus.ready, reason: 'still usable offline');
      expect(await next.checkIfDue(), UpdateResult.updated);
      expect(next.addedCards, 3);
      expect(next.byId(1861630)?.tcgDate, '2017-07-20');
      requests.clear();
      expect(await next.checkIfDue(), UpdateResult.upToDate);
      expect(requests, isEmpty, reason: 'checked less than an hour ago');
    });

    test('a failed check is tried again at the next chance', () async {
      final repo = CardRepository(dir: dir, client: client, dataUrl: '');
      await repo.download();
      final next = CardRepository(dir: dir, client: client, dataUrl: '');
      await next.load();
      online = false;
      expect(await next.checkIfDue(), UpdateResult.failed);
      online = true;
      version = '1.1';
      final both = await Future.wait([next.checkIfDue(), next.checkIfDue()]);
      expect(both, [UpdateResult.updated, UpdateResult.updated]);
      expect(next.version, '1.1');
    });

    test('a failed first download can be retried', () async {
      online = false;
      final repo = CardRepository(dir: dir, client: client, dataUrl: '');
      await repo.load();
      expect(await repo.download(), isFalse);
      expect(repo.status, CardDataStatus.missing);
      expect(repo.lastDownloadFailed, isTrue);
      online = true;
      expect(await repo.download(), isTrue);
    });

    test('a damaged file asks for a new download', () async {
      File('${dir.path}/cards.json').writeAsStringSync('{"version":');
      final repo = CardRepository(dir: dir, client: client, dataUrl: '');
      await repo.load();
      expect(repo.status, CardDataStatus.missing);
    });

    test('falls back to YGOPRODeck when GitHub fails', () async {
      final repo = CardRepository(
        dir: dir,
        client: client,
        dataUrl: 'https://example.test/data',
      );
      expect(await repo.download(), isTrue);
      expect(requests.first, '/data/cards.json.gz');
      expect(requests, contains('/api/v7/cardinfo.php'));
    });
  });

  group('rulings', () {
    test('reads a real Q&A entry and its card links', () {
      final qa = QaEntry.fromJson(
        56,
        jsonDecode(fixture('qa_56.json')) as Map<String, dynamic>,
      );
      expect(qa.isJapanese, isFalse);
      expect(qa.date, '2025-04-22');
      final parts = splitCardReferences(qa.title);
      expect(parts.whereType<int>(), [13845, 12253]);
      expect(parts.first, 'Can I activate ');
      expect(parts.last, '?');
    });

    test('falls back to Japanese and keeps effect order', () {
      final r = CardRulings.fromJson({
        'faqData': {
          'entries': {
            '10': [
              {'en': 'ten'},
            ],
            '2': [
              {'ja': '二'},
              {'en': 'two', 'ja': '二'},
            ],
          },
        },
        'qaIndex': [5, 9, 7],
      });
      expect(r.faq.map((g) => g.last.text), ['two', 'ten']);
      expect(r.faq.first.first.isJapanese, isTrue);
      expect(r.qaIds, [9, 7, 5]);
      expect(CardRulings.fromJson({'cardData': {}}).isEmpty, isTrue);

      final qa = QaEntry.fromJson(1, {
        'qaData': {
          'ja': {'title': 't', 'question': 'q', 'answer': 'a'},
        },
      });
      expect(qa.isJapanese, isTrue);
    });

    test(
      'caches, refreshes only changed entries, and survives offline',
      () async {
        var online = true;
        var answer = 'old';
        var revision = 100;
        final requests = <String>[];
        final client = MockClient((r) async {
          if (!online) throw const SocketException('offline');
          requests.add(r.url.path);
          final headers = {'x-cache-revision': '$revision'};
          if (r.url.path == '/manifest/100') {
            return ok('{"data":{"qa":{"1":1},"card":{"999":1}}}', headers);
          }
          if (r.url.path == '/manifest/101') return ok('null', headers);
          return ok(
            '{"qaData":{"en":{"title":"","question":"","answer":"$answer"}}}',
            headers,
          );
        });
        RulingRepository open() => RulingRepository(dir: dir, client: client);

        expect((await open().qa(1)).answer, 'old');
        await open().qa(2);
        requests.clear();
        expect((await open().qa(1)).answer, 'old');
        expect(requests, isEmpty);

        answer = 'new';
        revision = 101;
        final repo = open();
        await repo.syncChanges();
        await repo.syncChanges(); // Second call within the hour does nothing.
        expect(requests, ['/manifest/100']);
        expect(File('${dir.path}/revision').readAsStringSync(), '101');

        online = false;
        expect((await repo.qa(1)).answer, 'old', reason: 'stale copy offline');
        online = true;
        expect((await repo.qa(1)).answer, 'new');
        expect((await repo.qa(2)).answer, 'old', reason: 'not in the manifest');
        expect(requests, ['/manifest/100', '/data/qa/1']);

        // Nothing changed since: that counts as a check too.
        requests.clear();
        final later = open();
        await later.syncChanges();
        await later.syncChanges();
        expect(requests, ['/manifest/101']);
      },
    );
  });

  test('decks are saved, reloaded and deleted', () async {
    final repo = DeckRepository(dir: dir);
    final deck = await repo.create('Thử nghiệm', GameFormat.ocg);
    deck.main.addAll([1, 1, 2]);
    await repo.save(deck);
    final copy = await repo.duplicate(deck, 'Copy');
    copy.main.clear();
    await repo.save(copy);

    final next = DeckRepository(dir: dir);
    await next.load();
    expect(next.decks, hasLength(2));
    final same = next.byId(deck.id)!;
    expect(same.name, 'Thử nghiệm');
    expect(same.format, GameFormat.ocg);
    expect(same.main, [1, 1, 2]);
    await next.delete(same);
    await repo.load();
    expect(repo.decks.single.name, 'Copy');
  });

  test('each image is requested once', () async {
    var requests = 0;
    final client = MockClient((r) async {
      requests++;
      expect(r.url.path, '/images/cards_small/7.jpg');
      return http.Response.bytes([1, 2, 3], 200);
    });
    final store = ImageStore(dir: dir, client: client);
    expect(store.cached(7, CardImageSize.small), isNull);
    await Future.wait([
      store.fetch(7, CardImageSize.small),
      store.fetch(7, CardImageSize.small),
    ]);
    await ImageStore(dir: dir, client: client).fetch(7, CardImageSize.small);
    expect(requests, 1);
    expect(store.cached(7, CardImageSize.small), isNotNull);
    expect(await store.size(), 3);
  });

  test('an image still wanted by one caller is not skipped', () async {
    var requests = 0;
    final allBusy = Completer<void>();
    final answer = Completer<void>();
    final client = MockClient((r) async {
      if (++requests == 6) allBusy.complete();
      await answer.future;
      return http.Response.bytes([1, 2, 3], 200);
    });
    final store = ImageStore(dir: dir, client: client);
    // Six slow downloads fill every slot, so image 7 has to wait.
    final others = [
      for (var id = 100; id < 106; id++) store.fetch(id, CardImageSize.small),
    ];
    await allBusy.future;
    var oldRow = true;
    final gone = store.fetch(7, CardImageSize.small, stillNeeded: () => oldRow);
    final wanted = store.fetch(7, CardImageSize.small, stillNeeded: () => true);
    oldRow = false; // The list changed while typing.
    // Both look for a stored picture before they queue up.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    answer.complete();
    await Future.wait([...others, gone, wanted]);
    expect(store.cached(7, CardImageSize.small), isNotNull);
    expect(requests, 7);
  });

  test('a skipped image can be asked for again at once', () async {
    final client = MockClient((r) async => http.Response.bytes([1], 200));
    final store = ImageStore(dir: dir, client: client);
    await expectLater(
      store.fetch(7, CardImageSize.small, stillNeeded: () => false),
      throwsA(isA<ImageSkipped>()),
    );
    await store.fetch(7, CardImageSize.small, stillNeeded: () => true);
    expect(store.cached(7, CardImageSize.small), isNotNull);
  });

  test('failed images reach only the caller', () async {
    final client = MockClient((r) async => http.Response('', 404));
    final store = ImageStore(dir: dir, client: client);
    var failures = 0;
    for (var id = 0; id < 12; id++) {
      store
          .fetch(id, CardImageSize.small)
          .then(
            (_) {},
            onError: (_) {
              failures++;
            },
          );
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(failures, 12);
  });
}
