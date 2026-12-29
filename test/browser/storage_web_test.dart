@TestOn('browser')
library;

import 'dart:convert';

import 'package:duel_companion/data/files.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs in a browser, where the results are in the console:
/// `flutter run -d chrome -t test/browser/storage_web_test.dart`
void main() {
  late Directory root;
  late Directory folder;
  setUp(() async {
    root = await appFolder();
    folder = Directory(childPath(root, 'test'));
    await clearDirectory(folder);
  });

  File file(String name) => File(childPath(folder, name));

  test('files are there after the page was opened again', () async {
    final deck = file('decks/1.json');
    expect(await deck.exists(), isFalse);
    await writeAtomically(deck, utf8.encode('{"name":"Bài Thử"}'));
    final written = await deck.lastModified();
    await appFolder(); // Reads the list anew.
    expect(await file('decks/1.json').readAsString(), '{"name":"Bài Thử"}');
    expect(await deck.length(), utf8.encode('{"name":"Bài Thử"}').length);
    expect(
      (await deck.lastModified()).difference(written).inMilliseconds,
      lessThan(2),
    );
    expect(DateTime.now().difference(written).inMinutes, 0);
  });

  test('a view of a larger buffer is stored alone', () async {
    final all = utf8.encode('0123456789');
    await writeAtomically(file('part'), all.sublist(2, 5));
    await appFolder();
    expect(await file('part').readAsString(), '234');
  });

  test('folders list, measure and clear what is in them', () async {
    for (final name in ['a/1', 'a/2', 'a/deep/3', 'ab/4']) {
      await writeAtomically(file(name), utf8.encode(name));
    }
    final a = Directory(childPath(folder, 'a'));
    expect(await a.list().map((f) => f.path).toList(), [
      '/test/a/1',
      '/test/a/2',
    ]);
    expect(await a.list(recursive: true).length, 3);
    expect(await directorySize(a), 'a/1a/2a/deep/3'.length);
    await clearDirectory(a);
    expect(await a.exists(), isFalse);
    await appFolder();
    expect(await a.exists(), isFalse);
    expect(await file('ab/4').exists(), isTrue);
  });

  test('files can be renamed, deleted and dated', () async {
    final old = file('qa_1.json');
    await writeAtomically(old, utf8.encode('{}'));
    await old.setLastModified(DateTime(2026, 1, 2));
    await old.rename('${old.path}.stale');
    await appFolder();
    final stale = file('qa_1.json.stale');
    expect(await old.exists(), isFalse);
    expect(await stale.readAsString(), '{}');
    expect(await stale.lastModified(), DateTime(2026, 1, 2));
    await stale.delete();
    expect(stale.existsSync(), isFalse);
    expect(stale.delete(), throwsA(isA<PathNotFoundException>()));
    expect(stale.readAsBytes(), throwsA(isA<PathNotFoundException>()));
  });

  test('the list of found pictures can be read at once', () async {
    final found = File('/images/found.json');
    await writeAtomically(found, utf8.encode('{"1":"A.png"}'));
    expect(found.readAsStringSync(), '{"1":"A.png"}');
    await appFolder();
    expect(found.readAsStringSync(), '{"1":"A.png"}');
    await found.delete();
  });

  test('packed files are unpacked, and others left alone', () async {
    final packed = base64Decode('H4sIAAAAAAACA8tIzcnJBwCGphA2BQAAAA==');
    final plain = utf8.encode('hello');
    expect(await gunzip(plain), plain);
    expect(await gunzip(packed), plain);
  });

  test('long tasks give way to the screen', () async {
    var turns = 0;
    await inBackground(() async {
      final time = Stopwatch()..start();
      while (time.elapsedMilliseconds < 100) {
        if (pause() case final turn?) {
          await turn;
          turns++;
        }
      }
    });
    expect(turns, greaterThan(2));
  });
}
