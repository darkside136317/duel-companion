import 'package:duel_companion/widgets/card_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

void main() {
  useApp();

  // Any overflow fails these tests.
  for (final locale in ['vi', 'en']) {
    testWidgets('large text fits on a small phone ($locale)', (tester) async {
      await open(tester, locale: locale, textScale: 1.5);
      await tester.tap(find.byIcon(Icons.tune));
      await settle(tester);
      await tester.drag(find.byType(ListView).last, const Offset(0, -2500));
      await settle(tester);
      await tester.tap(find.byType(FilledButton).last);
      await settle(tester);
      await tester.tap(find.byType(CardTile).first);
      await settle(tester);
      await goBack(tester);
      for (final icon in [
        Icons.style_outlined,
        Icons.calculate_outlined,
        Icons.settings_outlined,
      ]) {
        await tester.tap(find.byIcon(icon).last);
        await settle(tester);
      }
      await tester.tap(find.byIcon(Icons.calculate_outlined));
      await settle(tester);
      await tester.tap(find.byIcon(Icons.remove).last);
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('every tab fits with the phone on its side', (tester) async {
    await open(tester, locale: 'en', size: const Size(1280, 720));
    await tester.tap(find.byType(CardTile).first);
    await settle(tester);
    await goBack(tester);
    for (final icon in [
      Icons.style_outlined,
      Icons.settings_outlined,
      Icons.calculate_outlined,
    ]) {
      await tester.tap(find.byIcon(icon).last);
      await settle(tester);
    }
    await tester.tap(find.byIcon(Icons.remove).last);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
