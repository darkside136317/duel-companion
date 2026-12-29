import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/app.dart';
import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/deck_repository.dart';
import 'package:duel_companion/data/duel_controller.dart';
import 'package:duel_companion/data/image_downloader.dart';
import 'package:duel_companion/data/image_store.dart';
import 'package:duel_companion/data/ruling_repository.dart';
import 'package:duel_companion/data/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// The smallest valid GIF.
final _pixel = base64Decode(
  'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
);

/// Decode Talker's page: one note and one Q&A, taken from real data.
final _rulingClient = MockClient((r) async {
  http.Response ok(String body) => http.Response.bytes(utf8.encode(body), 200);
  return switch (r.url.path) {
    '/data/card/13036' => ok(
      '{"faqData":{"entries":{"1":[{"en":"This is a Continuous Effect."}]}},'
      '"qaIndex":[56]}',
    ),
    '/data/qa/56' => ok(fixture('qa_56.json')),
    '/images/cards_small/1861629.jpg' ||
    '/images/cards_small/46986420.jpg' => http.Response.bytes(_pixel, 200),
    '/api/v7/checkDBVer.php' => ok('[{"database_version":"1.0"}]'),
    '/api/v7/cardinfo.php' => ok(fixture('api_cards.json')),
    _ => http.Response('', 404),
  };
});

late Directory dir;
late CardRepository cardRepo;
late DeckRepository deckRepo;
late SharedPreferences prefs;

/// Answers for pictures, when a test needs its own.
http.Client? imageClient;

/// Call at the top of `main`.
void useApp() {
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('duel_companion_app');
    cardRepo = CardRepository(
      dir: Directory('${dir.path}/data'),
      client: _rulingClient,
      dataUrl: '',
      assets: CodeAssets(),
    );
    deckRepo = DeckRepository(dir: Directory('${dir.path}/decks'))
      ..follow(cardRepo);
  });
  tearDown(() {
    imageClient = null;
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows keeps files busy for a moment after the last write.
    }
  });
}

/// Lets real file and isolate work move on, then draws.
Future<void> step(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 5)),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

/// Finishes route and sheet animations.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await step(tester);
  }
}

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 400 && finder.evaluate().isEmpty; i++) {
    await step(tester);
  }
  expect(finder, findsWidgets);
  await settle(tester);
}

Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await settle(tester);
}

Future<void> open(
  WidgetTester tester, {
  String locale = 'vi',
  double textScale = 1,
  // A small Android phone.
  Size size = const Size(720, 1280),
  bool download = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({'locale': locale});
  await tester.runAsync(() async {
    prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    await cardRepo.load();
    if (download) await cardRepo.download();
  });
  final rulings = RulingRepository(
    dir: Directory('${dir.path}/rulings'),
    client: _rulingClient,
  );
  final images = ImageStore(
    dir: Directory('${dir.path}/images'),
    client: imageClient ?? _rulingClient,
    wikiPace: Duration.zero,
  )..follow(cardRepo);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Settings(prefs)),
        ChangeNotifierProvider(create: (_) => DuelController(prefs)),
        ChangeNotifierProvider.value(value: cardRepo),
        ChangeNotifierProvider.value(value: deckRepo),
        Provider.value(value: rulings),
        ChangeNotifierProvider(
          create: (_) => CodeRepository(
            cards: cardRepo,
            rulings: rulings,
            dir: Directory('${dir.path}/data'),
            assets: CodeAssets(),
          ),
        ),
        Provider.value(value: images),
        ChangeNotifierProvider(
          create: (_) => ImageDownloader(images, pace: Duration.zero),
        ),
      ],
      child: const DuelCompanionApp(),
    ),
  );
  await settle(tester);
}
