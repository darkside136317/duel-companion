import '../models/game_format.dart';
import 'rarities.dart';

/// One printing of a card, with the languages that share its number.
///
/// "YS17-EN041", "YS17-DE041" and so on are a single printing.
class CardPrint {
  const CardPrint(
    this.format,
    this.before,
    this.tags,
    this.after,
    this.set, [
    this.rarities = const [],
  ]);

  /// Region that uses these codes.
  final GameFormat format;

  /// Code up to the language letters, e.g. "YS17-".
  final String before;

  /// Language letters, main language first. "" for old codes without any.
  final List<String> tags;

  /// Rest of the code, e.g. "041".
  final String after;

  /// Name of the product, or null when not known.
  final String? set;

  /// Kinds of print it exists in, empty when not known.
  final List<String> rarities;

  List<String> get codes => [for (final tag in tags) '$before$tag$after'];

  /// "YS17" of "YS17-EN041", which names the product.
  String get setCode => before.split('-').first;

  /// "041" of "YS17-EN041".
  String get number {
    if (after.isNotEmpty) return after;
    final dash = before.lastIndexOf('-');
    return before.substring(dash + 1);
  }

  CardPrint copyWith({
    List<String>? tags,
    String? set,
    List<String>? rarities,
  }) => CardPrint(
    format,
    before,
    tags ?? this.tags,
    after,
    set ?? this.set,
    rarities ?? this.rarities,
  );

  /// As stored: "YS17-;EN,DE;041;12;0.3". The last parts point into [sets] and
  /// [rarities].
  static CardPrint parse(
    GameFormat format,
    String text,
    List<String> sets, [
    List<String> rarities = const [],
  ]) {
    final [before, tags, after, set, ...more] = text.split(';');
    final index = int.tryParse(set);
    return CardPrint(
      format,
      before,
      tags.split(','),
      after,
      index == null ? null : sets[index],
      more.isEmpty || more.first.isEmpty
          ? const []
          : [for (final i in more.first.split('.')) rarities[int.parse(i)]],
    );
  }

  /// What a search can match: every code, and the same without the language,
  /// so "LOB-001" also finds "LOB-EN001".
  /// That one comes first, which keeps a product's cards in number order.
  Iterable<String> get searchKeys => {
    compactCode('$before$after'),
    for (final code in codes) compactCode(code),
  };
}

final _notCode = RegExp('[^A-Z0-9]');

/// "lob-en 001" -> "LOBEN001".
String compactCode(String text) => text.toUpperCase().replaceAll(_notCode, '');

/// A code with its release date, from YGOResources or YAML Yugi.
class DatedCode {
  const DatedCode(
    this.format,
    this.code,
    this.date, [
    this.set,
    this.rarities = const [],
  ]);
  final GameFormat format;
  final String code;

  /// As "yyyy-MM-dd".
  final String? date;

  /// Name of the product, where the source gives it.
  final String? set;

  /// Kinds of print, where the source gives them.
  final List<String> rarities;

  factory DatedCode.fromJson(List<dynamic> json) {
    final code = json[1] as String;
    return DatedCode(
      // Older versions of the app counted Asian-English codes as OCG.
      code.contains('-AE')
          ? GameFormat.ae
          : GameFormat.parse(json[0] as String),
      code,
      json[2] as String?,
      json.length > 3 ? json[3] as String? : null,
      json.length > 4 ? (json[4] as String).split('|') : const [],
    );
  }

  List<String?> toJson() => [
    format.name,
    code,
    date,
    if (set != null || rarities.isNotEmpty) set,
    if (rarities.isNotEmpty) rarities.join('|'),
  ];

  static List<DatedCode> listFromJson(Map<String, dynamic> json) => [
    for (final MapEntry(key: language, :value)
        in (json['cardData'] as Map<String, dynamic>? ?? const {}).entries)
      for (final print in (value['prints'] as List?) ?? const [])
        if (print['code'] case final String code)
          DatedCode(formatOfLanguage(language), code, print['date'] as String?),
  ];
}

/// Region whose cards are printed in [language], a code such as "ja".
GameFormat formatOfLanguage(String language) => switch (language) {
  'ae' => GameFormat.ae,
  'ja' || 'ko' || 'cn' || 'tw' || 'zh-CN' || 'zh-TW' => GameFormat.ocg,
  _ => GameFormat.tcg,
};

final _languageCode = RegExp(r'^(.+-)([A-Z]{2})(\D{0,3}\d+)$');

/// "EN" and "JP" lead a printing, whatever order the languages came in.
List<String> _mainFirst(List<String> tags) => [
  for (final tag in tags)
    if (tag == 'EN' || tag == 'JP') tag,
  for (final tag in tags)
    if (tag != 'EN' && tag != 'JP') tag,
];

/// Drops codes such as "MZMC-EN0??" of a card whose number in that set is known.
List<CardPrint> withoutPlaceholders(List<CardPrint> prints) {
  bool isOpen(CardPrint print) => print.after.contains('?');
  if (!prints.any(isOpen)) return prints;
  final settled = {
    for (final print in prints)
      if (!isOpen(print)) (print.format, print.setCode),
  };
  return [
    for (final print in prints)
      if (!isOpen(print) || !settled.contains((print.format, print.setCode)))
        print,
  ];
}

/// Adds the codes in [online] that [stored] lacks, and rarities where it has
/// none. Codes that differ only in language become one printing.
List<CardPrint> mergePrints(List<CardPrint> stored, List<DatedCode> online) {
  final known = {for (final print in stored) ...print.codes};
  final added = <(GameFormat, String, String), List<String>>{};
  final sets = <(GameFormat, String, String), String>{};
  final rarities = <(GameFormat, String, String), Set<String>>{};
  for (final entry in online) {
    final match = _languageCode.firstMatch(entry.code);
    final key = match == null
        ? (entry.format, entry.code, '')
        : (entry.format, match[1]!, match[3]!);
    if (entry.rarities.isNotEmpty) {
      (rarities[key] ??= {}).addAll(entry.rarities);
    }
    if (entry.set case final set?) sets[key] ??= set;
    if (!known.add(entry.code)) continue;
    (added[key] ??= []).add(match?[2] ?? '');
  }
  List<String> sorted((GameFormat, String, String) key) =>
      [...?rarities[key]]..sort(compareRarities);

  final result = <CardPrint>[];
  for (final print in stored) {
    final key = (print.format, print.before, print.after);
    final more = added.remove(key);
    result.add(
      print.copyWith(
        tags: more == null ? null : _mainFirst([...print.tags, ...more]),
        set: print.set ?? sets[key],
        rarities: print.rarities.isEmpty ? sorted(key) : null,
      ),
    );
  }
  for (final MapEntry(:key, value: tags) in added.entries) {
    final (format, before, after) = key;
    result.add(
      CardPrint(
        format,
        before,
        _mainFirst(tags),
        after,
        sets[key],
        sorted(key),
      ),
    );
  }
  return result;
}
