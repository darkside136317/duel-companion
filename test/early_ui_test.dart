import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/image_store.dart';
import 'package:duel_companion/logic/early_cards.dart';
import 'package:duel_companion/widgets/card_image.dart';
import 'package:duel_companion/widgets/card_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'app_harness.dart';
import 'support.dart';

/// Leaves "Nun of Eternal Decay" on the device, as an earlier check would.
void _storeNun() {
  final raw = File('test/fixtures/early/1251502.json').readAsStringSync();
  final card = EarlyCard.fromYamlYugi(
    1251502,
    'sha',
    jsonDecode(raw) as Map<String, dynamic>,
  );
  File('${dir.path}/data/early.json')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        'at': '2026-12-25T12:00:00',
        'list': null,
        'cards': {'1251502': card.toJson()},
      }),
    );
}

void main() {
  useApp();

  testWidgets('a just revealed card says what is not certain', (tester) async {
    _storeNun();
    await open(tester);
    final tile = find.byType(CardTile).first;
    expect(tester.widget<CardTile>(tile).card.name, 'Nun of Eternal Decay');
    expect(find.text('OCG · Sắp ra, chưa rõ ngày'), findsOneWidget);

    await tester.tap(tile);
    await settle(tester);
    expect(find.textContaining('bản dịch chưa chính thức'), findsOneWidget);
    expect(find.text('Sắp ra, chưa rõ ngày'), findsOneWidget);
    // Its number is made up, so it is not shown as a passcode.
    expect(find.textContaining('Passcode', findRichText: true), findsNothing);
    await tester.tap(find.text('Mã bài').last);
    await waitFor(tester, find.text('26TP-JP401'));
    expect(find.text('Tournament Pack 2026 Vol.4'), findsOneWidget);
    await goBack(tester);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await settle(tester);
    expect(find.textContaining('Kèm 1 lá vừa lộ từ YAML Yugi'), findsOneWidget);
  });

  for (final (what, width, height) in [
    ('whole card', 69, 100),
    ('artwork', 60, 60),
  ]) {
    testWidgets('its $what comes from the wiki', (tester) async {
      final asked = <String>[];
      imageClient = MockClient((r) async {
        asked.add(r.url.toString());
        return r.url.host == 'img.yugipedia.com'
            ? http.Response.bytes(png(width, height), 200)
            : http.Response('', 404);
      });
      _storeNun();
      await open(tester);
      final picture = find.descendant(
        of: find.byType(CardImage).first,
        matching: find.byType(Image),
      );
      await waitFor(tester, picture);
      expect(asked.where((url) => url.contains('yugipedia')), [
        endsWith('/NunofEternalDecay-26TP-JP-OP.png'),
      ]);
      final file = (tester.widget<Image>(picture).image as FileImage).file;
      expect(ImageStore.isArtwork(file), width == height);

      // The artwork alone does not tell which card it is.
      await tester.tap(find.byType(CardTile).first);
      await settle(tester);
      expect(
        find.descendant(
          of: find.byType(CardImage),
          matching: find.text('Nun of Eternal Decay'),
        ),
        width == height ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('it fits with large text', (tester) async {
    _storeNun();
    await open(tester, locale: 'en', textScale: 1.5);
    expect(find.text('OCG · Coming, date not known yet'), findsOneWidget);
    await tester.tap(find.byType(CardTile).first);
    await settle(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await settle(tester);
    expect(find.textContaining('unofficial translations'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
