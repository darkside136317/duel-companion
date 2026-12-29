import 'package:duel_companion/logic/deck_validator.dart';
import 'package:duel_companion/logic/ydk_codec.dart';
import 'package:duel_companion/models/card.dart';
import 'package:duel_companion/models/deck.dart';
import 'package:duel_companion/models/game_format.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

int id(String name) => named(name).id;

List<DeckIssue> check(Deck deck) =>
    validateDeck(deck, lookup, byName: lookupName);

/// Issues other than the Main Deck being short.
List<DeckIssue> cardIssues(Deck deck) => [
  for (final i in check(deck))
    if (i.type != DeckIssueType.mainTooSmall) i,
];

Deck deckOf(
  List<String> main, {
  List<String> extra = const [],
  List<String> side = const [],
  GameFormat format = GameFormat.tcg,
}) => Deck(
  id: '1',
  name: 'Test',
  format: format,
  main: main.map(id).toList(),
  extra: extra.map(id).toList(),
  side: side.map(id).toList(),
);

void main() {
  group('validateDeck', () {
    test('checks section sizes', () {
      final deck = Deck(
        id: '1',
        name: 'x',
        main: List.filled(61, id('Dark Magician')),
        extra: List.filled(16, id('Decode Talker')),
        side: List.filled(16, id('Umi')),
      );
      expect(
        check(deck).map((i) => i.type),
        containsAll([
          DeckIssueType.mainTooLarge,
          DeckIssueType.extraTooLarge,
          DeckIssueType.sideTooLarge,
        ]),
      );
      expect(
        check(Deck(id: '1', name: 'x')).single.type,
        DeckIssueType.mainTooSmall,
      );
    });

    test('counts copies across Main and Side', () {
      final three = List.filled(3, 'Dark Magician');
      expect(cardIssues(deckOf(three)), isEmpty);
      final issue = cardIssues(deckOf(three, side: ['Dark Magician'])).single;
      expect(issue.type, DeckIssueType.tooManyCopies);
      expect((issue.count, issue.limit), (4, 3));
    });

    test('uses the banlist of the chosen format', () {
      Deck albion(GameFormat f) =>
          deckOf([], extra: ['Albion the Branded Dragon'], format: f);
      expect(
        cardIssues(albion(GameFormat.tcg)).single.type,
        DeckIssueType.forbidden,
      );
      expect(cardIssues(albion(GameFormat.ocg)), isEmpty);

      final allure = List.filled(2, 'Allure of Darkness');
      expect(cardIssues(deckOf(allure)), isEmpty);
      expect(
        cardIssues(deckOf(allure, format: GameFormat.ocg)).single.limit,
        1,
      );

      final ash = List.filled(3, 'Ash Blossom & Joyous Spring');
      expect(cardIssues(deckOf(ash)), isEmpty);
      expect(cardIssues(deckOf(ash, format: GameFormat.ocg)).single.limit, 2);
    });

    test('cards treated as the same name share the limit', () {
      final issue = cardIssues(
        deckOf([
          'Harpie Lady',
          'Harpie Lady 1',
          'Harpie Lady 2',
          'Cyber Harpie Lady',
        ]),
      ).single;
      expect(issue.cardName, 'Harpie Lady');
      expect(issue.count, 4);
    });

    test('a treated-as card follows the ban status of the original', () {
      YgoCard card(int id, String name, {String? as, BanStatus? ban}) =>
          YgoCard(
            id: id,
            name: name,
            type: 'Normal Spell',
            frame: 'spell',
            desc: '',
            treatedAs: as,
            banTcg: ban ?? BanStatus.unlimited,
          );
      final original = card(1, 'A', ban: BanStatus.forbidden);
      final copy = card(2, 'B', as: 'A');
      final issues = validateDeck(
        Deck(id: '1', name: 'x', main: [2]),
        (id) => id == 2 ? copy : null,
        byName: (n) => n == 'A' ? original : null,
      );
      expect(issues.map((i) => i.type), contains(DeckIssueType.forbidden));
    });

    test('reports unreleased and unknown cards', () {
      final ocgOnly = YgoCard(
        id: 5,
        name: 'New',
        type: 'Normal Spell',
        frame: 'spell',
        desc: '',
        inTcg: false,
      );
      final types = validateDeck(
        Deck(id: '1', name: 'x', main: [5, 999]),
        (id) => id == 5 ? ocgOnly : null,
      ).map((i) => i.type);
      expect(
        types,
        containsAll([DeckIssueType.notReleased, DeckIssueType.unknownCard]),
      );
    });
  });

  group('ydk', () {
    test('round trip keeps every section', () {
      final deck = deckOf(
        ['Dark Magician', 'Dark Magician', 'Umi'],
        extra: ['Decode Talker'],
        side: ['Stardust Dragon', 'Solemn Judgment'],
      );
      final back = parseYdk(writeYdk(deck), lookup);
      expect(back.main, deck.main);
      expect(back.extra, deck.extra);
      expect(back.side, deck.side);
      expect(back.unknown, isEmpty);
    });

    test('resolves alternate art, CRLF, BOM, zeros and unknown cards', () {
      final result = parseYdk(
        '\uFEFF#created by x\r\n#main\r\n46986414\r\n00295517\r\n123\r\n'
        '#extra\r\n1861630\r\n!side\r\n89631140\r\n',
        lookup,
      );
      expect(result.main, [id('Dark Magician'), id('A Legendary Ocean')]);
      expect(result.extra, [id('Decode Talker')]);
      expect(result.side, [id('Blue-Eyes White Dragon')]);
      expect(result.unknown, [123]);
    });

    test('moves cards listed in the wrong section', () {
      final result = parseYdk('#main\n1861629\n#extra\n22702055\n', lookup);
      expect(result.main, [id('Umi')]);
      expect(result.extra, [id('Decode Talker')]);
    });

    test('text that is not a deck gives an empty result', () {
      expect(parseYdk('hello\nworld', lookup).isEmpty, isTrue);
    });
  });
}
