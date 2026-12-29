import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/deck_repository.dart';
import '../../logic/deck_validator.dart';
import '../../logic/randomizer.dart';
import '../../models/card.dart';
import '../../models/deck.dart';
import '../../models/game_format.dart';
import '../../widgets/card_image.dart';
import '../../widgets/common.dart';
import '../cards/card_detail_screen.dart';
import '../cards/card_search_screen.dart';
import 'deck_list_screen.dart';

String issueText(BuildContext context, DeckIssue i) {
  final l = context.l10n;
  final name = i.cardName ?? '';
  return switch (i.type) {
    DeckIssueType.mainTooSmall => l.issueMainSmall(i.count, i.limit),
    DeckIssueType.mainTooLarge => l.issueTooLarge(i.count, i.limit, 'Main'),
    DeckIssueType.extraTooLarge => l.issueTooLarge(i.count, i.limit, 'Extra'),
    DeckIssueType.sideTooLarge => l.issueTooLarge(i.count, i.limit, 'Side'),
    DeckIssueType.forbidden => l.issueForbidden(name),
    DeckIssueType.tooManyCopies => l.issueCopies(i.count, i.limit, name),
    DeckIssueType.notReleased => l.issueNotReleased(name),
    DeckIssueType.unknownCard => l.issueUnknown(name),
  };
}

class DeckEditorScreen extends StatelessWidget {
  const DeckEditorScreen(this.deck, {super.key});
  final Deck deck;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = context.watch<DeckRepository>();
    final cards = context.watch<CardRepository>();
    // Beside the list of decks, this stays after its deck was deleted.
    if (!Navigator.canPop(context) && repo.byId(deck.id) == null) {
      return Scaffold(
        body: EmptyMessage(l.pickDeck, icon: Icons.style_outlined),
      );
    }
    final issues = validateDeck(deck, cards.byId, byName: cards.byName);

    return Scaffold(
      appBar: AppBar(
        title: Text(deck.name),
        actions: [
          IconButton(
            tooltip: l.testHand,
            icon: const Icon(Icons.back_hand_outlined),
            onPressed: () {
              if (deck.main.isEmpty) {
                context.toast(l.emptyMain);
                return;
              }
              showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (_) => _TestHand(deck),
              );
            },
          ),
          DeckMenu(deck, onDeleted: () => Navigator.maybePop(context)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => CardSearchScreen(deck: deck)),
        ),
        icon: const Icon(Icons.add),
        label: Text(l.addCards),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<GameFormat>(
              showSelectedIcon: false,
              segments: [
                for (final f in GameFormat.values)
                  ButtonSegment(value: f, label: Text(f.label)),
              ],
              selected: {deck.format},
              onSelectionChanged: (s) {
                deck.format = s.first;
                repo.save(deck);
              },
            ),
          ),
          _Issues(deck, issues),
          for (final section in DeckSection.values)
            _Section(deck: deck, section: section),
        ],
      ),
    );
  }
}

