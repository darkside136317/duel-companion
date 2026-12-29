import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/life_points.dart';

/// Keeps the current duel, and saves it after every change.
class DuelController extends ChangeNotifier {
  DuelController(this._prefs) {
    final saved = _prefs.getString(_key);
    if (saved == null) return;
    try {
      state = DuelState.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Saved duel is unreadable: $e');
    }
  }

  static const _key = 'duel';
  final SharedPreferences _prefs;
  DuelState state = DuelState();

  void _changed() {
    _prefs.setString(_key, jsonEncode(state.toJson()));
    notifyListeners();
  }

  void add(int player, int amount) {
    state.add(player, amount, DateTime.now());
    _changed();
  }

  void set(int player, int value) {
    state.setLp(player, value, DateTime.now());
    _changed();
  }

  void halve(int player) {
    state.halve(player, DateTime.now());
    _changed();
  }

  void undo() {
    if (state.undo()) _changed();
  }

  void toggleClock() {
    final now = DateTime.now();
    state.isRunning ? state.pauseClock(now) : state.startClock(now);
    _changed();
  }

  void reset({int? startingLp}) {
    state = DuelState(startingLp: startingLp ?? state.startingLp);
    _changed();
  }
}
