import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../logic/randomizer.dart';
import '../../widgets/common.dart';

class RandomScreen extends StatelessWidget {
  const RandomScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.diceAndCoins),
          bottom: TabBar(
            tabs: [
              Tab(text: l.dice),
              Tab(text: l.coins),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            RandomPanel<int>(
              maxCount: 6,
              action: l.roll,
              generate: rollDice,
              itemSize: 88,
              itemBuilder: DieFace.new,
              summary: (r) => l.total(r.fold(0, (a, b) => a + b)),
              logLine: (r) => r.join('  '),
            ),
            RandomPanel<bool>(
              maxCount: 10,
              action: l.flip,
              generate: flipCoins,
              itemSize: 76,
              itemBuilder: CoinFace.new,
              summary: (r) {
                final heads = r.where((h) => h).length;
                return l.headsTails(heads, r.length - heads);
              },
              logLine: (r) => r.map((h) => h ? l.heads : l.tails).join('  '),
            ),
          ],
        ),
      ),
    );
  }
}

class RandomPanel<T> extends StatefulWidget {
  const RandomPanel({
    super.key,
    required this.maxCount,
    required this.action,
    required this.generate,
    required this.itemSize,
    required this.itemBuilder,
    required this.summary,
    required this.logLine,
  });

  final int maxCount;
  final String action;
  final List<T> Function(int count) generate;
  final double itemSize;
  final Widget Function(T value) itemBuilder;
  final String Function(List<T> results) summary;
  final String Function(List<T> results) logLine;

  @override
  State<RandomPanel<T>> createState() => _RandomPanelState<T>();
}

class _RandomPanelState<T> extends State<RandomPanel<T>>
    with AutomaticKeepAliveClientMixin {
  int _count = 1;
  List<T> _shown = [];
  final _log = <List<T>>[];
  Timer? _spin;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _spin?.cancel();
    super.dispose();
  }

  void _go() {
    HapticFeedback.lightImpact();
    final result = widget.generate(_count);
    void finish() => setState(() {
      _spin = null;
      _shown = result;
      _log.insert(0, result);
      if (_log.length > 30) _log.removeLast();
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      finish();
      return;
    }
    var frames = 0;
    setState(() => _shown = widget.generate(_count));
    _spin = Timer.periodic(const Duration(milliseconds: 70), (timer) {
      if (++frames < 8) {
        setState(() => _shown = widget.generate(_count));
      } else {
        timer.cancel();
        finish();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    final spinning = _spin != null;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 200),
                child: Center(
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final value in _shown)
                        SizedBox.square(
                          dimension: widget.itemSize,
                          child: widget.itemBuilder(value),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                spinning || _log.isEmpty ? '' : widget.summary(_log.first),
                textAlign: TextAlign.center,
                style: context.text.headlineSmall,
              ),
              if (_log.length > 1) ...[
                const SizedBox(height: 24),
                Text(l.history, style: context.text.titleSmall),
                for (final past in _log.skip(1))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      widget.logLine(past),
                      style: TextStyle(color: context.colors.onSurfaceVariant),
                    ),
                  ),
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Text(l.howMany),
                  const Spacer(),
                  IconButton.outlined(
                    tooltip: '−1',
                    icon: const Icon(Icons.remove),
                    onPressed: spinning || _count == 1
                        ? null
                        : () => setState(() => _count--),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '$_count',
                      textAlign: TextAlign.center,
                      style: context.text.titleLarge,
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: '+1',
                    icon: const Icon(Icons.add),
                    onPressed: spinning || _count == widget.maxCount
                        ? null
                        : () => setState(() => _count++),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: spinning ? null : _go,
                child: Text(widget.action),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class DieFace extends StatelessWidget {
  const DieFace(this.value, {super.key});
  final int value;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$value',
    child: CustomPaint(painter: _DiePainter(value)),
  );
}

class _DiePainter extends CustomPainter {
  _DiePainter(this.value);
  final int value;

  static const _pips = {
    1: [(1, 1)],
    2: [(0, 0), (2, 2)],
    3: [(0, 0), (1, 1), (2, 2)],
    4: [(0, 0), (2, 0), (0, 2), (2, 2)],
    5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
    6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final body = RRect.fromRectAndRadius(
      Offset.zero & Size.square(side),
      Radius.circular(side * 0.18),
    );
    canvas
      ..drawRRect(body, Paint()..color = const Color(0xFFFDFBF6))
      ..drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF9A958A),
      );
    // A red single pip, as on Japanese dice.
    final pip = Paint()
      ..color = value == 1 ? const Color(0xFFC62828) : const Color(0xFF24262B);
    for (final (x, y) in _pips[value]!) {
      canvas.drawCircle(
        Offset(side * (0.25 + 0.25 * x), side * (0.25 + 0.25 * y)),
        side * (value == 1 ? 0.14 : 0.085),
        pip,
      );
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) => old.value != value;
}

class CoinFace extends StatelessWidget {
  const CoinFace(this.heads, {super.key});
  final bool heads;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: heads ? const Color(0xFFE3B341) : const Color(0xFFB8BEC6),
      border: Border.all(
        width: 4,
        color: heads ? const Color(0xFFA87B17) : const Color(0xFF7C848E),
      ),
    ),
    child: Center(
      child: Text(
        heads ? context.l10n.heads : context.l10n.tails,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(
          color: Color(0xFF24262B),
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
