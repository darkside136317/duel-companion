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

  List<YgoCard>? _source;
  GameFormat? _format;
  Object? _codesRevision;
  bool _byCode = false;
  SearchResults _found = const SearchResults([]);

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _queryFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _search() {
    _found = searchCards(
      _source!,
      _query.text,
      filter: _filter,
      deckOnly: widget.deck != null,
      sort: _sort,
      format: _format!,
      codes: _byCode
          ? context.read<CodeRepository>().search(_query.text)
          : null,
    );
  }

  void _setMode(bool byCode) {
    _byCode = byCode;
    _refresh();
  }

  void _refresh() {
    _debounce?.cancel();
    setState(_search);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _onQueryChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _refresh);
  }

  Future<void> _openFilter() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final format = widget.deck?.format ?? context.read<Settings>().format;
    final result = await Navigator.push<CardFilter>(
      context,
      MaterialPageRoute(
        builder: (_) => FilterScreen(initial: _filter, format: format),
      ),
    );
    if (result == null || !mounted) return;
    _filter = result;
    _refresh();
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

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cards = context.select<CardRepository, List<YgoCard>>((r) => r.cards);
    final deck = widget.deck;
    if (deck != null) context.watch<DeckRepository>();
    final format = deck?.format ?? context.watch<Settings>().format;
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
    final results = _found.cards;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: deck == null ? 16 : 0,
        title: TextField(
          controller: _query,
          focusNode: _queryFocus,
          onChanged: _onQueryChanged,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          textCapitalization: _byCode
              ? TextCapitalization.characters
              : TextCapitalization.none,
          // Stops Vietnamese keyboards from turning "decode" into "đecoe".
          enableSuggestions: false,
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            hintText: _byCode ? l.codeHint : l.searchHint,
            border: InputBorder.none,
            isDense: false,
            suffixIcon: ListenableBuilder(
              listenable: _query,
              builder: (_, _) => _query.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: l.clear,
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _query.clear();
                        _queryFocus.requestFocus();
                        _refresh();
                      },
                    ),
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: l.filters,
            onPressed: _openFilter,
            icon: Badge(
              isLabelVisible: active > 0,
              label: Text('$active'),
              child: const Icon(Icons.tune),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(value: false, label: Text(l.searchByName)),
                  ButtonSegment(value: true, label: Text(l.searchByCode)),
                ],
                selected: {_byCode},
                onSelectionChanged: (s) => _setMode(s.first),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l.resultCount(results.length),
                        style: context.text.labelLarge?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      if (deck != null) _sortButton(sort, automatic),
                    ],
                  ),
                  if (deck == null) _sortButton(sort, automatic),
                  if (deck != null)
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: [
                        ButtonSegment(value: false, label: Text(l.addToMain)),
                        ButtonSegment(value: true, label: Text(l.addToSide)),
                      ],
                      selected: {_toSide},
                      onSelectionChanged: (s) =>
                          setState(() => _toSide = s.first),
                    ),
                ],
              ),
            ),
          ),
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
          Expanded(
            child: results.isEmpty
                ? EmptyMessage(
                    _byCode ? l.noCodeResults : l.noResults,
                    icon: Icons.search_off,
                  )
                : Scrollbar(
                    controller: _scroll,
                    interactive: true,
                    child: RefreshIndicator(
                      onRefresh: () => checkForCards(context),
                      child: ListView.builder(
                        controller: _scroll,
                        physics: const AlwaysScrollableScrollPhysics(),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemExtent:
                            80 *
                            MediaQuery.textScalerOf(
                              context,
                            ).scale(1).clamp(1, 1.6),
                        itemCount: results.length,
                        itemBuilder: (context, i) => CardTile(
                          key: ValueKey(results[i].id),
                          card: results[i],
                          code: switch (_found.codes?[results[i].id]) {
                            final key? => codes.printed(results[i], key),
                            null => null,
                          },
                          format: format,
                          // Beside the deck buttons, the full name matters more.
                          showDate:
                              deck == null &&
                              const {
                                CardSort.newest,
                                CardSort.released,
                              }.contains(sort),
                          onTap: () => openCard(context, results[i]),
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
                  ),
          ),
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
