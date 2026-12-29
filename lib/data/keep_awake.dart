import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

final _reasons = <Object>{};

/// Keeps the screen on for as long as anyone still has a [reason] to.
void keepAwake(Object reason, bool on) {
  if (!(on ? _reasons.add(reason) : _reasons.remove(reason))) return;
  WakelockPlus.toggle(
    enable: _reasons.isNotEmpty,
  ).catchError((Object e) => debugPrint('Wakelock: $e'));
}
