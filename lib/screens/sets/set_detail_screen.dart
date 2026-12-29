import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/code_repository.dart';
import '../../logic/rarities.dart';
import '../../logic/set_catalog.dart';
import '../../models/card.dart';
import '../../models/game_format.dart';
import '../../widgets/card_image.dart';
import '../../widgets/card_tile.dart';
import '../../widgets/common.dart';
import '../../widgets/set_image.dart';
import '../cards/card_detail_screen.dart';

void openSet(BuildContext context, CardSet set) {
  FocusManager.instance.primaryFocus?.unfocus();
  Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => SetDetailScreen(set)),
  );
}

enum _Show { all, fresh, reprints }

/// A card of the set, or with only a number one that nobody has seen yet.
typedef _Cell = ({String number, SetEntry? entry, YgoCard? card, bool? isNew});

typedef _Group = ({String title, List<_Cell> cells});

/// The cards of a set, by kind of print or by number.
class SetDetailScreen extends StatefulWidget {
  const SetDetailScreen(this.set, {super.key});
  final CardSet set;

  @override
  State<SetDetailScreen> createState() => _SetDetailScreenState();
}

class _SetDetailScreenState extends State<SetDetailScreen> {
  _Show _show = _Show.all;
  bool _grid = true;

  /// null until picked: then it depends on what is known about the set.
  bool? _byNumber;

  Object? _revision;
  late CardSet _set = widget.set;
  List<_Cell> _cells = const [];
  SetProgress? _progress;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final codes = context.read<CodeRepository>();
    try {
      await codes.refreshSet(widget.set);
    } catch (e) {
      debugPrint('Set ${widget.set.code}: $e');
    }
  }

  void _read(CodeRepository codes) {
    final cards = context.read<CardRepository>();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    _set = codes.current(_set);
    final entries = codes.entries(_set);
    _progress = isIncomplete(_set, cards.byId, today)
        ? progressOf(entries)
        : null;
    _cells = [
      for (final entry in entries)
        if (cards.byId(entry.cardId) case final card?)
          (
            number: entry.number,
            entry: entry,
            card: card,
            isNew: isNewIn(_set, card),
          ),
    ];
  }

  List<_Group> _groups(List<_Cell> cells, {required bool byNumber}) {
    final l = context.l10n;
    if (!byNumber) {
      final found = <String, List<_Cell>>{};
      for (final cell in cells) {
        for (final rarity in cell.entry!.rarities) {
          (found[rarity] ??= []).add(cell);
        }
      }
      final plain = cells.where((c) => c.entry!.rarities.isEmpty).toList();
      return [
        for (final rarity in found.keys.toList()..sort(compareRarities))
          (title: rarity, cells: found[rarity]!),
        if (plain.isNotEmpty) (title: l.rarityUnknown, cells: plain),
      ];
    }
    final parts = <String, List<_Cell>>{};
    for (final cell in cells) {
      (parts[cell.entry!.part] ??= []).add(cell);
    }
    if (_progress != null && _show == _Show.all) {
      final main = parts[''] ??= [];
      final width = main.isEmpty ? 3 : main.first.number.length;
      for (final number in missingNumbers([
        for (final cell in main) cell.entry!,
      ])) {
        main.add((
          number: '$number'.padLeft(width, '0'),
          entry: null,
          card: null,
          isNew: null,
        ));
      }
      main.sort((a, b) => a.number.compareTo(b.number));
    }
    return [
      for (final part in parts.keys.toList()..sort())
        (
          title: part == unnumbered
              ? l.numberUnknown
              : parts.length == 1
              ? l.allNumbers
              : part.isEmpty
              ? l.mainPart
              : l.partOf(part),
          cells: parts[part]!,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final codes = context.watch<CodeRepository>();
    if (!identical(codes.revision, _revision)) {
      _revision = codes.revision;
      _read(codes);
    }
    final fresh = _cells.where((c) => c.isNew == true).length;
    final reprints = _cells.where((c) => c.isNew == false).length;
    final plain = _cells.where((c) => c.entry!.rarities.isEmpty).length;
    final noRarities = plain == _cells.length;
    final byNumber = noRarities || (_byNumber ?? _progress != null);
    final cells = switch (_show) {
      _Show.all => _cells,
      _Show.fresh => _cells.where((c) => c.isNew == true).toList(),
      _Show.reprints => _cells.where((c) => c.isNew == false).toList(),
    };
    final notes = [
      if (_progress != null && byNumber) l.setEstimate,
      if (noRarities && _cells.isNotEmpty) l.noRarities,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_set.title, maxLines: 2, style: context.text.titleMedium),
        actions: [
          IconButton(
            tooltip: _grid ? l.viewList : l.viewGrid,
            icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _grid = !_grid),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, size) => Scrollbar(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  set: _set,
                  fresh: fresh,
                  reprints: reprints,
                  progress: _progress,
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.list(
                  children: [
                    if (fresh > 0 && reprints > 0)
                      _Switch<_Show>(
                        selected: _show,
                        options: {
                          _Show.all: l.all,
                          _Show.fresh: l.newInSet,
                          _Show.reprints: l.reprint,
                        },
                        onChanged: (show) => setState(() => _show = show),
                      ),
                    if (!noRarities)
                      _Switch<bool>(
                        selected: byNumber,
                        options: {false: l.byRarity, true: l.byNumber},
                        onChanged: (on) => setState(() => _byNumber = on),
                      ),
                    for (final note in notes)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          note,
                          style: context.text.bodySmall?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final group in _groups(cells, byNumber: byNumber)) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: Semantics(
                      header: true,
                      child: Text(
                        '${group.title} · ${group.cells.where((c) => c.card != null).length}',
                        style: context.text.titleSmall?.copyWith(
                          color: context.colors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                _grid
                    ? _gridOf(context, group.cells, size.maxWidth, byNumber)
                    : _listOf(context, group.cells, byNumber),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gridOf(
    BuildContext context,
    List<_Cell> cells,
    double width,
    bool byNumber,
  ) {
    const gap = 8.0;
    final columns = ((width - 32 + gap) / (96 + gap)).floor().clamp(3, 8);
    final cell = (width - 32 - gap * (columns - 1)) / columns;
    final line = MediaQuery.textScalerOf(context).scale(16);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: 12,
          crossAxisSpacing: gap,
          mainAxisExtent:
              cell / cardAspectRatio + 4 + line * (byNumber ? 2 : 1),
        ),
        itemCount: cells.length,
        itemBuilder: (context, i) =>
            _GridCell(cells[i], showRarities: byNumber, region: _set.region),
      ),
    );
  }

  Widget _listOf(BuildContext context, List<_Cell> cells, bool byNumber) =>
      SliverList.builder(
        itemCount: cells.length,
        itemBuilder: (context, i) {
          final (:number, :entry, :card, :isNew) = cells[i];
          if (card == null) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                '$number · ${context.l10n.notRevealed}',
                style: context.text.bodyMedium?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            );
          }
          return CardTile(
            card: card,
            format: _set.region,
            code: [
              number,
              if (byNumber && entry!.rarities.isNotEmpty)
                entry.rarities.map(rarityLetters).toSet().join(' '),
            ].join(' · '),
            trailing: isNew == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _NewLabel(isNew),
                  ),
            onTap: () => openCard(context, card),
          );
        },
      );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.set,
    required this.fresh,
    required this.reprints,
    required this.progress,
  });
  final CardSet set;
  final int fresh;
  final int reprints;
  final SetProgress? progress;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final muted = context.text.bodyMedium?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 88, height: 124, child: SetImage(set)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    RegionBadge(set.region),
                    Text(set.code, style: context.text.titleSmall),
                  ],
                ),
                const SizedBox(height: 8),
                Text(set.title, style: context.text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  set.date == null
                      ? l.setsUndated
                      : releaseText(context, set.date),
                  style: muted,
                ),
                Text(switch (progress) {
                  (:final known, :final total) => l.setProgress(known, total),
                  null => l.resultCount(set.cards.length),
                }, style: muted),
                if (fresh + reprints > 0)
                  Text(
                    l.newAndReprints(fresh, set.region.label, reprints),
                    style: muted,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Switch<T> extends StatelessWidget {
  const _Switch({
    required this.selected,
    required this.options,
    required this.onChanged,
  });
  final T selected;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    showSelectedIcon: false,
    style: const ButtonStyle(visualDensity: VisualDensity.compact),
    segments: [
      for (final MapEntry(:key, :value) in options.entries)
        ButtonSegment(value: key, label: Text(value)),
    ],
    selected: {selected},
    onSelectionChanged: (s) => onChanged(s.first),
  );
}

