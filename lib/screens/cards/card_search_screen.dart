import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/code_repository.dart';
import '../../data/deck_repository.dart';
import '../../data/settings.dart';
import '../../logic/card_search.dart';
import '../../models/card.dart';
import '../../models/deck.dart';
import '../../models/game_format.dart';
import '../../widgets/card_tile.dart';
import '../../widgets/common.dart';
import '../../widgets/search_field.dart';
import '../../widgets/two_pane.dart';
import '../../widgets/update_check.dart';
import 'card_detail_screen.dart';
import 'filter_screen.dart';

/// Card search. With [deck] set, each result can be added to that deck.
class CardSearchScreen extends StatefulWidget {
  const CardSearchScreen({super.key, this.deck});
  final Deck? deck;

  @override
  State<CardSearchScreen> createState() => _CardSearchScreenState();
}

class _CardSearchScreenState extends State<CardSearchScreen> {
  final _query = TextEditingController();
  final _queryFocus = FocusNode();
  final _scroll = ScrollController();
  Timer? _debounce;
  CardFilter _filter = const CardFilter();
  bool _toSide = false;

  /// null follows [defaultSort].
  CardSort? _sort;

  /// Whether to read the text as a set code. null leaves it to the app.
  bool? _pickedCode;

  List<YgoCard>? _source;
  GameFormat? _format;
  Object? _codesRevision;
  SearchResults _found = const SearchResults([]);

  /// How many cards there are when the text is read the other way.
  int _others = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _queryFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  SearchResults _run({
    Map<int, String>? codes,
    CardFilter? filter,
    bool fuzzy = true,
  }) => searchCards(
    _source!,
    _query.text,
    filter: filter ?? _filter,
    deckOnly: widget.deck != null,
    sort: _sort,
    format: _format!,
    codes: codes,
    fuzzy: fuzzy,
  );

  /// Names and set codes share one box. Text that looks like a code, or that
  /// is in no name, is read as a code if there is one that starts with it.
  void _search() {
    final text = _query.text.trim();
    _others = 0;
    final codes = text.length < 2
        ? const <int, String>{}
        : context.read<CodeRepository>().search(text);
    if (codes.isEmpty) {
      _found = _run();
      return;
    }
    final byCode = _run(codes: codes);
    final byName = _run(fuzzy: byCode.cards.isEmpty);
    final useCode =
        byCode.cards.isNotEmpty &&
        (byName.cards.isEmpty || (_pickedCode ?? looksLikeCode(text)));
    _found = useCode ? byCode : byName;
    if (!byName.approximate) {
      _others = (useCode ? byName : byCode).cards.length;
    }
  }

  void _refresh() {
    _debounce?.cancel();
    setState(_search);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _onQueryChanged(String text) {
    if (text.isEmpty) _pickedCode = null;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _refresh);
  }

  void _setFilter(CardFilter filter) {
    _filter = filter;
    _refresh();
  }

  Future<void> _openFilter() async {
    FocusManager.instance.primaryFocus?.unfocus();
    // The text may have changed a moment ago.
    if (_debounce?.isActive ?? false) _refresh();
    final format = widget.deck?.format ?? context.read<Settings>().format;
    final unfiltered = _run(
      codes: _found.codes,
      filter: const CardFilter(),
    ).cards;
    final screen = FilterScreen(
      initial: _filter,
      format: format,
      count: (filter) => unfiltered.where(filter.matches).length,
    );
    final CardFilter? result;
    if (MediaQuery.sizeOf(context).width >= TwoPane.minWidth) {
      result = await showDialog<CardFilter>(
        context: context,
        builder: (_) => Align(
          alignment: AlignmentDirectional.centerEnd,
          child: SizedBox(width: 440, child: screen),
        ),
      );
    } else {
      result = await Navigator.push<CardFilter>(
        context,
        MaterialPageRoute(builder: (_) => screen),
      );
    }
    if (result != null && mounted) _setFilter(result);
  }

