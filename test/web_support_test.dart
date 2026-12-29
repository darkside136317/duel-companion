import 'package:duel_companion/data/files.dart';
import 'package:duel_companion/data/image_store.dart';
import 'package:duel_companion/data/revisions.dart';
import 'package:duel_companion/data/settings.dart';
import 'package:duel_companion/l10n/app_localizations.dart';
import 'package:duel_companion/widgets/install_hint.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Parts the web version needs, as far as they run without a browser.
void main() {
  group('the newest revision', () {
    Future<(int, int)> search(int since, int latest) async {
      var requests = 0;
      Future<http.Response> manifest(int revision) async {
        requests++;
        return http.Response(revision < latest ? '{"data":{}}' : 'null', 200);
      }

      final answer = await manifest(since);
      requests = 0;
      return (await latestRevision(answer, since, manifest), requests);
    }

    test('is found without the header', () async {
      for (final ahead in [1, 2, 31, 32, 33, 34, 35, 49, 97, 98, 99, 1000]) {
        final (found, requests) = await search(500, 500 + ahead);
        expect(found, 500 + ahead);
        expect(requests, lessThan(20));
      }
    });

    test('is the known one when nothing came after it', () async {
      expect(await search(500, 500), (500, 0));
    });

    test('is taken from the header where there is one', () async {
      final answer = http.Response(
        '{}',
        200,
        headers: {'x-cache-revision': '777'},
      );
      final found = await latestRevision(answer, 500, (_) => fail('asked'));
      expect(found, 777);
    });

    test('is no guess when the server fails', () {
      expect(
        latestRevision(
          http.Response('{}', 200),
          500,
          (_) async => http.Response('', 503),
        ),
        throwsA(isA<HttpStatusError>()),
      );
    });
  });

  test('a picture tells where it came from', () {
    expect(
      ImageStore.source(File('/images/cards_small/123.jpg')),
      'https://images.ygoprodeck.com/images/cards_small/123.jpg',
    );
    expect(
      ImageStore.source(File('/images/sets/LOB.jpg')),
      'https://images.ygoprodeck.com/images/sets/LOB.jpg',
    );
    expect(ImageStore.isStandIn(File('/images/sets/LOB.jpg')), isFalse);
    expect(ImageStore.isStandIn(File('/images/wiki/ab.art')), isTrue);
    expect(ImageStore.isStandIn(File('/images/wiki/ab.card')), isTrue);
  });

  testWidgets('the hint for Safari goes away for good', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Widget app({bool? needed}) => ChangeNotifierProvider(
      key: UniqueKey(),
      create: (_) => Settings(prefs),
      child: MaterialApp(
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: InstallHint(needed: needed)),
      ),
    );
    final hint = find.textContaining('Thêm vào MH chính');
    await tester.pumpWidget(app());
    expect(hint, findsNothing);
    await tester.pumpWidget(app(needed: true));
    expect(hint, findsOneWidget);
    await tester.tap(find.text('Đã hiểu'));
    await tester.pump();
    expect(hint, findsNothing);
    await tester.pumpWidget(app(needed: true));
    expect(hint, findsNothing);
  });
}
