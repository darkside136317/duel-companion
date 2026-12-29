import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/deck_repository.dart';
import '../../data/settings.dart';
import '../../logic/deck_validator.dart';
import '../../models/deck.dart';
import '../../widgets/card_image.dart';
import '../../widgets/common.dart';
import '../../widgets/two_pane.dart';
import 'deck_editor_screen.dart';
import 'deck_files.dart';

class DeckListScreen extends StatelessWidget {
  const DeckListScreen({super.key});

  void _open(BuildContext context, Deck deck) =>
      openPage(context, DeckEditorScreen(deck), item: deck.id);

  Future<void> _create(BuildContext context) async {
    final repo = context.read<DeckRepository>();
    final format = context.read<Settings>().format;
    final name = await askText(context, title: context.l10n.newDeck);
    if (name == null) return;
    final deck = await repo.create(name, format);
    if (context.mounted) _open(context, deck);
  }

  Future<void> _import(BuildContext context) async {
    final deck = await importDeck(context);
    if (deck != null && context.mounted) _open(context, deck);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final decks = context.watch<DeckRepository>().decks;
    final cards = context.watch<CardRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text(l.tabDecks),
        actions: [
          TextButton.icon(
            onPressed: () => _import(context),
            icon: const Icon(Icons.file_open_outlined),
            label: Text(l.importYdk),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _create(context),
        icon: const Icon(Icons.add),
        label: Text(l.newDeck),
      ),
      body: decks.isEmpty
          ? EmptyMessage(l.noDecks, icon: Icons.style_outlined)
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: decks.length,
              itemBuilder: (context, i) {
                final deck = decks[i];
                final legal = validateDeck(
                  deck,
                  cards.byId,
                  byName: cards.byName,
                ).isEmpty;
                return _DeckTile(
                  key: ValueKey(deck.id),
                  deck: deck,
                  legal: legal,
                  onTap: () => _open(context, deck),
                );
              },
            ),
    );
  }
}

class _DeckTile extends StatelessWidget {
  const _DeckTile({
    super.key,
    required this.deck,
    required this.legal,
    required this.onTap,
  });
  final Deck deck;
  final bool legal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cards = context.read<CardRepository>();
    // The first Extra Deck card says the most about a deck.
    final cover = [
      ...deck.extra,
      ...deck.main,
    ].map(cards.byId).nonNulls.firstOrNull;
    return Material(
      color: isOpenBeside(context, deck.id)
          ? context.colors.secondaryContainer
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            children: [
              SizedBox(
                width: 47,
                height: 68,
                child: cover != null
                    ? CardImage(cover, showName: false)
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Icon(
                          Icons.style,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      deck.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${deck.format.label} · Main ${deck.main.length} · '
                      'Extra ${deck.extra.length} · Side ${deck.side.length}',
                      style: context.text.bodySmall?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                legal ? Icons.check_circle : Icons.error_outline,
                size: 20,
                color: legal ? context.colors.primary : context.colors.error,
                semanticLabel: legal ? l.deckLegal(deck.format.label) : null,
              ),
              DeckMenu(deck),
            ],
          ),
        ),
      ),
    );
  }
}

class DeckMenu extends StatelessWidget {
  const DeckMenu(this.deck, {super.key, this.onDeleted});
  final Deck deck;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = context.read<DeckRepository>();
    return PopupMenuButton<Future<void> Function()>(
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: () async {
            final name = await askText(
              context,
              title: l.rename,
              initial: deck.name,
            );
            if (name == null) return;
            deck.name = name;
            await repo.save(deck);
          },
          child: Text(l.rename),
        ),
        PopupMenuItem(
          value: () => repo.duplicate(deck, l.copyOf(deck.name)),
          child: Text(l.duplicate),
        ),
        PopupMenuItem(
          value: () => shareDeck(context, deck),
          child: Text(l.shareYdk),
        ),
        PopupMenuItem(
          value: () => saveDeckFile(context, deck),
          child: Text(l.saveYdk),
        ),
        PopupMenuItem(
          value: () async {
            final sure = await confirm(
              context,
              title: l.deleteDeckTitle(deck.name),
              body: l.deleteDeckBody,
              action: l.delete,
            );
            if (!sure) return;
            onDeleted?.call();
            await repo.delete(deck);
          },
          child: Text(l.delete),
        ),
      ],
    );
  }
}
