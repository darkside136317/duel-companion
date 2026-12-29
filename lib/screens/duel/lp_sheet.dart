import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/duel_controller.dart';
import '../../widgets/common.dart';

enum LpMode { lose, gain, set }

/// Number pad for changing one player's LP.
class LpSheet extends StatefulWidget {
  const LpSheet({super.key, required this.player, required this.mode});
  final int player;
  final LpMode mode;

  @override
  State<LpSheet> createState() => _LpSheetState();
}

class _LpSheetState extends State<LpSheet> {
  late LpMode _mode = widget.mode;
  String _digits = '';

  int get _amount => int.tryParse(_digits) ?? 0;

  void _type(String digits) => setState(() {
    final next = (_digits + digits).replaceFirst(RegExp('^0+(?=.)'), '');
    if (next.length <= 6) _digits = next;
  });

  int _result(int lp) {
    final value = switch (_mode) {
      LpMode.lose => lp - _amount,
      LpMode.gain => lp + _amount,
      LpMode.set => _digits.isEmpty ? lp : _amount,
    };
    return value < 0 ? 0 : value;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final duel = context.watch<DuelController>();
    final lp = duel.state.lp[widget.player];
    Widget key(String label, {VoidCallback? onTap, Widget? child}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            padding: EdgeInsets.zero,
          ),
          onPressed: onTap ?? () => _type(label),
          child: child ?? Text(label, style: const TextStyle(fontSize: 20)),
        ),
      ),
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.player == 0 ? l.you : l.opponent,
              style: context.text.titleMedium,
            ),
            const SizedBox(height: 12),
            SegmentedButton<LpMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: LpMode.lose, label: Text(l.lose)),
                ButtonSegment(value: LpMode.gain, label: Text(l.gain)),
                ButtonSegment(value: LpMode.set, label: Text(l.setLp)),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            const SizedBox(height: 12),
            Text(switch (_mode) {
              LpMode.lose => '$lp − $_amount = ${_result(lp)}',
              LpMode.gain => '$lp + $_amount = ${_result(lp)}',
              LpMode.set => '$lp → ${_result(lp)}',
            }, style: context.text.headlineSmall),
            const SizedBox(height: 12),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              Row(children: [for (final k in row) key(k)]),
            Row(
              children: [
                key('0'),
                key('00'),
                key('000'),
                key(
                  l.backspace,
                  onTap: () => setState(() {
                    if (_digits.isNotEmpty) {
                      _digits = _digits.substring(0, _digits.length - 1);
                    }
                  }),
                  child: Icon(
                    Icons.backspace_outlined,
                    semanticLabel: l.backspace,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: _digits.isEmpty
                    ? null
                    : () {
                        duel.set(widget.player, _result(lp));
                        Navigator.pop(context);
                      },
                child: Text(l.ok),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
