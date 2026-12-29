import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/ruling_repository.dart';
import '../../models/card.dart';
import '../../models/ruling.dart';
import '../../widgets/common.dart';
import 'card_detail_screen.dart';

const _pageSize = 10;

class RulingsTab extends StatefulWidget {
  const RulingsTab(this.card, {super.key});
  final YgoCard card;

  @override
  State<RulingsTab> createState() => _RulingsTabState();
}

class _RulingsTabState extends State<RulingsTab>
    with AutomaticKeepAliveClientMixin {
  Future<CardRulings>? _rulings;
  int _shown = _pageSize;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final id = widget.card.konamiId;
    if (id != null) _rulings = context.read<RulingRepository>().card(id);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    if (widget.card.konamiId == null) {
      return EmptyMessage(l.noRulingId, icon: Icons.menu_book_outlined);
    }
    return FutureBuilder(
      future: _rulings,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return EmptyMessage(
            l.rulingsFailed,
            icon: Icons.cloud_off,
            action: OutlinedButton(
              onPressed: () => setState(_load),
              child: Text(l.retry),
            ),
          );
        }
        final rulings = snapshot.data!;
        if (rulings.isEmpty) {
          return EmptyMessage(l.noRulings, icon: Icons.menu_book_outlined);
        }
        final ids = rulings.qaIds.take(_shown).toList();
        final left = rulings.qaIds.length - ids.length;
        return LayoutBuilder(
          builder: (context, size) => CustomScrollView(
            slivers: [
              for (final sliver in [
                SliverList.list(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Text(
                        l.rulingSource,
                        style: context.text.bodySmall?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (rulings.faq.isNotEmpty) _Heading(l.cardNotes),
                    for (final group in rulings.faq)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final line in group)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: RulingBody(
                                  line.text,
                                  japanese: line.isJapanese,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (rulings.qaIds.isNotEmpty)
                      _Heading(l.qaTitle(rulings.qaIds.length)),
                  ],
                ),
                SliverList.builder(
                  itemCount: ids.length,
                  itemBuilder: (_, i) => _QaTile(ids[i], key: ValueKey(ids[i])),
                ),
                if (left > 0)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: OutlinedButton(
                        onPressed: () => setState(() => _shown += _pageSize),
                        child: Text(l.showMore(left)),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ])
                SliverPadding(
                  padding: EdgeInsets.symmetric(
                    horizontal: sideInset(size.maxWidth),
                  ),
                  sliver: sliver,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: Text(text, style: context.text.titleMedium),
  );
}

class _QaTile extends StatefulWidget {
  const _QaTile(this.id, {super.key});
  final int id;

  @override
  State<_QaTile> createState() => _QaTileState();
}

class _QaTileState extends State<_QaTile> with AutomaticKeepAliveClientMixin {
  late Future<QaEntry> _entry = _fetch();

  Future<QaEntry> _fetch() => context.read<RulingRepository>().qa(widget.id);

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    return FutureBuilder(
      future: _entry,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: LinearProgressIndicator(),
          );
        }
        final qa = snapshot.data;
        if (qa == null) {
          return ListTile(
            leading: const Icon(Icons.cloud_off),
            title: Text(l.qaFailed),
            trailing: TextButton(
              onPressed: () => setState(() {
                _entry = _fetch();
              }),
              child: Text(l.retry),
            ),
          );
        }
        final label = context.text.labelLarge?.copyWith(
          color: context.colors.primary,
        );
        return ExpansionTile(
          title: Text(
            plainRuling(context, qa.title.isEmpty ? qa.question : qa.title),
            style: context.text.bodyLarge,
          ),
          subtitle: Text(
            [
              if (qa.date != null) qa.date!,
              if (qa.isJapanese) l.japaneseOnly,
            ].join(' · '),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          expandedAlignment: Alignment.centerLeft,
          children: [
            Text(l.question, style: label),
            const SizedBox(height: 4),
            RulingBody(qa.question),
            const SizedBox(height: 16),
            Text(l.answer, style: label),
            const SizedBox(height: 4),
            RulingBody(qa.answer),
          ],
        );
      },
    );
  }
}

String _cardName(CardRepository repo, int konamiId) =>
    repo.byKonamiId(konamiId)?.name ?? '#$konamiId';

/// Ruling text with `<<id>>` replaced by card names, for titles.
String plainRuling(BuildContext context, String text) {
  final repo = context.read<CardRepository>();
  return splitCardReferences(
    text,
  ).map((p) => p is int ? _cardName(repo, p) : p as String).join();
}

/// Ruling text where card names open that card.
class RulingBody extends StatefulWidget {
  const RulingBody(this.text, {super.key, this.japanese = false});
  final String text;
  final bool japanese;

  @override
  State<RulingBody> createState() => _RulingBodyState();
}

class _RulingBodyState extends State<RulingBody> {
  final _taps = <TapGestureRecognizer>[];
  late List<Object> _parts;

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(RulingBody old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _parse();
  }

  void _parse() {
    _disposeTaps();
    final repo = context.read<CardRepository>();
    _parts = splitCardReferences(widget.text);
    for (final id in _parts.whereType<int>()) {
      _taps.add(
        TapGestureRecognizer()
          ..onTap = () {
            final card = repo.byKonamiId(id);
            if (card != null) openCard(context, card);
          },
      );
    }
  }

  void _disposeTaps() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _disposeTaps();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<CardRepository>();
    var link = 0;
    return Text.rich(
      TextSpan(
        children: [
          for (final part in _parts)
            if (part is int)
              TextSpan(
                text: _cardName(repo, part),
                recognizer: _taps[link++],
                style: TextStyle(
                  color: context.colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              TextSpan(text: part as String),
          if (widget.japanese)
            TextSpan(
              text: '  (${context.l10n.japaneseOnly})',
              style: TextStyle(color: context.colors.onSurfaceVariant),
            ),
        ],
      ),
      style: context.text.bodyMedium?.copyWith(height: 1.45),
    );
  }
}
