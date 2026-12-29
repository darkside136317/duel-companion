import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:duel_companion/data/files.dart';
import 'package:duel_companion/data/image_downloader.dart';
import 'package:duel_companion/data/image_store.dart';
import 'package:duel_companion/logic/wiki_picture.dart';
import 'package:duel_companion/models/card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

const _small = CardImageSize.small;
const _zenet = 'ZenetSwtSth-PASO-JP-OP.png';
const _zenetUrl = 'https://img.yugipedia.com/6/6b/$_zenet';

YgoCard _card(
  int id, {
  bool early = false,
  String? picture,
  String? released,
}) => YgoCard(
  id: id,
  name: 'Card $id',
  type: 'Normal Spell',
  frame: 'spell',
  desc: '',
  early: early,
  ocgDate: released,
)..wikiPicture = picture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late List<http.Request> requests;

  /// Bytes, or a status, by the end of the address. 404 for all others.
  late Map<String, Object> answers;
  late ImageStore store;

  ImageStore open({Duration pace = Duration.zero}) => ImageStore(
    dir: dir,
    wikiPace: pace,
    // Five bytes that pass for the back of a card.
    cardBacks: {
      5: '${md5.convert(const [9, 9, 9, 9, 9])}',
    },
    client: MockClient((r) async {
      requests.add(r);
      return switch (answers[r.url.toString()]) {
        final List<int> bytes => http.Response.bytes(bytes, 200),
        final int status => http.Response('', status),
        _ => http.Response('', 404),
      };
    }),
  );
  List<String> asked() => [for (final r in requests) r.url.toString()];
  String official(int id) =>
      'https://images.ygoprodeck.com/images/cards_small/$id.jpg';
  File stored(int id) => File('${dir.path}/cards_small/$id.jpg');
  int standIns() {
    final folder = Directory('${dir.path}/wiki');
    return folder.existsSync()
        ? folder.listSync().where((f) => !f.path.endsWith('.none')).length
        : 0;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('duel_companion_stand_ins');
    requests = [];
    answers = {_zenetUrl: png(69, 100)};
    store = open();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('the name of the picture is read from the card', () {
    Map<String, dynamic> raw(Object? images) => {'images': images};
    expect(
      wikiPicture(
        raw([
          {'index': 1, 'image': _zenet},
        ]),
      ),
      _zenet,
    );
    expect(
      wikiPicture(
        raw([
          {'image': 'slot Machine.png'},
        ]),
      ),
      'Slot_Machine.png',
    );
    expect(wikiPicture(raw(null)), isNull);
    expect(
      wikiPicture(
        raw([
          {'image': null},
        ]),
      ),
      isNull,
    );
    expect(
      wikiPicture(
        raw([
          {'image': '../x.png'},
        ]),
      ),
      isNull,
    );
    expect(
      wikiPicture(
        raw([
          {'image': 'x.html'},
        ]),
      ),
      isNull,
    );
  });

  test('a card YGOPRODeck lacks gets its picture from the wiki', () async {
    await store.learn([_card(1, early: true, picture: _zenet)]);
    expect(store.cached(1, _small), isNull);
    final file = await store.fetch(1, _small);
    expect(asked(), [_zenetUrl]); // YGOPRODeck cannot have it.
    expect(requests.single.headers['User-Agent'], contains('DuelCompanion'));
    expect(ImageStore.isArtwork(file), isFalse);
    expect(store.cached(1, _small)!.path, file.path);
    expect(store.cached(1, CardImageSize.full)!.path, file.path);

    // It is there offline, also after a restart.
    final next = open();
    await next.learn([_card(1, early: true, picture: _zenet)]);
    expect(next.cached(1, _small)!.path, file.path);
    await next.fetch(1, _small);
    expect(requests, hasLength(1));
  });

  test('without any picture nobody is asked', () async {
    await store.learn([_card(1, early: true)]);
    await expectLater(store.fetch(1, _small), throwsA(isA<ImageMissing>()));
    expect(requests, isEmpty);
    // A later check finds one.
    await store.learn([_card(1, early: true, picture: _zenet)]);
    await store.fetch(1, _small);
    expect(asked(), [_zenetUrl]);
  });

  test('it gives way to the picture of YGOPRODeck', () async {
    await store.learn([_card(1, early: true, picture: _zenet)]);
    await store.fetch(1, _small);
    requests.clear();

    // YGOPRODeck lists the card, but has no picture so far.
    await store.learn([_card(55, picture: _zenet)]);
    expect(store.cached(55, _small), isNull);
    expect(store.standIn(55), isNotNull);
    final before = await store.fetch(55, _small);
    expect(before.path, store.standIn(55)!.path);
    await store.fetch(55, _small);
    expect(asked(), [official(55)]); // Not asked again the same day.

    answers[official(55)] = [1, 2, 3];
    File(
      '${stored(55).path}.none',
    ).setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    final after = await store.fetch(55, _small);
    expect(after.readAsBytesSync(), [1, 2, 3]);
    expect(store.cached(55, _small)!.path, after.path);
    expect(store.standIn(55), isNull);
    expect(standIns(), 0);
  });

  group('the back of a card', () {
    const back = [9, 9, 9, 9, 9];
    const yaml =
        'https://raw.githubusercontent.com/DawnbrandBots/yaml-yugi/master/'
        'data/cards/00000055.json';

    test('is no picture: the wiki has a real one', () async {
      answers[official(55)] = back;
      answers[yaml] = utf8.encode(
        jsonEncode({
          'images': [
            {'index': 1, 'image': _zenet},
          ],
        }),
      );
      await store.learn([_card(55)]);
      final (file, again) = await (
        store.fetch(55, _small),
        store.fetch(55, _small),
      ).wait;
      expect(file.readAsBytesSync(), answers[_zenetUrl]);
      expect(again.path, file.path);
      expect(stored(55).existsSync(), isFalse);
      expect(asked().toSet(), {official(55), yaml, _zenetUrl});
      expect(asked().where((url) => url != official(55)), hasLength(2));

      // Known after a restart, without asking anybody.
      requests.clear();
      final next = open();
      await next.learn([_card(55)]);
      expect(next.standIn(55)!.path, file.path);
      expect(await next.storedIds(_small), {55});
      await next.fetch(55, _small);
      expect(requests, isEmpty);

      answers[official(55)] = [1, 2, 3];
      File(
        '${stored(55).path}.none',
      ).setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
      expect((await next.fetch(55, _small)).readAsBytesSync(), [1, 2, 3]);
      expect(next.standIn(55), isNull);
      expect(standIns(), 0);
    });

    test('that an older app kept is replaced', () async {
      await writeAtomically(stored(55), back);
      expect(store.cached(55, _small), isNull);
      answers[official(55)] = [1, 2, 3];
      expect((await store.fetch(55, _small)).readAsBytesSync(), [1, 2, 3]);
    });

    test('stays away when nobody has a picture', () async {
      answers[official(55)] = back;
      for (var i = 0; i < 3; i++) {
        await expectLater(
          store.fetch(55, _small),
          throwsA(isA<ImageMissing>()),
        );
      }
      expect(asked(), [official(55), yaml]);
    });
  });

  test('a better picture on the wiki replaces the former one', () async {
    await store.learn([_card(1, early: true, picture: _zenet)]);
    await store.fetch(1, _small);
    expect(standIns(), 1);
    await store.learn([_card(1, early: true, picture: 'Other.png')]);
    expect(standIns(), 0);
    expect(store.cached(1, _small), isNull);
  });

  test('artworks are told apart from whole cards', () async {
    answers[_zenetUrl] = png(225, 225);
    await store.learn([_card(1, early: true, picture: _zenet)]);
    final file = await store.fetch(1, _small);
    expect(ImageStore.isArtwork(file), isTrue);
    expect(store.cached(1, _small)!.path, file.path);
  });

  test('an error page is not kept as a picture', () async {
    answers[_zenetUrl] = '<!DOCTYPE html><html>Just a moment</html>'.codeUnits;
    await store.learn([_card(1, early: true, picture: _zenet)]);
    await expectLater(store.fetch(1, _small), throwsA(isA<ImageMissing>()));
    expect(standIns(), 0);
  });

  test('the wiki is left alone once it refuses', () async {
    answers[_zenetUrl] = 403;
    await store.learn([
      _card(1, early: true, picture: _zenet),
      _card(2, early: true, picture: 'Other.png'),
      _card(3),
    ]);
    answers[official(3)] = [1];
    await expectLater(store.fetch(1, _small), throwsA(isA<ImageMissing>()));
    await expectLater(store.fetch(2, _small), throwsA(isA<ImageMissing>()));
    expect(asked(), [_zenetUrl]);
    await store.fetch(3, _small); // YGOPRODeck still works.
  });

  test('the wiki gets one request at a time, with a pause', () async {
    final slow = open(pace: const Duration(milliseconds: 80));
    final names = [for (var i = 0; i < 3; i++) 'Card$i.png'];
    await slow.learn([
      for (final (i, name) in names.indexed)
        _card(i, early: true, picture: name),
    ]);
    final time = Stopwatch()..start();
    await Future.wait([
      for (var i = 0; i < 3; i++)
        slow.fetch(i, _small).then((_) {}, onError: (_) {}),
    ]);
    expect(requests, hasLength(3));
    expect(time.elapsedMilliseconds, greaterThanOrEqualTo(155));
  });

  group('a stored picture', () {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final lastWeek = DateTime.now().subtract(const Duration(days: 8));

    Future<void> have(YgoCard card, DateTime since) async {
      await writeAtomically(stored(card.id), [1]);
      stored(card.id).setLastModifiedSync(since);
      await store.learn([card]);
    }

    test('of a new card is replaced when it changed', () async {
      await have(_card(5, released: today), lastWeek);
      answers[official(5)] = [7, 7];
      await store.renew(5, _small);
      expect(stored(5).readAsBytesSync(), [7, 7]);
      expect(requests.single.headers, contains('If-Modified-Since'));
      await store.renew(5, _small);
      expect(requests, hasLength(1)); // Once a week is enough.
    });

    test('stays when it did not change', () async {
      await have(_card(5, released: today), lastWeek);
      answers[official(5)] = 304;
      await store.renew(5, _small);
      await store.renew(5, _small);
      expect(stored(5).readAsBytesSync(), [1]);
      expect(requests, hasLength(1));
    });

    test('is not asked for when the card is old or the picture new', () async {
      await have(_card(5, released: '2010-01-01'), lastWeek);
      await store.renew(5, _small);
      await have(_card(6, released: today), DateTime.now());
      await store.renew(6, _small);
      expect(requests, isEmpty);
    });
  });

  test('the offline download includes them', () async {
    await store.learn([_card(1, early: true, picture: _zenet), _card(2)]);
    answers[official(2)] = [1];
    final downloader = ImageDownloader(store, pace: Duration.zero);
    await downloader.start([1, 2]);
    expect((downloader.done, downloader.total, downloader.failed), (2, 2, 0));
    await downloader.measure([1, 2]);
    expect(downloader.done, 2);
  });
}
