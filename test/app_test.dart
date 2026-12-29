import 'dart:io';

import 'package:duel_companion/l10n/app_localizations.dart';
import 'package:duel_companion/data/duel_controller.dart';
import 'package:duel_companion/widgets/card_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:duel_companion/screens/cards/codes_tab.dart';
import 'package:duel_companion/screens/settings/settings_screen.dart';
import 'app_harness.dart';
import 'support.dart';

void main() {
  useApp();

  testWidgets('first launch downloads the cards', (tester) async {
    await open(tester, download: false);
    expect(find.text('Tải dữ liệu bài'), findsOneWidget);
    await tester.tap(find.text('Tải xuống'));
    await waitFor(tester, find.byType(CardTile));
  });

  testWidgets('search, read a card, its ruling, and a linked card', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'decode');
    await settle(tester);
    expect(find.byType(CardTile), findsOneWidget);
    await tester.tap(find.byType(CardTile));
    await settle(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await settle(tester);
    expect(find.textContaining('Gains 500 ATK'), findsOneWidget);

    await tester.tap(find.text('Ruling'));
    await waitFor(tester, find.text('This is a Continuous Effect.'));
    // Cards missing from the small test data show their number.
    final title = find.textContaining('during the same turn that I Special');
    await waitFor(tester, title);
    await tester.tap(title);
    await settle(tester);
    expect(
      find.textContaining('Yes, you can.', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Blue-Eyes White Dragon', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets('opens with the latest reveals and can sort by ATK', (
    tester,
  ) async {
    await open(tester);
    String first() =>
        tester.widget<CardTile>(find.byType(CardTile).first).card.name;
    expect(first(), 'Albion the Branded Dragon');
    expect(find.text('TCG · 3 thg 6, 2021'), findsOneWidget);
    await tester.tap(find.text('Mới công bố'));
    await settle(tester);
    await tester.tap(find.text('ATK'));
    await settle(tester);
    expect(first(), 'Black Luster Soldier');
    expect(find.text('TCG · 3 thg 6, 2021'), findsNothing);
  });

  testWidgets('clearing the search keeps the keyboard ready', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'decode');
    await settle(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tester.tap(find.byTooltip('Xóa'));
    await settle(tester);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('a tap next to a number closes the keyboard', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Bộ lọc'));
    await settle(tester);
    final field = find.byType(TextField);
    await tester.scrollUntilVisible(
      find.text('ATK'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    await tester.tap(field.hitTestable().first);
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    // From one number to the next, it stays.
    await tester.tap(field.hitTestable().at(1));
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('ATK'));
    await settle(tester);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('build a deck and switch format', (tester) async {
    await open(tester);
    await tester.tap(find.text('Deck'));
    await settle(tester);
    await tester.tap(find.text('Deck mới'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Thử');
    await tester.tap(find.text('Lưu'));
    await waitFor(tester, find.text('Main Deck có 0 lá, cần ít nhất 40'));

    await tester.tap(find.text('Thêm bài'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'allure of darkness');
    await settle(tester);
    final add = find.widgetWithIcon(IconButton, Icons.add);
    for (var i = 0; i < 4; i++) {
      await tester.tap(add, warnIfMissed: false);
      await settle(tester);
    }
    await goBack(tester);
    expect(deckRepo.decks.single.main, hasLength(3));
    expect(find.text('×3'), findsOneWidget);
    expect(find.textContaining('Allure of Darkness: 3'), findsNothing);

    await tester.tap(find.text('OCG'));
    await settle(tester);
    expect(find.text('Allure of Darkness: 3 lá, tối đa 1'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.back_hand_outlined));
    await settle(tester);
    expect(find.text('Rút lại'), findsOneWidget);
  });

  testWidgets('LP pad, undo, and the saved duel', (tester) async {
    await open(tester);
    await tester.tap(find.text('Duel'));
    await settle(tester);
    await tester.tap(find.byTooltip('Trừ LP').last);
    await settle(tester);
    for (final key in ['2', '5', '00']) {
      await tester.tap(find.widgetWithText(FilledButton, key));
      await tester.pump();
    }
    expect(find.text('8000 − 2500 = 5500'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await settle(tester);
    await settle(tester);
    expect(find.text('5500'), findsOneWidget);
    expect(DuelController(prefs).state.lp, [5500, 8000]);

    await tester.tap(find.byTooltip('Hoàn tác'));
    await settle(tester);
    expect(find.text('8000'), findsNWidgets(2));
  });

  testWidgets('dice and coins', (tester) async {
    await open(tester);
    await tester.tap(find.text('Duel'));
    await settle(tester);
    await tester.tap(find.byTooltip('Xúc xắc và đồng xu'));
    await settle(tester);
    await tester.tap(find.byTooltip('+1'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Tung xúc xắc'));
    await settle(tester);
    expect(find.textContaining('Tổng: '), findsOneWidget);
    await tester.tap(find.text('Đồng xu'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Tung đồng xu'));
    await settle(tester);
    expect(find.textContaining(RegExp(r'Ngửa \d, sấp \d')), findsOneWidget);
  });

  testWidgets('search by set code and see every code', (tester) async {
    await open(tester);
    await tester.tap(find.text('Mã bài'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'ys17 en041');
    await waitFor(tester, find.text('1 lá'));
    expect(find.text('YS17-EN041'), findsOneWidget);
    await tester.tap(find.text('Decode Talker'));
    await settle(tester);
    await tester.tap(find.text('Mã bài'));
    await waitFor(tester, find.textContaining('TCG · '));
    expect(find.text('Starter Deck: Link Strike'), findsOneWidget);
    expect(find.textContaining('YS17-DE041'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('ST17-JP041'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(CodesTab),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  });

  testWidgets('a typing mistake still finds the card', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'decod taker');
    await waitFor(tester, find.textContaining('các tên gần giống'));
    expect(find.text('Decode Talker'), findsOneWidget);
  });

  testWidgets('offline images: confirm, download, retry', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cài đặt'));
    await settle(tester);
    final button = find.text('Tải ảnh offline');
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester);
    await tester.tap(button);
    await settle(tester);
    expect(find.textContaining('lá còn thiếu'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Tải'));
    // Only two cards have a picture in this test.
    await waitFor(tester, find.textContaining('ảnh chưa tải được'));
    expect(find.textContaining('2 / ${cards.length} ảnh'), findsOneWidget);
  });

  testWidgets('language switch', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cài đặt'));
    await settle(tester);
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(find.text('Default format'), findsOneWidget);
  });

  test('English counts read well', () {
    final l = lookupAppLocalizations(const Locale('en'));
    expect(l.resultCount(1), '1 card');
    expect(l.resultCount(0), '0 cards');
    expect(l.deckIssues(1, 'TCG'), '1 problem in TCG');
    expect(l.deckIssues(2, 'TCG'), '2 problems in TCG');
  });

  test('the share sheet needs a task name on BlueStacks', () {
    // An empty taskAffinity crashed BlueStacks when the sheet opened.
    final manifest = File('android/app/src/main/AndroidManifest.xml');
    expect(manifest.readAsStringSync(), isNot(contains('taskAffinity=""')));
  });
}
