import 'package:duel_companion/logic/card_search.dart';
import 'package:duel_companion/logic/fuzzy_names.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('counts typing mistakes', () {
    expect(typoDistance('talker', 'talker', 1), 0);
    expect(typoDistance('taker', 'talker', 1), 1); // left out
    expect(typoDistance('tallker', 'talker', 1), 1); // added
    expect(typoDistance('tilker', 'talker', 1), 1); // changed
    expect(typoDistance('tlaker', 'talker', 1), 1); // swapped
    expect(typoDistance('tlkr', 'talker', 1), isNull);
    expect(typoDistance('tlkr', 'talker', 2), 2);
    expect(typoDistance('dark', 'darkness', 1), isNull);
    expect(typoDistance('drak', 'darkness', 1, prefix: true), 1);
    expect(typoDistance('talkers', 'talker', 1, prefix: true), 1);
  });

  test('finds names despite typing mistakes', () {
    for (final (typed, name) in [
      ('decod taker', 'Decode Talker'),
      ('dceode talker', 'Decode Talker'),
      ('dark magican', 'Dark Magician'),
      ('darkmagican', 'Dark Magician'),
      ('blueyes white dragon', 'Blue-Eyes White Dragon'),
      ('blu eyes wite dragon', 'Blue-Eyes White Dragon'),
      ('ash blosom', 'Ash Blossom & Joyous Spring'),
      ('apolousa', 'Apollousa, Bow of the Goddess'),
      ('solem judgement', 'Solemn Judgment'),
      ('stardsut drag', 'Stardust Dragon'),
    ]) {
      final found = searchCards(cards, typed);
      expect(found.approximate, isTrue, reason: typed);
      expect(found.cards.first.name, name, reason: typed);
    }
  });

  test('stays out of the way of exact matches and nonsense', () {
    expect(searchCards(cards, 'dark magician').approximate, isFalse);
    expect(searchCards(cards, 'negate the activation').approximate, isFalse);
    expect(searchCards(cards, 'qqwxz zzk').cards, isEmpty);
    expect(searchCards(cards, 'xq').cards, isEmpty);
  });
}