class _Issues extends StatelessWidget {
  const _Issues(this.deck, this.issues);
  final Deck deck;
  final List<DeckIssue> issues;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (issues.isEmpty) {
      return ListTile(
        leading: Icon(Icons.check_circle, color: context.colors.primary),
        title: Text(l.deckLegal(deck.format.label)),
      );
    }
    return ExpansionTile(
      initiallyExpanded: true,
      shape: const Border(),
      leading: Icon(Icons.error_outline, color: context.colors.error),
      title: Text(l.deckIssues(issues.length, deck.format.label)),
      childrenPadding: const EdgeInsets.fromLTRB(56, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      children: [
        for (final issue in issues)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(issueText(context, issue)),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.deck, required this.section});
  final Deck deck;
  final DeckSection section;

  static const _names = {
    DeckSection.main: 'Main',
    DeckSection.extra: 'Extra',
    DeckSection.side: 'Side',
  };

  @override
  Widget build(BuildContext context) {
    final repo = context.watch<CardRepository>();
    final counts = <int, int>{};
    for (final id in deck.section(section)) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final cards = [for (final id in counts.keys) ?repo.byId(id)]
      ..sort((a, b) {
        final kind = a.kind.index.compareTo(b.kind.index);
        return kind != 0 ? kind : a.searchName.compareTo(b.searchName);
      });
    int total(CardKind kind) => cards
        .where((c) => c.kind == kind)
        .fold(0, (sum, c) => sum + counts[c.id]!);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${_names[section]}  ${deck.section(section).length}',
                  style: context.text.titleMedium,
                ),
                if (section == DeckSection.main && cards.isNotEmpty)
                  TextSpan(
                    text:
                        '    Monster ${total(CardKind.monster)} · '
                        'Spell ${total(CardKind.spell)} · '
                        'Trap ${total(CardKind.trap)}',
                    style: context.text.bodySmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (cards.isEmpty)
            Text(
              context.l10n.emptySection,
              style: TextStyle(color: context.colors.onSurfaceVariant),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 76,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: cardAspectRatio,
              ),
              itemCount: cards.length,
              itemBuilder: (context, i) => _DeckCard(
                deck: deck,
                section: section,
                card: cards[i],
                count: counts[cards[i].id]!,
              ),
            ),
        ],
      ),
    );
  }
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({
    required this.deck,
    required this.section,
    required this.card,
    required this.count,
  });
  final Deck deck;
  final DeckSection section;
  final YgoCard card;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${card.name} ×$count',
    child: GestureDetector(
      onTap: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => _CardSheet(deck: deck, section: section, card: card),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CardImage(card, key: ValueKey(card.id)),
          Positioned(
            left: 2,
            top: 2,
            child: BanBadge(card.ban(deck.format), size: 18),
          ),
          if (count > 1)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: context.colors.primary,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(6),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Text(
                  '×$count',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: context.colors.onPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _CardSheet extends StatelessWidget {
  const _CardSheet({
    required this.deck,
    required this.section,
    required this.card,
  });
  final Deck deck;
  final DeckSection section;
  final YgoCard card;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = context.watch<DeckRepository>();
    final count = deck.section(section).where((id) => id == card.id).length;
    final inSide = section == DeckSection.side;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(card.name),
            subtitle: Text(cardSummary(card)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                  tooltip: l.delete,
                  icon: const Icon(Icons.remove),
                  onPressed: count == 0
                      ? null
                      : () => repo.removeCard(deck, card, section),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '$count',
                    textAlign: TextAlign.center,
                    style: context.text.titleLarge,
                  ),
                ),
                IconButton.outlined(
                  tooltip: l.addToDeck,
                  icon: const Icon(Icons.add),
                  onPressed: deck.count(card.id) >= 3
                      ? null
                      : () => repo.addCard(deck, card, section),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.swap_vert),
            title: Text(inSide ? l.moveToMain : l.moveToSide),
            enabled: count > 0,
            onTap: () => repo.moveCard(
              deck,
              card,
              section,
              inSide ? sectionFor(card) : DeckSection.side,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: Text(l.viewCard),
            onTap: () {
              Navigator.pop(context);
              openCard(context, card);
            },
          ),
        ],
      ),
    );
  }
}

class _TestHand extends StatefulWidget {
  const _TestHand(this.deck);
  final Deck deck;

  @override
  State<_TestHand> createState() => _TestHandState();
}

class _TestHandState extends State<_TestHand> {
  late List<int> _hand = _draw();

  List<int> _draw() => drawHand(widget.deck.main, 5);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cards = context.read<CardRepository>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.testHand, style: context.text.titleMedium),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final (i, id) in _hand.indexed)
                  if (cards.byId(id) case final card?)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: GestureDetector(
                          onTap: () => openCard(context, card),
                          child: CardImage(card, key: ValueKey((i, id))),
                        ),
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => setState(() => _hand = _draw()),
              icon: const Icon(Icons.refresh),
              label: Text(l.drawAgain),
            ),
          ],
        ),
      ),
    );
  }
}
