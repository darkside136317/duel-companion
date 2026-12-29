import 'package:duel_companion/logic/card_search.dart';
import 'package:duel_companion/models/card.dart';
import 'package:duel_companion/screens/cards/card_detail_screen.dart';
import 'package:duel_companion/screens/cards/filter_screen.dart';
import 'package:duel_companion/screens/decks/deck_editor_screen.dart';
import 'package:duel_companion/widgets/card_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

const _desktop = Size(2800, 1800);

void main() {
  useApp();

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).hitTestable().first, text);
    await settle(tester);
  }

  testWidgets('a wide window shows the card next to the list', (tester) async {
    await open(tester, size: _desktop);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.textContaining('Chọn một lá bài'), findsOneWidget);

    await type(tester, 'decode');
    await tester.tap(find.byType(CardTile));
    await settle(tester);
    expect(find.byType(CardDetailScreen), findsOneWidget);
    expect(find.byType(CardTile).hitTestable(), findsOneWidget);
    expect(tester.widget<CardTile>(find.byType(CardTile)).selected, isTrue);
    expect(find.byType(BackButton), findsNothing);

    // A narrow window goes back to one column and keeps what was typed.
    tester.view.physicalSize = const Size(720, 1280);
    await settle(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(CardDetailScreen), findsNothing);
    expect(find.text('decode'), findsOneWidget);
    tester.view.physicalSize = _desktop;
    await settle(tester);
    expect(find.byType(CardDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('decks are built and deleted next to their list', (tester) async {
    await open(tester, size: _desktop);
    await tester.tap(find.text('Deck'));
    await settle(tester);
    await tester.tap(find.text('Deck mới'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Thử');
    await tester.tap(find.text('Lưu'));
    await waitFor(tester, find.byType(DeckEditorScreen));
    expect(find.text('Thử').hitTestable(), findsNWidgets(2));

    await tester.tap(find.text('Thêm bài'));
    await settle(tester);
    await type(tester, 'allure of darkness');
    await tester.tap(find.widgetWithIcon(IconButton, Icons.add));
    await settle(tester);
    expect(deckRepo.decks.single.main, hasLength(1));
    // The back button of the phone closes the search, not the app.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Thêm bài').hitTestable(), findsOneWidget);

    await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton).last);
    await settle(tester);
    await tester.tap(find.text('Xóa'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await waitFor(tester, find.textContaining('Chọn một deck'));
    expect(deckRepo.decks, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one tap filters by kind, and a chip drops a filter', (
    tester,
  ) async {
    await open(tester);
    Iterable<YgoCard> shown() =>
        tester.widgetList<CardTile>(find.byType(CardTile)).map((t) => t.card);
    await tester.tap(find.text('Spell'));
    await settle(tester);
    expect(shown().every((c) => c.kind == CardKind.spell), isTrue);
    await tester.tap(find.text('Spell'));
    await settle(tester);
    expect(shown().every((c) => c.kind == CardKind.spell), isFalse);

    await tester.tap(find.byTooltip('Bộ lọc'));
    await settle(tester);
    final before = tester.widget<Text>(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(Text),
      ),
    );
    await tester.tap(find.text('Link').first);
    await settle(tester);
    final button = find.textContaining(RegExp(r'^Xem \d+ lá$'));
    expect(tester.widget<Text>(button).data, isNot(before.data));
    final count = tester.widget<Text>(button).data!.split(' ')[1];
    await tester.tap(button);
    await settle(tester);
    expect(find.text('$count lá'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Link'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(InputChip),
        matching: find.byTooltip('Xóa'),
      ),
    );
    await settle(tester);
    expect(find.byType(InputChip), findsNothing);
    expect(find.text('$count lá'), findsNothing);
  });

  testWidgets('text that starts a code and is in a name offers both', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'st');
    final offer = find.textContaining('có mã bắt đầu bằng');
    await waitFor(tester, offer);
    await tester.tap(offer);
    await settle(tester);
    expect(offer, findsNothing);
    final code = tester
        .widgetList<CardTile>(find.byType(CardTile))
        .map((t) => t.code);
    expect(code.every((c) => c!.startsWith('ST')), isTrue);
    await tester.tap(find.textContaining('có tên hoặc hiệu ứng chứa'));
    await settle(tester);
    expect(offer, findsOneWidget);
  });

  testWidgets('results can be a grid, which is remembered', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Xem dạng lưới'));
    await settle(tester);
    expect(find.byType(CardTile), findsNothing);
    expect(prefs.getBool('cardGrid'), isTrue);
    await tester.tap(find.byType(CardGridTile).first);
    await settle(tester);
    expect(find.byType(CardDetailScreen), findsOneWidget);
  });

  testWidgets('a wide window keeps the search in sight while filtering', (
    tester,
  ) async {
    await open(tester, size: _desktop);
    await tester.tap(find.byTooltip('Bộ lọc'));
    await settle(tester);
    expect(tester.getSize(find.byType(FilterScreen)).width, 440);
    await tester.tapAt(const Offset(300, 700));
    await settle(tester);
    expect(find.byType(FilterScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('changing the kind drops filters that are not about it', () {
    const filter = CardFilter(
      kind: CardKind.monster,
      attributes: {'DARK'},
      atk: IntRange(1000),
      archetype: 'Albaz',
    );
    final spells = filter.withKind(CardKind.spell);
    expect(spells.attributes, isEmpty);
    expect(spells.atk.isEmpty, isTrue);
    expect(spells.archetype, 'Albaz');
    expect(filter.withKind(null).attributes, {'DARK'});
    expect(filter.without({FilterPart.archetype}).activeCount, 3);
  });
}
