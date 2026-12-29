import 'dart:math';

class LpChange {
  const LpChange(this.player, this.before, this.after, this.at);
  final int player;
  final int before;
  final int after;
  final DateTime at;

  int get delta => after - before;

  Map<String, dynamic> toJson() => {
    'p': player,
    'b': before,
    'a': after,
    't': at.millisecondsSinceEpoch,
  };

  factory LpChange.fromJson(Map<String, dynamic> j) => LpChange(
    j['p'] as int,
    j['b'] as int,
    j['a'] as int,
    DateTime.fromMillisecondsSinceEpoch(j['t'] as int),
  );
}

/// One duel: both players' LP, the change log and a pausable clock.
class DuelState {
  DuelState({this.startingLp = 8000}) : lp = [startingLp, startingLp];

  int startingLp;
  final List<int> lp;
  final List<LpChange> history = [];

  Duration _elapsed = Duration.zero;
  DateTime? _runningSince;

  bool get isRunning => _runningSince != null;

  Duration elapsedAt(DateTime now) =>
      _elapsed +
      (_runningSince == null ? Duration.zero : now.difference(_runningSince!));

  void startClock(DateTime now) => _runningSince ??= now;

  void pauseClock(DateTime now) {
    _elapsed = elapsedAt(now);
    _runningSince = null;
  }

  void setLp(int player, int value, DateTime now) {
    final after = max(0, value);
    if (after == lp[player]) return;
    history.add(LpChange(player, lp[player], after, now));
    lp[player] = after;
  }

  void add(int player, int amount, DateTime now) =>
      setLp(player, lp[player] + amount, now);

  /// Halving rounds up, as in the official rules.
  void halve(int player, DateTime now) =>
      setLp(player, (lp[player] + 1) ~/ 2, now);

  bool undo() {
    if (history.isEmpty) return false;
    final last = history.removeLast();
    lp[last.player] = last.before;
    return true;
  }

  Map<String, dynamic> toJson() => {
    'start': startingLp,
    'lp': lp,
    'history': [for (final h in history) h.toJson()],
    'elapsed': _elapsed.inMilliseconds,
    'since': _runningSince?.millisecondsSinceEpoch,
  };

  factory DuelState.fromJson(Map<String, dynamic> j) {
    final state = DuelState(startingLp: j['start'] as int);
    final saved = List<int>.from(j['lp'] as List);
    state.lp
      ..[0] = saved[0]
      ..[1] = saved[1];
    state.history.addAll([
      for (final h in j['history'] as List)
        LpChange.fromJson(h as Map<String, dynamic>),
    ]);
    state._elapsed = Duration(milliseconds: j['elapsed'] as int);
    final since = j['since'] as int?;
    state._runningSince = since == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(since);
    return state;
  }
}
