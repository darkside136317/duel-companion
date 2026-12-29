import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/card_repository.dart';
import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/ruling_repository.dart';
import 'package:duel_companion/logic/card_codes.dart';
import 'package:duel_companion/logic/code_table.dart';
import 'package:duel_companion/logic/card_search.dart';
import 'package:duel_companion/models/card.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late CodeRepository codes;

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('duel_companion_codes');
    final repo = CardRepository(
      dir: dir,
      dataUrl: '',
      client: MockClient(
        (r) async => http.Response.bytes(
          utf8.encode(
            r.url.path.endsWith('checkDBVer.php')
                ? '[{"database_version":"1.0"}]'
                : fixture('api_cards.json'),
          ),
          200,
        ),
      ),
      assets: CodeAssets(),
    );
    await repo.download();
    codes = CodeRepository(
      cards: repo,
      rulings: RulingRepository(
        dir: Directory('${dir.path}/rulings'),
        client: MockClient((r) async {
          fail('No card here is new, yet ${r.url} was asked for');
        }),
      ),
      dir: dir,
      assets: CodeAssets(),
    );
    while (!codes.ready) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  });
  tearDownAll(() => dir.deleteSync(recursive: true));

  List<String> all(String name, GameFormat format) => [
    for (final print in codes.prints(named(name)))
      if (print.format == format) ...print.codes,
  ];

  List<(String, String)> find(String query) {
    final found = searchCards(cards, query, codes: codes.search(query));
    return [
      for (final c in found.cards)
        (c.name, codes.printed(c, found.codes![c.id]!)),
    ];
  }

  test('a card has its TCG and OCG codes', () {
    final tcg = all('Decode Talker', GameFormat.tcg);
    expect(tcg, containsAll(['YS17-EN041', 'YS17-DE041', 'DUDE-EN023']));
    final ocg = all('Decode Talker', GameFormat.ocg);
    expect(ocg, containsAll(['ST17-JP041', 'ST17-KR041', 'MGP1-SC161']));
    expect(tcg.toSet().intersection(ocg.toSet()), isEmpty);
    final starter = codes.prints(named('Decode Talker')).first;
    expect(starter.set, 'Starter Deck: Link Strike');
  });

  test('codes that only the card data has are added', () {
    // The list in the app has no entry for this Speed Duel card.
    final print = codes.prints(named('Ancient Fusion')).single;
    expect(print.codes, ['SGX1-ENS04']);
    expect(print.set, isNotEmpty);
    // Nothing is listed twice.
    for (final card in cards) {
      // JMP-001 was used by an American and by a Japanese magazine.
      final list = [
        for (final p in codes.prints(card))
          for (final code in p.codes) (code, p.format),
      ];
      expect(list.toSet().length, list.length, reason: card.name);
    }
  });

  test('finds cards by code, in any spelling', () {
    for (final query in ['YS17-EN041', 'ys17en041', 'ys17 en 041']) {
      expect(find(query), [('Decode Talker', 'YS17-EN041')], reason: query);
    }
    expect(find('ST17-JP041'), [('Decode Talker', 'ST17-JP041')]);
    // Without the language letters.
    expect(find('ST17-041'), [('Decode Talker', 'ST17-JP041')]);
    expect(find('YS17-DE041'), [('Decode Talker', 'YS17-DE041')]);
    expect(find('ZZZZ'), isEmpty);
  });

  test('the start of a code lists the product in number order', () {
    final numbers = [for (final (_, code) in find('LOB')) code.split('-').last];
    expect(numbers.length, greaterThan(2));
    final order = [for (final n in numbers) n.replaceAll(RegExp('[^0-9]'), '')];
    expect(order, [...order]..sort());
  });

  test('finds cards by passcode, also of another artwork', () {
    expect(find('01861629').single.$1, 'Decode Talker');
    expect(find('1861629').single.$1, 'Decode Talker');
    expect(find('46986414').single.$1, 'Dark Magician');
  });

  test('names are not searched in code mode, nor codes in name mode', () {
    expect(find('decode'), isEmpty);
    expect(searchCards(cards, 'YS17-EN041').cards, isEmpty);
  });

  test('a code can bring the name of its product', () {
    final table = CodeTable(sets: ['Pack Vol.1', 'Pack Vol.2'])
      ..addCard(1, stored: ['', '26TP-;JP;101;0'])
      ..addCard(2, stored: ['', '26TP-;JP;201;1'])
      ..addCard(3)
      ..addCard(4)
      ..addOnline(3, const [
        DatedCode(GameFormat.ocg, '26TP-JP401', null, 'Pack Vol.4'),
      ])
      ..addOnline(4, const [DatedCode(GameFormat.ocg, '26TP-JP402', null)]);
    expect(table.prints(3).single.set, 'Pack Vol.4');
    // The letters alone do not tell which volume it is.
    expect(table.prints(4).single.set, isNull);
  });

  test('online codes fill the gaps', () {
    const stored = CardPrint(GameFormat.tcg, 'YS17-', ['EN'], '041', 'Set');
    final online = DatedCode.listFromJson({
      'cardData': {
        'de': {
          'prints': [
            {'code': 'YS17-DE041', 'date': '2017-07-20'},
          ],
        },
        'ko': {
          'prints': [
            {'code': 'NEW1-KR001', 'date': '2027-02-01'},
          ],
        },
        'ja': {
          'prints': [
            {'code': 'NEW1-JP001', 'date': '2027-01-01'},
          ],
        },
        'en': {
          'prints': [
            {'code': 'YS17-EN041', 'date': '2017-07-21'},
          ],
        },
      },
    });
    final merged = mergePrints([stored], online);
    expect(merged.map((p) => p.codes), [
      ['YS17-EN041', 'YS17-DE041'],
      ['NEW1-JP001', 'NEW1-KR001'],
    ]);
    expect(merged.last.format, GameFormat.ocg);
  });

  test('tools/build_codes.py writes what the app reads', () {
    final out = File('${dir.path}/codes.gz');
    final extras = File('${dir.path}/extras.gz');
    final run = Process.runSync('python', [
      'tools/build_codes.py',
      for (final (option, name) in const [
        ('source', 'yaml_cards'),
        ('facts', 'set_facts'),
        ('tcg-sets', 'tcg_sets'),
        ('ae-list', 'ae_list'),
      ]) ...['--$option', 'test/fixtures/$name.json'],
      ...['--min-cards', '1', '--made', '2026-12-25'],
      ...['--out', out.path, '--extras', extras.path],
    ]);
    expect(run.exitCode, 0, reason: '${run.stderr}');
    for (final (file, name) in [
      (out, 'card_codes.json'),
      (extras, 'card_extras.json'),
    ]) {
      final built = jsonDecode(
        utf8.decode(gzip.decode(file.readAsBytesSync())),
      );
      expect(built, jsonDecode(fixture(name)), reason: name);
    }
  });

  test('the full list ships with the app', () {
    final bytes = File(codesAsset).readAsBytesSync();
    final data = jsonDecode(utf8.decode(gzip.decode(bytes)));
    expect((data['konami'] as Map).length, greaterThan(13000));
    expect(slimSchema, greaterThan(2));
  });
}
