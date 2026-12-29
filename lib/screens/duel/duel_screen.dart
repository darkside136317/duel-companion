import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/duel_controller.dart';
import '../../data/keep_awake.dart';
import '../../data/settings.dart';
import '../../widgets/common.dart';
import 'lp_sheet.dart';
import 'random_screen.dart';

const _playerColors = [Color(0xFF1D4E89), Color(0xFF9B2D30)];

String formatClock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final minutes = two(d.inMinutes % 60), seconds = two(d.inSeconds % 60);
  return d.inHours > 0 ? '${d.inHours}:$minutes:$seconds' : '$minutes:$seconds';
}

class DuelScreen extends StatefulWidget {
  const DuelScreen({super.key, required this.visible});

  /// Whether this tab is showing. The screen stays on only while it is.
  final bool visible;

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.visible) _keepAwake();
  }

  @override
  void didUpdateWidget(DuelScreen old) {
    super.didUpdateWidget(old);
    if (old.visible != widget.visible) _keepAwake();
  }

  void _keepAwake() => keepAwake(DuelScreen, widget.visible);

  @override
  Widget build(BuildContext context) {
    final flip = context.select<Settings, bool>((s) => s.flipOpponent);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, size) {
            // Wide screens stand on a desk, so both players read them from the
            // same side.
            final sideBySide = size.maxWidth > size.maxHeight;
            final bar = _ControlBar(
              visible: widget.visible,
              canFlip: !sideBySide,
            );
            if (sideBySide) {
              return Column(
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Expanded(child: _PlayerPanel(0)),
                        Expanded(child: _PlayerPanel(1)),
                      ],
                    ),
                  ),
                  bar,
                ],
              );
            }
            return Column(
              children: [
                Expanded(
                  child: RotatedBox(
                    quarterTurns: flip ? 2 : 0,
                    child: const _PlayerPanel(1),
                  ),
                ),
                bar,
                const Expanded(child: _PlayerPanel(0)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel(this.player);
  final int player;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final duel = context.watch<DuelController>();
    final lp = duel.state.lp[player];
    void edit(LpMode mode) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => LpSheet(player: player, mode: mode),
    );
    Widget button(String tooltip, Widget child, VoidCallback onPressed) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Tooltip(
              message: tooltip,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: onPressed,
                child: child,
              ),
            ),
          ),
        );

    return Container(
      color: _playerColors[player],
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 16),
      child: Column(
        children: [
          Text(
            player == 0 ? l.you : l.opponent,
            style: context.text.titleSmall?.copyWith(color: Colors.white70),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => edit(LpMode.set),
              child: Center(
                child: FittedBox(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: lp.toDouble()),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOut,
                    builder: (_, value, _) => Text(
                      '${value.round()}',
                      semanticsLabel: '$lp LP',
                      style: const TextStyle(
                        fontSize: 96,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              button(
                l.lose,
                const Icon(Icons.remove, size: 28),
                () => edit(LpMode.lose),
              ),
              button(
                l.halve,
                const Text('÷2', style: TextStyle(fontSize: 20)),
                () => duel.halve(player),
              ),
              button(
                l.gain,
                const Icon(Icons.add, size: 28),
                () => edit(LpMode.gain),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ControlBar extends StatelessWidget {
  const _ControlBar({required this.visible, required this.canFlip});
  final bool visible;
  final bool canFlip;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final duel = context.watch<DuelController>();
    final settings = context.watch<Settings>();
    return Material(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Clock(visible: visible),
              ),
            ),
            IconButton(
              tooltip: l.undo,
              icon: const Icon(Icons.undo),
              onPressed: duel.state.history.isEmpty ? null : duel.undo,
            ),
            IconButton(
              tooltip: l.history,
              icon: const Icon(Icons.history),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) => const _History(),
              ),
            ),
            IconButton(
              tooltip: l.diceAndCoins,
              icon: const Icon(Icons.casino_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const RandomScreen()),
              ),
            ),
            PopupMenuButton<VoidCallback>(
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                for (final lp in const [8000, 4000])
                  PopupMenuItem(
                    value: () async {
                      final sure = await confirm(
                        context,
                        title: l.newDuelTitle,
                        body: l.newDuelBody,
                        action: l.start,
                      );
                      if (sure) duel.reset(startingLp: lp);
                    },
                    child: Text(l.newDuel(lp)),
                  ),
                if (canFlip)
                  CheckedPopupMenuItem(
                    checked: settings.flipOpponent,
                    value: () => settings.flipOpponent = !settings.flipOpponent,
                    child: Text(l.flipOpponent),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock({required this.visible});
  final bool visible;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  Timer? _ticker;

  void _updateTicker(bool active) {
    if (!active) {
      _ticker?.cancel();
      _ticker = null;
    } else {
      _ticker ??= Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => setState(() {}),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duel = context.watch<DuelController>();
    final running = duel.state.isRunning;
    _updateTicker(running && widget.visible);
    return Tooltip(
      message: running ? context.l10n.pauseClock : context.l10n.startClock,
      child: TextButton.icon(
        onPressed: duel.toggleClock,
        icon: Icon(running ? Icons.pause : Icons.play_arrow),
        label: Text(
          formatClock(duel.state.elapsedAt(DateTime.now())),
          maxLines: 1,
          style: const TextStyle(
            fontSize: 16,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final history = context.watch<DuelController>().state.history;
    if (history.isEmpty) return EmptyMessage(l.noHistory);
    return ListView.builder(
      itemCount: history.length,
      itemBuilder: (context, i) {
        final h = history[history.length - 1 - i];
        final time = TimeOfDay.fromDateTime(h.at).format(context);
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            radius: 6,
            backgroundColor: _playerColors[h.player],
          ),
          title: Text(
            '${h.player == 0 ? l.you : l.opponent}: '
            '${h.delta > 0 ? '+' : ''}${h.delta}',
          ),
          subtitle: Text('${h.before} → ${h.after}'),
          trailing: Text(time),
        );
      },
    );
  }
}
