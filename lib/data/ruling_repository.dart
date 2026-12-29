import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../logic/card_codes.dart';
import '../models/ruling.dart';
import 'files.dart';
import 'revisions.dart';

const _base = 'https://db.ygoresources.com';

/// Rulings from the YGOResources database, kept on the device once opened.
class RulingRepository {
  RulingRepository({required Directory dir, required http.Client client})
    : _dir = dir,
      _client = client;

  final Directory _dir;
  final http.Client _client;
  final _gate = TaskGate(3);
  DateTime? _lastSync;
  Future<void>? _syncing;

  File get _revisionFile => File(childPath(_dir, 'revision'));

  Future<CardRulings> card(int konamiId) async {
    await syncChanges();
    return CardRulings.fromJson(await _get('card', konamiId));
  }

  /// Every code of the card with its release date. With [keep], the answer is
  /// stored, and the rulings that come with it are there without a connection.
  Future<List<DatedCode>> codes(int konamiId, {bool keep = true}) async {
    await syncChanges();
    return DatedCode.listFromJson(await _get('card', konamiId, keep: keep));
  }

  Future<QaEntry> qa(int id) async =>
      QaEntry.fromJson(id, await _get('qa', id));

  Future<int> cacheSize() => directorySize(_dir);

  Future<void> clearCache() async {
    await clearDirectory(_dir);
    _lastSync = null;
  }

  Future<Map<String, dynamic>> _get(
    String kind,
    int id, {
    bool keep = true,
  }) async {
    final file = File(childPath(_dir, '${kind}_$id.json'));
    final stale = File('${file.path}.stale');
    if (await file.exists()) {
      try {
        return _decode(await file.readAsBytes());
      } on FormatException {
        await file.delete();
      }
    }
    try {
      final response = await _gate.run(
        () => _client
            .get(Uri.parse('$_base/data/$kind/$id'), headers: httpHeaders)
            .timeout(const Duration(seconds: 20)),
      );
      if (response.statusCode != 200) {
        throw HttpStatusError(response.statusCode);
      }
      final json = _decode(response.bodyBytes);
      if (!keep) return json;
      await writeAtomically(file, response.bodyBytes);
      if (await stale.exists()) await stale.delete();
      // Only the first answer sets the revision. Later ones could skip over
      // changes that older cached files still need.
      final revision = int.tryParse(response.headers['x-cache-revision'] ?? '');
      if (revision != null && !await _revisionFile.exists()) {
        await _saveRevision(revision);
      }
      return json;
    } catch (_) {
      // Offline: an outdated ruling is better than none.
      if (await stale.exists()) return _decode(await stale.readAsBytes());
      rethrow;
    }
  }

  Future<void> _saveRevision(int revision) =>
      writeAtomically(_revisionFile, utf8.encode('$revision'));

  Future<http.Response> _manifest(int revision) => _client
      .get(Uri.parse('$_base/manifest/$revision'), headers: httpHeaders)
      .timeout(const Duration(seconds: 8));

  Map<String, dynamic> _decode(List<int> bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

  /// Marks cached entries that changed on the server, at most once an hour.
  Future<void> syncChanges() => _syncing ??= _sync().whenComplete(() {
    _syncing = null;
  });

  Future<void> _sync() async {
    final now = DateTime.now();
    final last = _lastSync;
    if (last != null && now.difference(last) < const Duration(hours: 1)) return;
    try {
      if (!await _revisionFile.exists()) {
        // Otherwise the first answer tells, see [_get].
        if (kIsWeb) {
          final known = await _manifest(knownRevision);
          await _saveRevision(
            await latestRevision(known, knownRevision, _manifest),
          );
          _lastSync = now;
        }
        return;
      }
      final revision = int.parse((await _revisionFile.readAsString()).trim());
      final response = await _manifest(revision);
      if (response.statusCode != 200) return;
      // The answer is null when nothing changed.
      if (jsonDecode(utf8.decode(response.bodyBytes)) case {
        'data': final Map<String, dynamic> data,
      }) {
        for (final kind in const ['card', 'qa']) {
          final changed = data[kind];
          if (changed is! Map) continue;
          for (final id in changed.keys) {
            final file = File(childPath(_dir, '${kind}_$id.json'));
            if (await file.exists()) await file.rename('${file.path}.stale');
          }
        }
      }
      await _saveRevision(await latestRevision(response, revision, _manifest));
      _lastSync = now;
    } catch (e) {
      debugPrint('Ruling sync skipped: $e');
    }
  }
}