class _NewLabel extends StatelessWidget {
  const _NewLabel(this.isNew);
  final bool isNew;

  @override
  Widget build(BuildContext context) => isNew
      ? TagLabel(
          context.l10n.newInSet,
          color: context.colors.primaryContainer,
          onColor: context.colors.onPrimaryContainer,
        )
      : TagLabel(
          context.l10n.reprint,
          color: context.colors.surfaceContainerHighest,
          onColor: context.colors.onSurfaceVariant,
        );
}

class _GridCell extends StatelessWidget {
  const _GridCell(
    this.cell, {
    required this.showRarities,
    required this.region,
  });
  final _Cell cell;
  final bool showRarities;
  final GameFormat region;

  @override
  Widget build(BuildContext context) {
    final (:number, :entry, :card, :isNew) = cell;
    final caption = context.text.labelSmall;
    if (card == null) {
      return Semantics(
        label: '$number, ${context.l10n.notRevealed}',
        excludeSemantics: true,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: cardAspectRatio,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.colors.surfaceContainer,
                  border: Border.all(color: context.colors.outlineVariant),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '?',
                  textScaler: TextScaler.noScaling,
                  style: context.text.headlineMedium?.copyWith(
                    color: context.colors.outline,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(number, maxLines: 1, style: caption),
          ],
        ),
      );
    }
    final ban = card.ban(region);
    return Semantics(
      button: true,
      label: '$number, ${card.name}',
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => openCard(context, card),
        child: ExcludeSemantics(
          child: Column(
            children: [
              Stack(
                children: [
                  CardImage(card),
                  if (isNew != null)
                    Positioned(left: 2, bottom: 2, child: _NewLabel(isNew)),
                  if (ban != BanStatus.unlimited)
                    Positioned(top: 2, right: 2, child: BanBadge(ban)),
                ],
              ),
              const SizedBox(height: 4),
              Text(number, maxLines: 1, style: caption),
              if (showRarities && entry!.rarities.isNotEmpty)
                Text(
                  entry.rarities.map(rarityLetters).toSet().join(' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: caption?.copyWith(color: context.colors.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
