import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../logic/early_cards.dart';
import 'files.dart';

const _trees = 'https://api.github.com/repos/DawnbrandBots/yaml-yugi/git/trees';
const _files =
    'https://raw.githubusercontent.com/DawnbrandBots/yaml-yugi/master/data/cards';

/// Raise this when more is read from each page, so phones fetch them again.
const _format = 5;

/// Keeps a copy of the cards in YAML Yugi that have no passcode yet.
///
/// That project follows new cards within a day of their reveal. Each of them
/// is a small file, so only what changed is fetched.
class EarlyCardSource {
  EarlyCardSource({required Directory dir, required http.Client client})
    : _file = File(childPath(dir, 'early.json')),
      _client = client;

  final File _file;
  final http.Client _client;

  Map<int, EarlyCard> _pages = {};

  /// Version of the list that [_pages] holds completely.
  String? _listSha;

  /// Stored by an older app, which kept less of each page.
  bool _outdated = false;

  /// Last time the source answered.
  DateTime? checkedAt;

  Iterable<EarlyCard> get cards => _pages.values;

  Future<void> load() async {
    try {
      if (!await _file.exists()) return;
      final json =
          jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      _pages = {
        for (final MapEntry(:key, :value)
            in (json['cards'] as Map<String, dynamic>).entries)
          int.parse(key): EarlyCard.fromJson(
            int.parse(key),
            value as Map<String, dynamic>,
          ),
      };
      _outdated = json['format'] != _format;
      _listSha = _outdated ? null : json['list'] as String?;
      checkedAt = DateTime.tryParse(json['at'] as String? ?? '');
    } catch (e) {
      debugPrint('Early cards are unreadable: $e');
      _pages = {};
      _listSha = null;
    }
  }

  /// Returns whether anything is different now. Throws when the source cannot
  /// be reached.
  Future<bool> fetch() async {
    final folders = jsonDecode(utf8.decode(await _get('$_trees/master:data')));
    final sha =
        (folders['tree'] as List).firstWhere((f) => f['path'] == 'cards')['sha']
            as String;
    if (sha == _listSha) {
      checkedAt = DateTime.now();
      await _save();
      return false;
    }

    final bytes = await _get('$_trees/$sha', seconds: 60);
    final list = await _parseList(bytes);
    if (list.files.isEmpty) throw const FormatException('No early cards');

    final today = DateTime.now().toIso8601String().substring(0, 10);
    var changed = false;
    var complete = true;
    final gate = TaskGate(6);
    await Future.wait([
      for (final MapEntry(key: page, value: version) in list.files.entries)
        if (_outdated || _pages[page]?.sha != version)
          gate.run(() async {
            try {
              final card = await _getCard(page, version);
              if (card == null) {
                complete = false; // An older copy. The next check will do.
                return;
              }
              _pages[page] = card.firstSeen(_pages[page]?.seenOn ?? today);
              changed = true;
            } catch (e) {
              debugPrint('Early card $page: $e');
              complete = false;
            }
          }),
    ]);

    if (!list.truncated) {
      for (final card in _pages.values.toList()) {
        final gone = !list.files.containsKey(card.page);
        if (gone == (card.goneOn != null)) continue;
        _pages[card.page] = card.leftOn(gone ? today : null);
        changed = true;
      }
    }
    _listSha = complete ? sha : null;
    if (complete) _outdated = false;
    checkedAt = DateTime.now();
    await _save();
    return changed;
  }

  /// null when the server still hands out another version than [version].
  Future<EarlyCard?> _getCard(int page, String version) async {
    final bytes = await _get('$_files/yugipedia$page.json');
    final header = utf8.encode('blob ${bytes.length}\x00');
    if ('${sha1.convert([...header, ...bytes])}' != version) return null;
    return EarlyCard.fromYamlYugi(
      page,
      version,
      jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
    );
  }

  Future<Uint8List> _get(String url, {int seconds = 20}) async {
    final response = await _client
        .get(Uri.parse(url), headers: httpHeaders)
        .timeout(Duration(seconds: seconds));
    if (response.statusCode != 200) throw HttpStatusError(response.statusCode);
    return response.bodyBytes;
  }

  Future<void> _save() => writeAtomically(
    _file,
    utf8.encode(
      jsonEncode({
        'format': ?(_outdated ? null : _format),
        'at': checkedAt?.toIso8601String(),
        'list': _listSha,
        'cards': {
          for (final MapEntry(:key, :value) in _pages.entries)
            '$key': value.toJson(),
        },
      }),
    ),
  );
}

final _pageFile = RegExp(r'^yugipedia(\d+)\.json$');

/// The list names every card there is, so it is read elsewhere.
Future<({Map<int, String> files, bool truncated})> _parseList(
  Uint8List bytes,
) => Isolate.run(() {
  final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return (
    files: {
      for (final file in json['tree'] as List)
        if (_pageFile.firstMatch(file['path'] as String) case final match?)
          int.parse(match[1]!): file['sha'] as String,
    },
    truncated: json['truncated'] == true,
  );
});
