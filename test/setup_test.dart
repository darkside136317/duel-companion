import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/l10n/app_localizations.dart';
import 'package:duel_companion/widgets/card_data_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'support.dart';

/// The first download of the cards, as the user sees it.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('duel_companion_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a download tells what it is busy with', () async {
    final all = utf8.encode(fixture('api_cards.json'));
    final client = MockClient.streaming((r, _) async {
      if (r.url.path.endsWith('checkDBVer.php')) {
        final body = utf8.encode('[{"database_version":"1.0"}]');
        return http.StreamedResponse(Stream.value(body), 200);
      }
      if (r.url.path.endsWith('cardinfo.php')) {
        // Longer than expected: spaces after the JSON change nothing.
        final padding = List.filled(9000000, 32);
        return http.StreamedResponse(
          Stream.fromIterable([all, padding, padding, padding]),
          200,
        );
      }
      return http.StreamedResponse(const Stream.empty(), 404);
    });
    final repo = CardRepository(dir: dir, client: client, dataUrl: '');
    await repo.load();
    final seen = <(DownloadStep, int)>[];
    repo.addListener(() {
      if (repo.status != CardDataStatus.downloading) return;
      seen.add((repo.step, (repo.received * 100).round()));
    });
    expect(await repo.download(), isTrue);
    expect(seen.first, (DownloadStep.connecting, 0));
    expect(seen.map((s) => s.$1).toSet().toList(), DownloadStep.values);
    final shares = [
      for (final (step, share) in seen)
        if (step == DownloadStep.receiving) share,
    ];
    expect(shares, [0, 36, 71, 99]);
  });

  Future<void> show(
    WidgetTester tester,
    CardRepository repo, {
    String locale = 'vi',
    Size size = const Size(320, 568),
    double textScale = 1.5,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        key: UniqueKey(),
        value: repo,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const CardDataGate(child: Text('cards')),
        ),
      ),
    );
    await tester.pump();
  }

  double? bar(WidgetTester tester) => tester
      .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
      .value;

  testWidgets('each step has its own words', (tester) async {
    final repo = CardRepository(
      dir: dir,
      client: MockClient((_) async => http.Response('', 404)),
      dataUrl: '',
    );
    repo.status = CardDataStatus.missing;
    await show(tester, repo);
    expect(find.text('Tải dữ liệu bài'), findsOneWidget);
    expect(find.textContaining('khoảng 4 MB'), findsOneWidget);

    repo.status = CardDataStatus.downloading;
    await show(tester, repo);
    expect(find.text('Đang chuẩn bị dữ liệu bài'), findsOneWidget);
    expect(find.text('Đang kết nối tới máy chủ…'), findsOneWidget);
    expect(bar(tester), isNull);

    repo
      ..step = DownloadStep.receiving
      ..received = 0.42;
    await show(tester, repo);
    expect(find.text('Đang tải danh sách bài: 42%'), findsOneWidget);
    expect(bar(tester), 0.42);
    expect(find.textContaining('MB'), findsNothing);
    await show(tester, repo, locale: 'en');
    expect(find.text('Downloading the cards: 42%'), findsOneWidget);

    repo.step = DownloadStep.preparing;
    await show(tester, repo);
    expect(find.text('Đã tải xong, đang sắp xếp bài…'), findsOneWidget);
    expect(bar(tester), isNull);
  });

  testWidgets('it stays narrow on a computer', (tester) async {
    final repo = CardRepository(
      dir: dir,
      client: MockClient((_) async => http.Response('', 404)),
      dataUrl: '',
    )..status = CardDataStatus.downloading;
    await show(tester, repo, size: const Size(1920, 1080), textScale: 1);
    final width = tester.getSize(find.byType(LinearProgressIndicator)).width;
    expect(width, 480);
    expect(tester.getCenter(find.byType(LinearProgressIndicator)).dx, 960);
  });
}