  /// What the filter is set to, each with a way to drop just that.
  List<(String, FilterPart)> _activeFilters() {
    final l = context.l10n;
    final f = _filter;
    String range(String name, IntRange r) => r.min == r.max
        ? '$name ${r.min}'
        : r.max == null
        ? '$name ≥ ${r.min}'
        : r.min == null
        ? '$name ≤ ${r.max}'
        : '$name ${r.min}–${r.max}';
    String some(Set<String> values) => values.length > 2
        ? '${values.take(2).join(', ')} +${values.length - 2}'
        : values.join(', ');
    return [
      if (f.frames.isNotEmpty)
        (
          some({
            for (final frame in f.frames)
              frame[0].toUpperCase() + frame.substring(1),
          }),
          FilterPart.frames,
        ),
      if (f.spellTrapTypes.isNotEmpty)
        (some(f.spellTrapTypes), FilterPart.spellTrapTypes),
      if (f.attributes.isNotEmpty) (some(f.attributes), FilterPart.attributes),
      if (!f.level.isEmpty) (range('Level', f.level), FilterPart.level),
      if (!f.atk.isEmpty) (range('ATK', f.atk), FilterPart.atk),
      if (!f.def.isEmpty) (range('DEF', f.def), FilterPart.def),
      if (f.abilities.isNotEmpty) (some(f.abilities), FilterPart.abilities),
      if (f.races.isNotEmpty) (some(f.races), FilterPart.races),
      if (f.archetype != null) (f.archetype!, FilterPart.archetype),
      if (f.banStatus != null)
        (
          '${f.format.label}: ${banLabel(l, f.banStatus!)}',
          FilterPart.banStatus,
        ),
      if (f.releasedOnly)
        (l.releasedOnly(f.format.label), FilterPart.releasedOnly),
    ];
  }

  Widget _chips() {
    final l = context.l10n;
    final active = _activeFilters();
    return ChipRow(
      children: [
        // What is on comes first, where it can be seen on small phones.
        for (final (label, part) in active)
          InputChip(
            label: Text(label),
            selected: true,
            showCheckmark: false,
            deleteButtonTooltipMessage: l.clear,
            onPressed: _openFilter,
            onDeleted: () => _setFilter(_filter.without({part})),
          ),
        if (active.length > 1)
          ActionChip(
            label: Text(l.clearFilters),
            onPressed: () => _setFilter(const CardFilter()),
          ),
        for (final (kind, label) in [
          (CardKind.monster, l.monster),
          (CardKind.spell, l.spell),
          (CardKind.trap, l.trap),
        ])
          ChoiceChip(
            label: Text(label),
            showCheckmark: false,
            selected: _filter.kind == kind,
            // A second tap goes back to every kind.
            onSelected: (on) => _setFilter(_filter.withKind(on ? kind : null)),
          ),
      ],
    );
  }

