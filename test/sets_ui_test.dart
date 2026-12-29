import 'package:duel_companion/screens/sets/set_detail_screen.dart';
import 'package:duel_companion/widgets/card_image.dart';
import 'package:duel_companion/widgets/card_tile.dart';
import 'package:duel_companion/widgets/set_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

void main() {
  useApp();

  Future<void> openSets(WidgetTester tester, {bool small = true}) async {
    await tester.tap(find.byIcon(Icons.inventory_2_outlined));
    await waitFor(tester, find.byType(FilterChip));
    if (small) {
      await tester.tap(find.byType(FilterChip));
      await settle(tester);
    }
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).hitTestable(), text);
    await settle(tester);
    await settle(tester);
  }

  testWidgets('find a set, see its cards by foil, open one and go back to a '
      'set from its codes', (tester) async {
    await open(tester);
    await openSets(tester);
    await type(tester, 'YS17');
    expect(find.text('Starter Deck: Link Strike'), findsOneWidget);
    expect(find.byType(RegionBadge).hitTestable(), findsWidgets);
    await tester.tap(find.text('Starter Deck: Link Strike'));
    await settle(tester);
    expect(find.byType(SetDetailScreen), findsOneWidget);
    expect(find.textContaining('Ultra Rare · 1'), findsOneWidget);
    expect(find.text('041'), findsOneWidget);

    await tester.tap(find.text('Theo số'));
    await settle(tester);
    expect(find.text('UR'), findsOneWidget);
    await tester.tap(find.byTooltip('Xem dạng danh sách'));
    await settle(tester);
    expect(find.text('041 · UR'), findsOneWidget);

    await tester.tap(find.byType(CardTile).hitTestable());
    await settle(tester);
    await tester.tap(find.text('Mã bài').last);
    final link = find.byIcon(Icons.chevron_right).hitTestable();
    await waitFor(tester, link);
    await tester.tap(link.first);
    await settle(tester);
    expect(find.byType(SetDetailScreen), findsOneWidget);
    expect(find.text('Starter Deck: Link Strike'), findsWidgets);
  });

  testWidgets('an AE set says that its rarities are not known', (tester) async {
    await open(tester);
    await openSets(tester);
    await tester.tap(find.text('AE').hitTestable());
    await settle(tester);
    await type(tester, 'creation pack 12');
    await tester.tap(find.text('Creation Pack 12'));
    await settle(tester);
    expect(
      find.text('Nguồn dữ liệu chưa có foil của set này.'),
      findsOneWidget,
    );
    expect(find.text('Theo foil'), findsNothing);
    expect(find.byType(CardImage).hitTestable(), findsWidgets);
  });

  testWidgets('small sets stay out of the way until asked for', (tester) async {
    await open(tester);
    await openSets(tester, small: false);
    int count() {
      final label = tester.widget<Text>(
        find.textContaining(RegExp(r'^\d+ set$')),
      );
      return int.parse(label.data!.split(' ').first);
    }

    final few = count();
    await tester.tap(find.byType(FilterChip));
    await settle(tester);
    expect(count(), greaterThan(few * 5));
    await type(tester, 'qwertyuiop');
    expect(find.textContaining('Không có set nào khớp'), findsOneWidget);
  });

  for (final locale in ['vi', 'en']) {
    testWidgets('sets fit with large text ($locale)', (tester) async {
      await open(tester, locale: locale, textScale: 1.5);
      await openSets(tester);
      await type(tester, 'legend');
      await tester.tap(find.byType(SetImage).hitTestable().first);
      await settle(tester);
      for (final view in [Icons.view_list, Icons.grid_view]) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await settle(tester);
        await tester.tap(find.byIcon(view));
        await settle(tester);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
