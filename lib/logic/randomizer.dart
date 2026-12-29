import 'dart:math';

final _secure = Random.secure();

List<int> rollDice(int count, {Random? random}) =>
    List.generate(count, (_) => (random ?? _secure).nextInt(6) + 1);

/// true is heads.
List<bool> flipCoins(int count, {Random? random}) =>
    List.generate(count, (_) => (random ?? _secure).nextBool());

/// Draws up to [count] cards from a shuffled copy of [deck].
List<T> drawHand<T>(List<T> deck, int count, {Random? random}) =>
    (List.of(deck)..shuffle(random ?? _secure)).take(count).toList();
