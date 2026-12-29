import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/code_repository.dart';
import '../../logic/set_catalog.dart';
import '../../logic/set_search.dart';
import '../../models/game_format.dart';
import '../../widgets/common.dart';
import '../../widgets/set_image.dart';
import '../../widgets/update_check.dart';
import 'set_detail_screen.dart';

/// Every product, those still to come first.
class SetListScreen extends StatefulWidget {
  const SetListScreen({super.key});

  @override
  State<SetListScreen> createState() => _SetListScreenState();
}

class _SetListScreenState extends State<SetListScreen> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  /// null shows all regions.
  GameFormat? _region;

  /// Single promos and the like, of which there are over a thousand.
  bool _small = false;

  Object? _revision;
  bool _approximate = false;
  int _count = 0;

  /// Headings and the sets under them.
  List<Object> _rows = const [];

  /// Numbers seen so far and expected, for sets that are not complete yet.
  Map<String, SetProgress> _progress = const {};

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _search() {
    final l = context.l10n;
    final codes = context.read<CodeRepository>();
    final cards = context.read<CardRepository>();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final typed = _query.text.trim().isNotEmpty;
    final inRegion = [
      for (final set in codes.sets)
        if (_region == null || set.region == _region) set,
    ];
    final found = searchSets(inRegion, _query.text);
    // What was looked for is shown whatever its size.
    final sets = [
      for (final set in found.sets)
        if (typed || _small || set.cards.length > 2) set,
    ];
    _count = sets.length;
    _approximate = found.approximate;
    _progress = {
      for (final set in sets)
        if (isIncomplete(set, cards.byId, today))
          set.key: ?progressOf(codes.entries(set)),
    };
    if (typed) {
      _rows = sets;
      return;
    }
    final upcoming = sets.where((s) => s.isUpcoming(today)).toList();
    final undated = sets.where((s) => s.date == null);
    final released = sets.where((s) => s.date != null && !s.isUpcoming(today));
    _rows = [
      // The next release first.
      if (upcoming.isNotEmpty) ...[l.setsUpcoming, ...upcoming.reversed],
      if (undated.isNotEmpty) ...[l.setsUndated, ...undated],
      if (released.isNotEmpty) ...[l.setsReleased, ...released],
    ];
  }

  void _refresh() {
    _debounce?.cancel();
    setState(_search);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _revision = null; // The headings may be in another language now.
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final codes = context.watch<CodeRepository>();
    if (!identical(codes.revision, _revision)) {
      _search();
      _revision = codes.revision;
    }
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _query,
          onChanged: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 200), _refresh);
          },
          textInputAction: TextInputAction.search,
          autocorrect: false,
          enableSuggestions: false,
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            hintText: l.setSearchHint,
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
                        _refresh();
                      },
                    ),
            ),
          ),
        ),
      ),
      body: !codes.ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<GameFormat?>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: [
                        ButtonSegment(value: null, label: Text(l.all)),
                        for (final f in GameFormat.values)
                          ButtonSegment(value: f, label: Text(f.label)),
                      ],
                      selected: {_region},
                      onSelectionChanged: (s) {
                        _region = s.first;
                        _refresh();
                      },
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
                        Text(
                          l.setCount(_count),
                          style: context.text.labelLarge?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                        FilterChip(
                          label: Text(l.smallSets),
                          selected: _small,
                          visualDensity: VisualDensity.compact,
                          onSelected: (on) {
                            _small = on;
                            _refresh();
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                if (_approximate)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(l.closeSets(_query.text.trim())),
                    ),
                  ),
                Expanded(child: _list(context)),
              ],
            ),
    );
  }

  Widget _list(BuildContext context) {
    if (_rows.isEmpty) {
      return EmptyMessage(context.l10n.noSets, icon: Icons.search_off);
    }
    return Scrollbar(
      controller: _scroll,
      interactive: true,
      child: RefreshIndicator(
        onRefresh: () => checkForCards(context),
        child: ListView.builder(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: _rows.length,
          itemBuilder: (context, i) => switch (_rows[i]) {
            final CardSet set => _SetTile(
              key: ValueKey(set.key),
              set: set,
              progress: _progress[set.key],
            ),
            final heading => Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Semantics(
                header: true,
                child: Text(
                  '$heading',
                  style: context.text.titleSmall?.copyWith(
                    color: context.colors.primary,
                  ),
                ),
              ),
            ),
          },
        ),
      ),
    );
  }
}

class _SetTile extends StatelessWidget {
  const _SetTile({super.key, required this.set, required this.progress});
  final CardSet set;
  final SetProgress? progress;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final date = set.date;
    final muted = context.text.bodySmall?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    return InkWell(
      onTap: () => openSet(context, set),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            SizedBox(width: 56, height: 72, child: SetImage(set)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    set.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      set.code,
                      if (date != null) dateText(context, date),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                  Text(
                    switch (progress) {
                      (:final known, :final total) => l.setProgress(
                        known,
                        total,
                      ),
                      null => l.resultCount(set.cards.length),
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RegionBadge(set.region),
          ],
        ),
      ),
    );
  }
}
