// Walks through the real app, with real data, on a phone or a simulator.
// `tools/ios_tour.sh` keeps a screenshot wherever this prints "SHOT:name".
// ignore_for_file: avoid_print

import 'package:duel_companion/main.dart' as app;
import 'package:duel_companion/screens/sets/set_detail_screen.dart';
import 'package:duel_companion/widgets/card_tile.dart';
import 'package:duel_companion/widgets/set_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('tour', timeout: const Timeout(Duration(minutes: 12)), (
    tester,
  ) async {
    final failures = <String>[];

    Future<void> rest([int milliseconds = 900]) =>
        tester.pump(Duration(milliseconds: milliseconds));

    Future<void> shot(String name, {int wait = 1}) async {
      await rest(wait * 1000);
      print('SHOT:$name');
      await rest(3500);
    }

    Future<void> waitFor(Finder finder, {int seconds = 30}) async {
      final clock = Stopwatch()..start();
      while (finder.evaluate().isEmpty) {
        if (clock.elapsed.inSeconds > seconds) {
          throw TestFailure('Nothing after $seconds s: $finder');
        }
        await rest(250);
      }
      await rest();
    }

    Future<void> tap(Finder finder) async {
      await waitFor(finder);
      await tester.tap(finder.hitTestable().first);
      await rest();
    }

    Future<void> type(String text) async {
      await tester.enterText(find.byType(TextField).hitTestable().first, text);
      await rest(1500);
    }

    void hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

    /// One broken screen must not hide the state of the others.
    Future<void> part(String name, Future<void> Function() body) async {
      try {
        await body();
      } catch (e) {
        failures.add('$name: $e');
        print('PART FAILED $name: $e');
        await shot('failed-$name');
      }
      hideKeyboard();
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .popUntil((route) => route.isFirst);
      await rest();
    }

    // At the bottom of a phone, at the side of a tablet.
    Finder tab(String label) => find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is NavigationBar || w is NavigationRail,
      ),
      matching: find.text(label),
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', 'vi');
    await app.main();

    await part('first-start', () async {
      await waitFor(find.text('Tải xuống'));
      await shot('01-first-start');
      final clock = Stopwatch()..start();
      await tester.tap(find.text('Tải xuống'));
      await waitFor(find.byType(CardTile), seconds: 180);
      print('Cards were there after ${clock.elapsed.inSeconds} s');
      await shot('02-newest', wait: 12);
    });

    await part('search', () async {
      await tap(find.byType(TextField));
      await type('chaos');
      await shot('03-search', wait: 4);
      await type('decode talker');
      hideKeyboard();
      await tap(find.widgetWithText(CardTile, 'Decode Talker'));
      await shot('04-card', wait: 4);
      await tap(find.text('Mã bài'));
      await shot('05-codes', wait: 3);
      await tap(find.text('Ruling'));
      await waitFor(find.textContaining('Hỏi đáp'));
      await shot('06-rulings');
    });

    await part('filters', () async {
      await tap(find.byTooltip('Bộ lọc'));
      final field = find.byType(TextField);
      await tester.scrollUntilVisible(
        find.text('ATK'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(field);
      await shot('07-number-keyboard', wait: 2);
      final keyboard = tester.view.viewInsets.bottom;
      print('Keyboard height: $keyboard');
      await tap(find.text('ATK'));
      await rest(1500);
      expect(tester.view.viewInsets.bottom, 0);
      expect(
        find.textContaining(RegExp('^Xem .* lá')).hitTestable(),
        findsOneWidget,
      );
      await shot('07b-keyboard-closed');
    });

    await part('sets', () async {
      await tap(tab('Set'));
      await waitFor(find.byType(RegionBadge));
      await shot('08-sets', wait: 8);
      await type('PASO');
      hideKeyboard();
      await tap(find.text('Pride and Soul'));
      await waitFor(find.byType(SetDetailScreen));
      await shot('09-set', wait: 12);
    });

    await part('deck', () async {
      await tap(tab('Deck'));
      await tap(find.text('Deck mới'));
      await tester.enterText(find.byType(TextField).last, 'Tour');
      await tap(find.text('Lưu'));
      await tap(find.text('Thêm bài'));
      await type('ash blossom');
      final add = find.widgetWithIcon(IconButton, Icons.add);
      for (var i = 0; i < 3; i++) {
        await tap(add);
      }
      hideKeyboard();
      await tap(find.byType(BackButton));
      expect(find.text('×3'), findsOneWidget);
      await shot('10-deck', wait: 4);
    });

    await part('duel', () async {
      await tap(tab('Duel'));
      await tap(find.byTooltip('Trừ LP').last);
      for (final key in ['2', '5', '00']) {
        await tap(find.widgetWithText(FilledButton, key));
      }
      await shot('11-lp-pad');
      await tap(find.text('OK'));
      await rest(1500);
      expect(find.text('5500'), findsOneWidget);
      await shot('12-duel');
      await tap(find.byTooltip('Xúc xắc và đồng xu'));
      await tap(find.widgetWithText(FilledButton, 'Tung xúc xắc'));
      await shot('13-dice', wait: 2);
    });

    await part('settings', () async {
      await tap(tab('Cài đặt'));
      await tap(find.text('Tối'));
      await tap(find.text('English'));
      await waitFor(find.text('Default format'));
      await shot('14-settings');
      await tap(tab('Cards'));
      await shot('15-dark', wait: 4);
    });

    // The share sheet belongs to the system and stays open, so it goes last.
    await part('share', () async {
      await tap(tab('Decks'));
      await tap(find.text('Tour'));
      await tap(find.byWidgetPredicate((w) => w is PopupMenuButton));
      await tap(find.text('Share .ydk'));
      await shot('16-share', wait: 4);
    });

    expect(failures, isEmpty, reason: failures.join('\n'));
  });
}
