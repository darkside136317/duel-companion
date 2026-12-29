import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_format.dart';

class Settings extends ChangeNotifier {
  Settings(this._prefs);
  final SharedPreferences _prefs;

  /// null follows the phone's language.
  Locale? get locale {
    final code = _prefs.getString('locale');
    return code == null ? null : Locale(code);
  }

  set locale(Locale? value) => _set('locale', value?.languageCode);

  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[_prefs.getString('theme')] ??
      ThemeMode.system;

  set themeMode(ThemeMode value) => _set('theme', value.name);

  GameFormat get format => GameFormat.parse(_prefs.getString('format'));
  set format(GameFormat value) => _set('format', value.name);

  bool get flipOpponent => _prefs.getBool('flipOpponent') ?? true;
  set flipOpponent(bool value) {
    _prefs.setBool('flipOpponent', value);
    notifyListeners();
  }

  /// Whether search results are shown as pictures.
  bool get cardGrid => _prefs.getBool('cardGrid') ?? false;
  set cardGrid(bool value) {
    _prefs.setBool('cardGrid', value);
    notifyListeners();
  }

  /// Whether the advice for people who use Safari was read.
  bool get installHintSeen => _prefs.getBool('installHintSeen') ?? false;
  set installHintSeen(bool value) {
    _prefs.setBool('installHintSeen', value);
    notifyListeners();
  }

  void _set(String key, String? value) {
    value == null ? _prefs.remove(key) : _prefs.setString(key, value);
    notifyListeners();
  }
}
