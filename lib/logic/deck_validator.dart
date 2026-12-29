import 'dart:math';

import '../models/card.dart';
import '../models/deck.dart';
import '../models/game_format.dart';

enum DeckIssueType {
  mainTooSmall,
  mainTooLarge,
  extraTooLarge,
  sideTooLarge,
  forbidden,
  tooManyCopies,
  notReleased,
  unknownCard,
}

class DeckIssue {
  const DeckIssue(this.type, {this.cardName, this.count = 0, this.limit = 0});
  final DeckIssueType type;
  final String? cardName;
  final int count;
  final int limit;

  @override
  String toString() => '$type($cardName, $count/$limit)';
}

typedef CardLookup = YgoCard? Function(int id);

const mainMin = 40;
const mainMax = 60;
const extraMax = 15;
const sideMax = 15;

List<DeckIssue> validateDeck(
  Deck deck,
  CardLookup lookup, {
  YgoCard? Function(String name)? byName,
}) {
  final issues = <DeckIssue>[];
  if (deck.main.length < mainMin) {
    issues.add(
      DeckIssue(
        DeckIssueType.mainTooSmall,
        count: deck.main.length,
        limit: mainMin,
      ),
    );
  }
  void tooLarge(DeckIssueType type, int count, int limit) {
    if (count > limit) issues.add(DeckIssue(type, count: count, limit: limit));
  }

  tooLarge(DeckIssueType.mainTooLarge, deck.main.length, mainMax);
  tooLarge(DeckIssueType.extraTooLarge, deck.extra.length, extraMax);
  tooLarge(DeckIssueType.sideTooLarge, deck.side.length, sideMax);

  // Cards "always treated as" the same name share one copy limit.
  final groups = <String, List<YgoCard>>{};
  final unknown = <int, int>{};
  for (final id in deck.all) {
    final card = lookup(id);
    if (card == null) {
      unknown[id] = (unknown[id] ?? 0) + 1;
    } else {
      groups.putIfAbsent(card.deckName, () => []).add(card);
    }
  }

  groups.forEach((name, copies) {
    final distinct = copies.toSet();
    for (final card in distinct) {
      if (!card.isReleasedIn(deck.format)) {
        issues.add(DeckIssue(DeckIssueType.notReleased, cardName: card.name));
      }
    }
    var limit = distinct.map((c) => c.ban(deck.format).maxCopies).reduce(min);
    final original = byName?.call(name);
    if (original != null) {
      limit = min(limit, original.ban(deck.format).maxCopies);
    }
    if (copies.length <= limit) return;
    issues.add(
      DeckIssue(
        limit == BanStatus.forbidden.maxCopies
            ? DeckIssueType.forbidden
            : DeckIssueType.tooManyCopies,
        cardName: distinct.length == 1 ? distinct.first.name : name,
        count: copies.length,
        limit: limit,
      ),
    );
  });

  unknown.forEach((id, count) {
    issues.add(
      DeckIssue(DeckIssueType.unknownCard, cardName: '$id', count: count),
    );
  });
  return issues;
}