  Widget _sortButton(CardSort current, CardSort automatic) {
    final l = context.l10n;
    String label(CardSort sort) => switch (sort) {
      CardSort.newest => l.sortNewest,
      CardSort.released => l.sortReleased,
      CardSort.relevance => l.sortRelevance,
      CardSort.name => l.sortName,
      CardSort.atk => 'ATK',
      CardSort.def => 'DEF',
      CardSort.level => l.sortLevel,
    };
    return PopupMenuButton<CardSort>(
      tooltip: l.sortBy,
      initialValue: current,
      onSelected: (sort) {
        // Picking what is automatic anyway goes back to automatic.
        _sort = sort == automatic ? null : sort;
        _refresh();
      },
      itemBuilder: (_) => [
        for (final sort in CardSort.values)
          PopupMenuItem(value: sort, child: Text(label(sort))),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sort, size: 20, color: context.colors.primary),
            // The deck version of this row has no room for the name.
            if (widget.deck == null) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label(current),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelLarge?.copyWith(
                    color: context.colors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// How many cards there are, their order, and how they are shown.
  Widget _summary(CardSort sort, CardSort automatic, bool grid) {
    final l = context.l10n;
    final count = Text(
      l.resultCount(_found.cards.length),
      style: context.text.labelLarge?.copyWith(
        color: context.colors.onSurfaceVariant,
      ),
    );
    if (widget.deck == null) {
      return Row(
        children: [
          count,
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _sortButton(sort, automatic),
            ),
          ),
          IconButton(
            tooltip: grid ? l.viewList : l.viewGrid,
            icon: Icon(grid ? Icons.view_list : Icons.grid_view),
            onPressed: () => context.read<Settings>().cardGrid = !grid,
          ),
        ],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [count, _sortButton(sort, automatic)],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(value: false, label: Text(l.addToMain)),
                ButtonSegment(value: true, label: Text(l.addToSide)),
              ],
              selected: {_toSide},
              onSelectionChanged: (s) => setState(() => _toSide = s.first),
            ),
          ),
        ],
      ),
    );
  }

  /// Offers the cards found when the text is read the other way.
  Widget _otherReading() {
    final l = context.l10n;
    final text = _query.text.trim();
    final byCode = _found.codes != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: context.colors.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            _pickedCode = !byCode;
            _refresh();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              spacing: 12,
              children: [
                Icon(byCode ? Icons.title : Icons.tag, size: 20),
                Expanded(
                  child: Text(
                    byCode
                        ? l.nameMatches(_others, text)
                        : l.codeMatches(_others, text),
                    style: TextStyle(
                      color: context.colors.onSecondaryContainer,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(CardSort sort, bool grid) {
    final results = _found.cards;
    final deck = widget.deck;
    final codes = context.read<CodeRepository>();
    if (results.isEmpty) {
      return EmptyMessage(
        context.l10n.noResults,
        icon: Icons.search_off,
        action: _filter.activeCount == 0
            ? null
            : FilledButton.tonal(
                onPressed: () => _setFilter(const CardFilter()),
                child: Text(context.l10n.clearFilters),
              ),
      );
    }
    void show(YgoCard card) => openCard(context, card);
    return Scrollbar(
      controller: _scroll,
      interactive: true,
      child: RefreshIndicator(
        onRefresh: () => checkForCards(context),
        child: grid
            ? GridView.builder(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                gridDelegate: cardGridDelegate,
                itemCount: results.length,
                itemBuilder: (context, i) => CardGridTile(
                  key: ValueKey(results[i].id),
                  card: results[i],
                  format: _format!,
                  selected: isOpenBeside(context, results[i].id),
                  onTap: () => show(results[i]),
                ),
              )
            : ListView.builder(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemExtent:
                    80 *
                    MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6),
                itemCount: results.length,
                itemBuilder: (context, i) => CardTile(
                  key: ValueKey(results[i].id),
                  card: results[i],
                  code: switch (_found.codes?[results[i].id]) {
                    final key? => codes.printed(results[i], key),
                    null => null,
                  },
                  format: _format!,
                  selected: isOpenBeside(context, results[i].id),
                  // Beside the deck buttons, the full name matters more.
                  showDate:
                      deck == null &&
                      const {CardSort.newest, CardSort.released}.contains(sort),
                  onTap: () => show(results[i]),
                  trailing: deck == null
                      ? null
                      : _AddControls(
                          deck: deck,
                          card: results[i],
                          toSide: _toSide,
                        ),
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cards = context.select<CardRepository, List<YgoCard>>((r) => r.cards);
    final deck = widget.deck;
    if (deck != null) context.watch<DeckRepository>();
    final settings = context.watch<Settings>();
    final format = deck?.format ?? settings.format;
    final codes = context.watch<CodeRepository>();
    if (!identical(cards, _source) ||
        format != _format ||
        !identical(codes.revision, _codesRevision)) {
      _source = cards;
      _format = format;
      _codesRevision = codes.revision;
      _search();
    }
    final automatic = defaultSort(_query.text);
    final sort = _sort ?? automatic;
    final active = _filter.activeCount;
    // The buttons that add to a deck need the rows.
    final grid = deck == null && settings.cardGrid;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: SearchField.toolbarHeight,
        titleSpacing: deck == null ? 16 : 0,
        scrolledUnderElevation: 0,
        title: SearchField(
          controller: _query,
          focusNode: _queryFocus,
          hint: l.searchHint,
          onChanged: _onQueryChanged,
          onCleared: () {
            _pickedCode = null;
            _queryFocus.requestFocus();
            _refresh();
          },
          trailing: IconButton(
            tooltip: l.filters,
            onPressed: _openFilter,
            icon: Badge(
              isLabelVisible: active > 0,
              label: Text('$active'),
              child: const Icon(Icons.tune),
            ),
          ),
        ),
        actions: [if (deck != null) const SizedBox(width: 16)],
      ),
      body: Column(
        children: [
          _chips(),
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 4),
            child: _summary(sort, automatic, grid),
          ),
          if (_others > 0) _otherReading(),
          if (_found.approximate)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: Text(
                  l.closeMatches(_query.text.trim()),
                  style: context.text.bodyMedium,
                ),
              ),
            ),
          Expanded(child: _results(sort, grid)),
        ],
      ),
    );
  }
}

class _AddControls extends StatelessWidget {
  const _AddControls({
    required this.deck,
    required this.card,
    required this.toSide,
  });
  final Deck deck;
  final YgoCard card;
  final bool toSide;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<DeckRepository>();
    final section = sectionFor(card, side: toSide);
    final inSection = deck.section(section).where((id) => id == card.id).length;
    // Taps on a disabled button must not reach the row and open the card.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.l10n.delete,
            icon: const Icon(Icons.remove),
            onPressed: inSection == 0
                ? null
                : () => repo.removeCard(deck, card, section),
          ),
          SizedBox(
            width: 20,
            child: Text(
              '$inSection',
              textAlign: TextAlign.center,
              style: context.text.titleMedium,
            ),
          ),
          IconButton(
            tooltip: context.l10n.addToDeck,
            icon: const Icon(Icons.add),
            onPressed: deck.count(card.id) >= 3
                ? null
                : () => repo.addCard(deck, card, section),
          ),
        ],
      ),
    );
  }
}
