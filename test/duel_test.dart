import 'dart:convert';
import 'dart:math';

import 'package:duel_companion/logic/life_points.dart';
import 'package:duel_companion/logic/randomizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026, 1, 1, 12);

  test('LP changes, never below zero, and undo restores each step', () {
    final duel = DuelState()
      ..add(0, -2500, t0)
      ..halve(1, t0)
      ..add(0, -9000, t0)
      ..add(1, 1000, t0);
    expect(duel.lp, [0, 5000]);
    expect(duel.history.map((h) => h.delta), [-2500, -4000, -5500, 1000]);
    duel.undo();
    duel.undo();
    expect(duel.lp, [5500, 4000]);
    duel.undo();
    duel.undo();
    expect(duel.lp, [8000, 8000]);
    expect(duel.undo(), isFalse);
  });

  test('halving rounds up', () {
    final duel = DuelState()
      ..setLp(0, 1125, t0)
      ..halve(0, t0);
    expect(duel.lp[0], 563);
  });

  test('a change of nothing is not logged', () {
    expect((DuelState()..add(0, 0, t0)).history, isEmpty);
  });

  test('clock pauses and resumes', () {
    final duel = DuelState()..startClock(t0);
    final t1 = t0.add(const Duration(minutes: 5));
    duel.pauseClock(t1);
    final t2 = t1.add(const Duration(hours: 1));
    expect(duel.elapsedAt(t2), const Duration(minutes: 5));
    duel.startClock(t2);
    expect(
      duel.elapsedAt(t2.add(const Duration(minutes: 1))),
      const Duration(minutes: 6),
    );
  });

  test('a saved duel comes back the same, clock still running', () {
    final duel = DuelState(startingLp: 4000)
      ..startClock(t0)
      ..add(1, -700, t0);
    final back = DuelState.fromJson(
      jsonDecode(jsonEncode(duel.toJson())) as Map<String, dynamic>,
    );
    expect(back.lp, [4000, 3300]);
    expect(back.startingLp, 4000);
    expect(back.isRunning, isTrue);
    expect(
      back.elapsedAt(t0.add(const Duration(seconds: 90))),
      const Duration(seconds: 90),
    );
    expect(back.undo(), isTrue);
    expect(back.lp, [4000, 4000]);
  });

  test('dice and coins give every result about equally often', () {
    final random = Random(7);
    final rolls = rollDice(60000, random: random);
    for (var face = 1; face <= 6; face++) {
      expect(rolls.where((r) => r == face).length, closeTo(10000, 500));
    }
    expect(rolls.toSet(), {1, 2, 3, 4, 5, 6});
    final heads = flipCoins(20000, random: random).where((h) => h).length;
    expect(heads, closeTo(10000, 400));
  });

  test('a test hand draws from the deck without repeats', () {
    final hand = drawHand(List.generate(40, (i) => i), 5);
    expect(hand.toSet(), hasLength(5));
    expect(drawHand([1, 2], 5), hasLength(2));
  });
}
