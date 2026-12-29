import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/deck_repository.dart';
import '../../data/image_store.dart';
import '../../data/settings.dart';
import '../../models/card.dart';
import '../../models/game_format.dart';
import '../../widgets/card_image.dart';
import '../../widgets/common.dart';
import '../../widgets/two_pane.dart';
import 'codes_tab.dart';
import 'rulings_tab.dart';

void openCard(BuildContext context, YgoCard card) =>
    openPage(context, CardDetailScreen(card), item: card.id);

class CardDetailScreen extends StatelessWidget {
  const CardDetailScreen(this.card, {super.key});
  final YgoCard card;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(card.name, maxLines: 2, style: context.text.titleMedium),
          actions: [
            IconButton(
              tooltip: l.copyText,
              icon: const Icon(Icons.copy),
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(text: '${card.name}\n${card.desc}'),
                );
                context.toast(l.copied);
              },
            ),
            if (card.canBeInDeck)
              IconButton(
                tooltip: l.addToDeck,
                icon: const Icon(Icons.library_add_outlined),
                onPressed: () => _addToDeck(context),
              ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l.cardInfo),
              Tab(text: l.codes),
              Tab(text: l.rulings),
            ],
          ),
        ),
        body: TabBarView(
          children: [_InfoTab(card), CodesTab(card), RulingsTab(card)],
        ),
      ),
    );
  }

  Future<void> _addToDeck(BuildContext context) async {
    final repo = context.read<DeckRepository>();
    final l = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.6,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(l.newDeck),
                onTap: () async {
                  Navigator.pop(sheet);
                  final name = await askText(context, title: l.newDeck);
                  if (name == null || !context.mounted) return;
                  final format = context.read<Settings>().format;
                  final deck = await repo.create(name, format);
                  repo.addCard(deck, card, sectionFor(card));
                  if (context.mounted) context.toast(l.addedToDeck(name));
                },
              ),
              for (final deck in repo.decks)
                ListTile(
                  leading: const Icon(Icons.style_outlined),
                  title: Text(deck.name),
                  trailing: Text('${deck.count(card.id)}/3'),
                  onTap: () {
                    Navigator.pop(sheet);
                    final added = repo.addCard(deck, card, sectionFor(card));
                    context.toast(
                      added
                          ? l.addedToDeck(deck.name)
                          : l.alreadyThree(deck.name),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoTab extends StatelessWidget {
  const _InfoTab(this.card);
  final YgoCard card;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final facts = <(String, String)>[
      if (card.kind == CardKind.monster) ...[
        if (card.attribute != null) (l.attribute, card.attribute!),
        if ((card.race ?? '').isNotEmpty) (l.monsterRace, card.race!),
        if (card.isLink)
          ('Link', '${card.link}')
        else if (card.level != null)
          (card.isXyz ? 'Rank' : 'Level', '${card.level}'),
        if (card.scale != null) ('Pendulum Scale', '${card.scale}'),
        ('ATK', statText(card.atk)),
        if (!card.isLink) ('DEF', statText(card.def)),
      ],
      if (card.archetype != null) (l.archetype, card.archetype!),
      if (!card.early) (l.passcode, '${card.id}'.padLeft(8, '0')),
    ];

    return LayoutBuilder(
      builder: (context, size) => ListView(
        padding: EdgeInsets.symmetric(
          horizontal: 16 + sideInset(size.maxWidth),
          vertical: 16,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: size.maxWidth < 600 ? 132 : 200,
                child: GestureDetector(
                  onTap: () => _zoom(context),
                  child: CardImage(card),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(card.type, style: context.text.titleSmall),
                    const SizedBox(height: 8),
                    for (final (label, value) in facts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$label  ',
                                style: TextStyle(
                                  color: context.colors.onSurfaceVariant,
                                ),
                              ),
                              TextSpan(
                                text: value,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              for (final format in GameFormat.values)
                Expanded(child: _FormatStatus(card, format)),
            ],
          ),
          if (card.isLink) ...[
            const SizedBox(height: 16),
            LinkArrows(card.linkMarkers),
          ],
          const Divider(height: 32),
          if (card.early)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: context.colors.primary),
                  const SizedBox(width: 12),
                  Expanded(child: Text(l.earlyCard)),
                ],
              ),
            ),
          SelectableText(
            card.early && card.desc.isEmpty ? l.effectUnknown : card.desc,
            style: context.text.bodyLarge?.copyWith(height: 1.45),
          ),
          if (card.treatedAs != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                l.treatedAs(card.treatedAs!),
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _zoom(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => GestureDetector(
      onTap: () => Navigator.pop(context),
      child: InteractiveViewer(
        maxScale: 4,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: CardImage(card, size: CardImageSize.full),
          ),
        ),
      ),
    ),
  );
}

class _FormatStatus extends StatelessWidget {
  const _FormatStatus(this.card, this.format);
  final YgoCard card;
  final GameFormat format;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final released = card.isReleasedIn(format);
    final date = card.dateIn(format);
    final next = card.nextBanAe;
    final nextFrom = context.read<CardRepository>().sets.aeNext?.date;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          format.label,
          style: context.text.labelMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            if (released && card.ban(format) != BanStatus.unlimited)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ExcludeSemantics(child: BanBadge(card.ban(format))),
              ),
            Flexible(
              child: Text(
                released ? banLabel(l, card.ban(format)) : l.notReleased,
              ),
            ),
          ],
        ),
        if (released && (date != null || card.early))
          Text(
            releaseText(context, date),
            style: context.text.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        if (format == GameFormat.ae &&
            next != null &&
            nextFrom != null &&
            next != card.banAe)
          Text(
            l.banNext(dateText(context, nextFrom), banLabel(l, next)),
            style: context.text.bodySmall?.copyWith(
              color: context.colors.primary,
            ),
          ),
      ],
    );
  }
}

/// The eight Link Arrows around the card, lit where the card points.
class LinkArrows extends StatelessWidget {
  const LinkArrows(this.markers, {super.key});
  final List<String> markers;

  static const _grid = [
    ('Top-Left', Icons.north_west),
    ('Top', Icons.north),
    ('Top-Right', Icons.north_east),
    ('Left', Icons.west),
    null,
    ('Right', Icons.east),
    ('Bottom-Left', Icons.south_west),
    ('Bottom', Icons.south),
    ('Bottom-Right', Icons.south_east),
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Link Arrows: ${markers.join(', ')}',
    child: SizedBox(
      width: 96,
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 96,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final cell in _grid)
                if (cell == null)
                  const SizedBox()
                else
                  Icon(
                    cell.$2,
                    size: 24,
                    color: markers.contains(cell.$1)
                        ? const Color(0xFFE53935)
                        : context.colors.outlineVariant,
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}
