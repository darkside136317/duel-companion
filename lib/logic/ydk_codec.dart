import '../models/card.dart';
import '../models/deck.dart';

class YdkResult {
  YdkResult(this.main, this.extra, this.side, this.unknown);
  final List<int> main;
  final List<int> extra;
  final List<int> side;

  /// Passcodes that are not in the card data.
  final List<int> unknown;

  bool get isEmpty => main.isEmpty && extra.isEmpty && side.isEmpty;
}

/// Reads a `.ydk` file. [lookup] must also resolve alternate artworks, so the
/// result always holds each card's own passcode.
YdkResult parseYdk(String text, YgoCard? Function(int id) lookup) {
  final result = YdkResult([], [], [], []);
  var inSide = false;
  for (var line in text.replaceFirst('\uFEFF', '').split(RegExp(r'\r\n?|\n'))) {
    line = line.trim();
    switch (line.toLowerCase()) {
      case '!side':
        inSide = true;
      case '#main' || '#extra':
        inSide = false;
    }
    final id = int.tryParse(line);
    if (id == null || id <= 0) continue;
    final card = lookup(id);
    if (card == null) {
      result.unknown.add(id);
    } else if (inSide) {
      result.side.add(card.id);
    } else {
      // Trust the card, not the file, to tell Main from Extra.
      (card.isExtraDeck ? result.extra : result.main).add(card.id);
    }
  }
  return result;
}

String writeYdk(Deck deck) => [
  '#created by Duel Companion',
  '#main',
  ...deck.main,
  '#extra',
  ...deck.extra,
  '!side',
  ...deck.side,
  '',
].join('\n');
