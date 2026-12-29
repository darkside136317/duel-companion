import 'package:duel_companion/logic/card_search.dart';
import 'package:duel_companion/models/card.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

List<String> find(String q, [CardFilter f = const CardFilter()]) => [
  for (final c in searchCards(cards, q, filter: f).cards) c.name,
];

void main() {
  test('reads monsters, links and pendulums', () {
    final link = named('Decode Talker');
    expect(link.link, 3);
    expect(link.linkMarkers, ['Top', 'Bottom-Left', 'Bottom-Right']);
    expect(link.level, isNull);
    expect(link.def, isNull);
    expect(link.isExtraDeck, isTrue);
    expect(link.desc, isNot(contains('\r')));

    final pendulum = named('Odd-Eyes Pendulum Dragon');
    expect(pendulum.scale, 4);
    expect(pendulum.isPendulum, isTrue);
    expect(pendulum.isExtraDeck, isFalse);
    expect(named('Apollousa, Bow of the Goddess').atk, -1);
  });

  test('ignores case and punctuation', () {
    expect(find('blue eyes').first, 'Blue-Eyes White Dragon');
    expect(find('BLUE-EYES').first, 'Blue-Eyes White Dragon');
    expect(find('đark mágician').first, 'Dark Magician');
    expect(find('ash blossom joyous').first, 'Ash Blossom & Joyous Spring');
  });

  test('puts exact names first, then name matches, then effect text', () {
    expect(find('dark magician').take(2), [
      'Dark Magician',
      'Dark Magician Girl',
    ]);
    expect(find('umi').first, 'Umi');
    expect(find('negate the activation'), contains('Decode Talker'));
  });

  test('finds a card by any of its passcodes', () {
    expect(find('1861629').first, 'Decode Talker');
    expect(find('46986414').first, 'Dark Magician');
  });

  test('filters', () {
    expect(find('', const CardFilter(frames: {'link'})), [
      'Apollousa, Bow of the Goddess',
      'Decode Talker',
    ]);
    expect(find('', const CardFilter(frames: {'pendulum'})), [
      'Odd-Eyes Pendulum Dragon',
    ]);
    expect(find('', const CardFilter(kind: CardKind.trap)), [
      'Solemn Judgment',
    ]);
    expect(find('', const CardFilter(spellTrapTypes: {'Field'})), [
      'A Legendary Ocean',
      'Umi',
    ]);
    expect(find('', const CardFilter(atk: IntRange(3000), races: {'Dragon'})), [
      'Blue-Eyes White Dragon',
    ]);
    // A "?" ATK never matches a number range.
    expect(
      find('', const CardFilter(atk: IntRange(null, 5000))),
      isNot(contains('Apollousa, Bow of the Goddess')),
    );
    expect(
      find('', const CardFilter(level: IntRange(3, 3))),
      contains('Decode Talker'),
    );
  });

  test('banlist filter follows the format', () {
    List<String> forbidden(GameFormat f) =>
        find('', CardFilter(banStatus: BanStatus.forbidden, format: f));
    expect(forbidden(GameFormat.tcg), contains('Albion the Branded Dragon'));
    expect(forbidden(GameFormat.tcg), isNot(contains('Amazoness Archer')));
    expect(forbidden(GameFormat.ocg), contains('Amazoness Archer'));
    expect(
      forbidden(GameFormat.ocg),
      isNot(contains('Albion the Branded Dragon')),
    );
  });

  test('sorts by ATK', () {
    final names = [
      for (final c in searchCards(cards, '', sort: CardSort.atk).cards) c.name,
    ];
    expect(names.take(2), ['Black Luster Soldier', 'Blue-Eyes White Dragon']);
  });

  test(
    'latest reveals first by default, best match once something is typed',
    () {
      List<String> names(String q, {CardSort? sort, GameFormat? format}) => [
        for (final c in searchCards(
          cards,
          q,
          sort: sort,
          format: format ?? GameFormat.tcg,
        ).cards)
          c.name,
      ];
      expect(names('').first, 'Albion the Branded Dragon'); // 2021-06-03
      expect(names('dark magician').first, 'Dark Magician');
      // The Girl came out later than Dark Magician.
      expect(
        names('dark magician', sort: CardSort.newest).first,
        'Dark Magician Girl',
      );
      // Allure of Darkness: TCG January 2008, OCG September 2008.
      // Stardust Dragon: TCG August 2008, OCG April 2008.
      bool allureFirst(GameFormat f) {
        final list = names('', sort: CardSort.released, format: f);
        return list.indexOf('Allure of Darkness') <
            list.indexOf('Stardust Dragon');
      }

      expect(allureFirst(GameFormat.tcg), isFalse);
      expect(allureFirst(GameFormat.ocg), isTrue);
    },
  );

  test('a card out in one region only still has a date', () {
    final card = YgoCard.fromSlim({
      'id': 1, 'n': 'New', 't': '', 'f': 'effect', 'd': '', //
      'ocg': 1, 'od': '2027-01-23',
    });
    expect(card.newestDate(GameFormat.tcg), '2027-01-23');
    expect(card.dateIn(GameFormat.tcg), isNull);
  });

  test('deck search hides tokens, skills and the placeholder', () {
    final names = [
      for (final c in searchCards(cards, '', deckOnly: true).cards) c.name,
    ];
    expect(names, isNot(contains('???')));
    expect(names, isNot(contains('Ancient Gear Token')));
    expect(names, isNot(contains('Ancient Fusion')));
    expect(names, contains('Umi'));
  });

  test('an empty search starts with playable cards', () {
    final all = searchCards(cards, '').cards;
    expect(all, hasLength(cards.length));
    expect(all.first.canBeInDeck, isTrue);
    expect(all.last.canBeInDeck, isFalse);
  });
}
