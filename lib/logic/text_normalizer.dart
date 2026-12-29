const _folds = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'æ': 'ae', //
  'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o', 'œ': 'oe',
  'α': 'alpha', 'ω': 'omega',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y',
  // Vietnamese letters, for keyboards that add accents while typing.
  'ă': 'a',
  'ằ': 'a',
  'ắ': 'a',
  'ẳ': 'a',
  'ẵ': 'a',
  'ặ': 'a',
  'ầ': 'a',
  'ấ': 'a',
  'ẩ': 'a',
  'ẫ': 'a',
  'ậ': 'a',
  'ả': 'a',
  'ạ': 'a',
  'đ': 'd',
  'ề': 'e',
  'ế': 'e',
  'ể': 'e',
  'ễ': 'e',
  'ệ': 'e',
  'ẻ': 'e',
  'ẽ': 'e',
  'ẹ': 'e',
  'ỉ': 'i',
  'ĩ': 'i',
  'ị': 'i',
  'ồ': 'o',
  'ố': 'o',
  'ổ': 'o',
  'ỗ': 'o',
  'ộ': 'o',
  'ơ': 'o',
  'ờ': 'o',
  'ớ': 'o',
  'ở': 'o',
  'ỡ': 'o',
  'ợ': 'o',
  'ỏ': 'o',
  'ọ': 'o',
  'ư': 'u',
  'ừ': 'u',
  'ứ': 'u',
  'ử': 'u',
  'ữ': 'u',
  'ự': 'u',
  'ủ': 'u',
  'ũ': 'u',
  'ụ': 'u',
  'ỳ': 'y',
  'ỷ': 'y',
  'ỹ': 'y',
  'ỵ': 'y',
};

final _accented = RegExp('[${_folds.keys.join()}]');
final _notAlphanumeric = RegExp('[^a-z0-9]');
final _notAlphanumericOrSpace = RegExp('[^a-z0-9 ]');
final _spaces = RegExp(r'\s+');

String _fold(String text) =>
    text.toLowerCase().replaceAllMapped(_accented, (m) => _folds[m[0]]!);

/// "Blue-Eyes White Dragon" -> "blueeyeswhitedragon".
String compactText(String text) => _fold(text).replaceAll(_notAlphanumeric, '');

/// Keeps word gaps but drops punctuation: "Can't, be" -> "cant be".
String looseText(String text) => _fold(text)
    .replaceAll(_spaces, ' ')
    .replaceAll(_notAlphanumericOrSpace, '')
    .replaceAll(_spaces, ' ')
    .trim();

/// "Blue-Eyes White Dragon" -> ["blue", "eyes", "white", "dragon"].
/// Written without patterns, as it runs over every card name.
List<String> nameWords(String text) {
  var folded = text.toLowerCase();
  if (folded.codeUnits.any((c) => c > 127)) folded = _fold(folded);
  final words = <String>[];
  final word = StringBuffer();
  void finish() {
    if (word.isEmpty) return;
    words.add(word.toString());
    word.clear();
  }

  for (final c in folded.codeUnits) {
    if ((c >= 0x61 && c <= 0x7A) || (c >= 0x30 && c <= 0x39)) {
      word.writeCharCode(c);
    } else if (c != 0x27 && c != 0x2019) {
      finish(); // Apostrophes stay inside a word.
    }
  }
  finish();
  return words;
}
