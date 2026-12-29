import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/code_repository.dart';
import '../../logic/card_codes.dart';
import '../../logic/rarities.dart';
import '../../logic/set_catalog.dart';
import '../../models/card.dart';
import '../../models/game_format.dart';
import '../../widgets/common.dart';
import '../sets/set_detail_screen.dart';

/// Every set code the card was printed with, by region.
class CodesTab extends StatefulWidget {
  const CodesTab(this.card, {super.key});
  final YgoCard card;

  @override
  State<CodesTab> createState() => _CodesTabState();
}

class _CodesTabState extends State<CodesTab>
    with AutomaticKeepAliveClientMixin {
  /// null until the online list arrives.
  List<DatedCode>? _online;
  late bool _loading = widget.card.konamiId != null;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading) return;
    try {
      _online = await context.read<CodeRepository>().refresh(widget.card);
    } catch (e) {
      debugPrint('Online codes are unavailable: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    final codes = context.watch<CodeRepository>();
    final online = _online ?? codes.saved(widget.card);
    final prints = codes.prints(widget.card);
    final dates = {for (final c in online) c.code: ?c.date};
    if (prints.isEmpty) {
      return _loading
          ? const Center(child: CircularProgressIndicator())
          : EmptyMessage(l.noCodes, icon: Icons.qr_code_2);
    }
    return LayoutBuilder(
      builder: (context, size) => ListView(
        padding: EdgeInsets.fromLTRB(
          16 + sideInset(size.maxWidth),
          8,
          16 + sideInset(size.maxWidth),
          24,
        ),
        children: [
          for (final format in GameFormat.values)
            if (prints.where((p) => p.format == format).toList() case final list
                when list.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(
                  '${format.label} · ${list.length}',
                  style: context.text.titleSmall?.copyWith(
                    color: context.colors.primary,
                  ),
                ),
              ),
              for (final print in list)
                _PrintRow(print, dates, codes.setOf(print)),
            ],
          if (_online == null && !_loading)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                l.codesMayMiss,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PrintRow extends StatelessWidget {
  const _PrintRow(this.print, this.dates, this.set);
  final CardPrint print;
  final Map<String, String> dates;

  /// null for editions in other languages, which have no page of their own.
  final CardSet? set;

  @override
  Widget build(BuildContext context) {
    final codes = print.codes;
    final set = this.set;
    final name = print.set ?? set?.title;
    final date = codes.map((c) => dates[c]).nonNulls.firstOrNull ?? set?.date;
    final muted = context.text.bodySmall?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: SelectableText(
                  codes.first,
                  style: context.text.titleMedium,
                ),
              ),
              if (date != null) Text(releaseText(context, date), style: muted),
            ],
          ),
          if (name != null && set != null)
            InkWell(
              onTap: () => openSet(context, set),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(color: context.colors.primary),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: context.colors.primary,
                    ),
                  ],
                ),
              ),
            )
          else if (name != null)
            Text(name),
          if (print.rarities.isNotEmpty)
            Text(
              (print.rarities.toList()..sort(compareRarities)).join(', '),
              style: muted,
            ),
          if (codes.length > 1)
            SelectableText(codes.skip(1).join('  '), style: muted),
        ],
      ),
    );
  }
}
