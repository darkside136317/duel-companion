import 'dart:async';
import 'dart:io';

import 'package:duel_companion/data/image_downloader.dart';
import 'package:duel_companion/data/image_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late List<String> requests;
  late Future<http.Response> Function(http.Request) answer;
  late ImageStore store;
  late ImageDownloader downloader;
  final ids = [for (var i = 1; i <= 60; i++) i];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('duel_companion_images');
    requests = [];
    answer = (_) async => http.Response.bytes([1, 2, 3], 200);
    store = ImageStore(
      dir: dir,
      client: MockClient((r) {
        requests.add(r.url.path);
        return answer(r);
      }),
    );
    downloader = ImageDownloader(store, pace: Duration.zero);
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('fetches every small image once and skips what is there', () async {
    await store.fetch(7, CardImageSize.small);
    await downloader.measure(ids);
    expect((downloader.done, downloader.total), (1, 60));
    await downloader.start(ids);
    expect((downloader.done, downloader.failed), (60, 0));
    expect(downloader.running, isFalse);
    expect(requests.toSet().length, 60);
    expect(requests, hasLength(60));
    expect(requests, everyElement(startsWith('/images/cards_small/')));

    await downloader.start(ids);
    expect(requests, hasLength(60));
  });

  test('can be stopped and carries on where it was', () async {
    var stopped = false;
    downloader.addListener(() {
      if (stopped || downloader.done < 20) return;
      stopped = true;
      downloader.stop();
    });
    await downloader.start(ids);
    expect(downloader.running, isFalse);
    expect(requests.length, lessThan(40));
    await downloader.start(ids);
    expect(downloader.done, 60);
    expect(requests, hasLength(60));
  });

  test('starting again at once does not run two at a time', () async {
    var active = 0, most = 0;
    answer = (_) async {
      active++;
      if (active > most) most = active;
      await Future<void>.delayed(const Duration(milliseconds: 2));
      active--;
      return http.Response.bytes([1], 200);
    };
    final first = downloader.start(ids);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    downloader.stop();
    await downloader.start(ids);
    await first;
    expect((downloader.done, downloader.running), (60, false));
    expect(most, lessThanOrEqualTo(6));
  });

  test('stops when the connection is lost, and resumes', () async {
    answer = (_) async => throw const SocketException('offline');
    await downloader.start(ids);
    expect(downloader.problem, DownloadProblem.offline);
    expect(requests.length, lessThan(20));

    answer = (_) async => http.Response.bytes([1], 200);
    final finished = Completer<void>();
    downloader.addListener(() {
      if (!downloader.running && !finished.isCompleted) finished.complete();
    });
    downloader.resume();
    await finished.future;
    expect((downloader.done, downloader.problem), (60, null));
  });

  test('stops at once when the server refuses', () async {
    answer = (_) async => http.Response('', 429);
    await downloader.start(ids);
    expect(downloader.problem, DownloadProblem.blocked);
    expect(requests.length, lessThanOrEqualTo(6));
    downloader.resume(); // Only a lost connection is retried by itself.
    expect(downloader.running, isFalse);
  });

  test('clearing during a download leaves nothing behind', () async {
    final running = downloader.start(ids);
    while (downloader.done < 10) {
      await store.size(); // Must cope with files that come and go.
    }
    downloader.stop();
    await store.clear();
    await running;
    expect(await store.size(), 0);
    expect(await store.storedIds(CardImageSize.small), isEmpty);
  });

  test('a missing image does not stop the rest', () async {
    answer = (r) async => r.url.path.endsWith('/9.jpg')
        ? http.Response('', 404)
        : http.Response.bytes([1], 200);
    await downloader.start(ids);
    expect((downloader.done, downloader.failed), (59, 1));
    expect(downloader.problem, isNull);
  });
}
