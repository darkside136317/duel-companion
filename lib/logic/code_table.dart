import '../models/game_format.dart';
import 'card_codes.dart';
import 'rarities.dart';

final _englishCode = RegExp(r'^(.*-)(EN)(.*\d.*)$');

/// The printings of every card, kept as short text: there are over 250,000
/// codes, far too many to hold as objects.
class CodeTable {
  CodeTable({
    List<String> sets = const [],
    List<String> rarities = const [],
    this.setNames = const {},
  }) : _sets = [...sets],
       _rarities = [...rarities],
       _listedSets = sets.length {
    for (final (i, name) in _sets.indexed) {
      _setIndex[name] = i;
    }
    for (final (i, name) in _rarities.indexed) {
      _rarityIndex[name] = i;
    }
  }

  /// Product names from the card data, by the first part of their codes.
  final Map<String, String> setNames;
  final List<String> _sets;
  final List<String> _rarities;
  final int _listedSets;
  final _setIndex = <String, int>{};
  final _rarityIndex = <String, int>{};

  /// Product by region and start of the code, null where several share it.
  final _setOf = <(GameFormat, String), String?>{};

  /// By passcode: the packed printings of the TCG, the OCG and the AE.
  final _prints = <int, List<String>>{};

  /// By passcode: " KEY KEY KEY ", ready to look for " KE".
  final _keys = <int, String>{};

  bool get isEmpty => _keys.isEmpty;
  Iterable<int> get cardIds => _prints.keys;

  /// Whether the list inside the app has a product of this [name].
  bool isListed(String name) => (_setIndex[name] ?? _listedSets) < _listedSets;

  /// [stored] comes from the list inside the app, [english] holds the codes in
  /// the card data, separated by spaces, each with its rarities.
  void addCard(
    int id, {
    List<int> alternateIds = const [],
    List<String>? stored,
    String? english,
  }) {
    final regions = [
      for (final format in GameFormat.values)
        stored != null && format.index < stored.length
            ? stored[format.index]
            : '',
    ];
    final keys = <String>{};
    List<CardPrint>? tcg;
    for (final (i, region) in regions.indexed) {
      final prints = _parse(GameFormat.values[i], region).toList();
      if (i == GameFormat.tcg.index) tcg = prints;
      for (final print in prints) {
        keys.addAll(print.searchKeys);
        final start = (print.format, print.before);
        _setOf[start] = _setOf.containsKey(start) && _setOf[start] != print.set
            ? null
            : print.set;
      }
    }
    var changed = false;
    for (final entry in english?.split(' ') ?? const <String>[]) {
      final [code, ...more] = entry.split('=');
      final rarities = more.isEmpty
          ? const <String>[]
          : (more.first.replaceAll('_', ' ').split(',')..sort(compareRarities));
      if (keys.contains(compactCode(code))) {
        if (rarities.isEmpty) continue;
        final at = tcg!.indexWhere(
          (p) => p.rarities.isEmpty && p.codes.contains(code),
        );
        if (at < 0) continue;
        tcg[at] = tcg[at].copyWith(rarities: rarities);
      } else {
        final match = _englishCode.firstMatch(code);
        final print = CardPrint(
          GameFormat.tcg,
          match?[1] ?? code,
          [match?[2] ?? ''],
          match?[3] ?? '',
          setNames[code.split('-').first],
          rarities,
        );
        tcg!.add(print);
        keys.addAll(print.searchKeys);
      }
      changed = true;
    }
    if (changed) regions[GameFormat.tcg.index] = tcg!.map(_pack).join('|');
    for (final passcode in [id, ...alternateIds]) {
      keys.add('$passcode'.padLeft(8, '0'));
      keys.add('$passcode');
    }
    _prints[id] = regions;
    _keys[id] = ' ${keys.join(' ')} ';
  }

  /// Adds codes found online, and rarities and product names where none were
  /// known. Returns whether any of it was new.
  bool addOnline(int id, List<DatedCode> online) {
    final stored = prints(id);
    final known = {for (final print in stored) ...print.codes};
    final plain = {
      for (final print in stored)
        if (print.rarities.isEmpty) ...print.codes,
    };
    final nameless = {
      for (final print in stored)
        if (print.set == null) ...print.codes,
    };
    if (online.every(
      (c) =>
          known.contains(c.code) &&
          (c.rarities.isEmpty || !plain.contains(c.code)) &&
          (c.set == null || !nameless.contains(c.code)),
    )) {
      return false;
    }

    final merged = [
      for (final print in mergePrints(stored, online))
        print.set != null ? print : print.copyWith(set: _productOf(print)),
    ];
    _prints[id] = [
      for (final format in GameFormat.values)
        merged.where((p) => p.format == format).map(_pack).join('|'),
    ];
    final keys = {
      for (final print in merged) ...print.searchKeys,
      ...(_keys[id] ?? '').split(' ').where((k) => k.isNotEmpty),
    };
    _keys[id] = ' ${keys.join(' ')} ';
    return true;
  }

  /// The product a code belongs to, going by the other codes that start the
  /// same. Editions of one product share that start.
  String? _productOf(CardPrint print) {
    for (final format in [print.format, ...print.format.others]) {
      final start = (format, print.before);
      if (_setOf.containsKey(start)) return _setOf[start];
    }
    return setNames[print.setCode];
  }

  /// Printings of a card, TCG first, oldest first within a region.
  List<CardPrint> prints(int id) => withoutPlaceholders([
    for (final (i, region) in (_prints[id] ?? const <String>[]).indexed)
      ..._parse(GameFormat.values[i], region),
  ]);

  /// Cards with a code or passcode that starts with [query], in code order,
  /// each with the key that matched.
  Map<int, String> search(String query) {
    final typed = compactCode(query);
    if (typed.isEmpty) return const {};
    final hits = <(String, int)>[];
    for (final MapEntry(key: id, value: keys) in _keys.entries) {
      final at = keys.indexOf(' $typed');
      if (at < 0) continue;
      hits.add((keys.substring(at + 1, keys.indexOf(' ', at + 1)), id));
    }
    hits.sort((a, b) => a.$1.compareTo(b.$1));
    return {for (final (key, id) in hits) id: key};
  }

  /// The code behind a [key] from [search], as printed.
  String printed(int id, String key) {
    for (final print in prints(id)) {
      if (!print.searchKeys.contains(key)) continue;
      return print.codes.firstWhere(
        (code) => compactCode(code) == key,
        orElse: () => print.codes.first,
      );
    }
    return key; // A passcode.
  }

  Iterable<CardPrint> _parse(GameFormat format, String region) => region.isEmpty
      ? const []
      : region
            .split('|')
            .map((text) => CardPrint.parse(format, text, _sets, _rarities));

  String _pack(CardPrint print) {
    int indexOf(String name, List<String> names, Map<String, int> index) =>
        index.putIfAbsent(name, () {
          names.add(name);
          return names.length - 1;
        });
    final name = print.set;
    final set = name == null ? '' : indexOf(name, _sets, _setIndex);
    final rarities = [
      for (final rarity in print.rarities)
        indexOf(rarity, _rarities, _rarityIndex),
    ].join('.');
    return '${print.before};${print.tags.join(',')};${print.after};'
        '$set;$rarities';
  }
}
