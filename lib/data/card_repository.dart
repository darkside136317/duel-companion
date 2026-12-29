import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../logic/card_codes.dart';
import '../logic/early_cards.dart';
import '../models/card.dart';
import 'early_card_source.dart';
import 'files.dart';
import 'set_source.dart';

enum CardDataStatus { loading, missing, downloading, ready }

/// What a download is busy with.
enum DownloadStep { connecting, receiving, preparing }

enum UpdateResult { upToDate, updated, failed }

/// Folder that serves `version.json` and `cards.json.gz`, built by
/// `.github/workflows/data.yml`. When empty, only YGOPRODeck is used.
const githubDataUrl = String.fromEnvironment('DATA_URL');

const _api = 'https://db.ygoprodeck.com/api/v7';

/// All cards: those of YGOPRODeck, and before them the newly revealed ones from
/// YAML Yugi, until YGOPRODeck has them too.
class CardRepository extends ChangeNotifier {
  CardRepository({
    required Directory dir,
    required http.Client client,
    String dataUrl = githubDataUrl,
    AssetBundle? assets,
  }) : _file = File(childPath(dir, 'cards.json')),
       _early = EarlyCardSource(dir: dir, client: client),
       sets = SetSource(dir: dir, client: client, assets: assets),
       _client = client,
       _dataUrl = dataUrl;

  final File _file;
  final EarlyCardSource _early;

  /// Sets, the Asian-English edition, and the order of reveals.
  final SetSource sets;
  final http.Client _client;
  final String _dataUrl;

  CardDataStatus status = CardDataStatus.loading;
  String? version;

  /// When YGOPRODeck last changed this data, as "yyyy-MM-dd hh:mm:ss".
  String? updated;

  /// Cards the last check brought in.
  int addedCards = 0;
  DownloadStep step = DownloadStep.connecting;

  /// How much of the download is here, from 0 to 1.
  double received = 0;
  bool lastDownloadFailed = false;
  bool _busy = false;
  bool _oldSchema = false;
  DateTime? _checkedAt;
  DateTime? _earlyCheckedAt;
  Future<UpdateResult>? _check;

  _CardData? _official;
  EarlyCards _extra = const EarlyCards();
  List<YgoCard> cards = const [];
  Map<int, YgoCard> _byId = const {};
  Map<int, YgoCard> _byKonamiId = const {};
  Map<String, YgoCard> _byName = const {};

  /// Product names by the first part of their codes.
  Map<String, String> setNames = const {};

  /// Codes of cards that came out recently or will soon, by card number.
  Map<int, List<DatedCode>> get earlyCodes => _extra.codes;

  /// How many of [cards] YGOPRODeck does not have yet.
  int get earlyCount => _extra.cards.length;

  /// When YAML Yugi was last asked for new cards.
  DateTime? get earlyCheckedAt => _early.checkedAt;
  List<String> archetypes = const [];
  List<String> races = const [];

  /// Finds a card by its passcode, the passcode of an alternate artwork, or a
  /// temporary number it had before its release.
  YgoCard? byId(int id) => _byId[id];
  YgoCard? byKonamiId(int id) => _byKonamiId[id];
  YgoCard? byName(String name) => _byName[name];

  Future<void> load() async {
    final extras = Future.wait([_early.load(), sets.load()]);
    try {
      if (await _file.exists()) {
        final path = _file.path;
        final data = await inBackground(
          () async => _parse(await File(path).readAsBytes()),
        );
        await extras;
        _use(data);
        return;
      }
    } catch (e) {
      debugPrint('Stored card data is unreadable: $e');
    }
    await extras;
    status = CardDataStatus.missing;
    notifyListeners();
  }

  /// First download, or a forced one from the setup screen.
  Future<bool> download() async {
    if (_busy) return false;
    _busy = true;
    lastDownloadFailed = false;
    step = DownloadStep.connecting;
    addedCards = 0;
    if (cards.isEmpty) status = CardDataStatus.downloading;
    notifyListeners();
    try {
      final data = await _fetchBest();
      _checkedAt = DateTime.now();
      _use(data);
      return true;
    } catch (e) {
      debugPrint('Card download failed: $e');
      lastDownloadFailed = true;
      if (cards.isEmpty) status = CardDataStatus.missing;
      notifyListeners();
      return false;
    } finally {
      _busy = false;
    }
  }

  /// [checkForUpdate], but not again within an hour of a check that worked.
  /// YGOPRODeck's own answer is cached for that long.
  Future<UpdateResult> checkIfDue() async {
    bool due(DateTime? last) =>
        last == null ||
        DateTime.now().difference(last) >= const Duration(hours: 1);
    return due(_checkedAt) || due(_earlyCheckedAt)
        ? _startCheck(force: false)
        : UpdateResult.upToDate;
  }

  /// Callers during a running check share its result.
  Future<UpdateResult> checkForUpdate() => _startCheck(force: true);

  Future<UpdateResult> _startCheck({required bool force}) =>
      _check ??= _checkNow(force).whenComplete(() {
        _check = null;
      });

  Future<UpdateResult> _checkNow(bool force) async {
    addedCards = 0;
    final result = await _checkOfficial();
    if (result == UpdateResult.failed) return result;
    final early = await _checkEarly();
    // Last, as it looks up what is missing about the cards that just came in.
    final around = await sets.check(cards, force: force);
    if (around) reapply();
    return early || around ? UpdateResult.updated : result;
  }

  /// Takes over what [sets] learned about the cards.
  void reapply() => _combine();

  /// Returns whether cards changed. The early cards are an extra, so a failure
  /// here is no failure of the check.
  Future<bool> _checkEarly() async {
    try {
      final changed = await _early.fetch();
      _earlyCheckedAt = DateTime.now();
      if (changed) {
        _combine();
      } else {
        notifyListeners();
      }
      return changed;
    } catch (e) {
      debugPrint('Early cards are unavailable: $e');
      // GitHub answers a limited number of requests, so do not insist.
      if (e is HttpStatusError) _earlyCheckedAt = DateTime.now();
      return false;
    }
  }

  Future<UpdateResult> _checkOfficial() async {
    try {
      final latest = await _latestVersion();
      if (latest == version && !_oldSchema) {
        _checkedAt = DateTime.now();
        return UpdateResult.upToDate;
      }
    } catch (e) {
      debugPrint('Version check failed: $e');
      return UpdateResult.failed;
    }
    return await download() ? UpdateResult.updated : UpdateResult.failed;
  }

  Future<String> _latestVersion() async {
    if (_dataUrl.isNotEmpty) {
      try {
        final json = jsonDecode(await _getText('$_dataUrl/version.json'));
        return json['version'] as String;
      } catch (e) {
        debugPrint('GitHub version check failed, using YGOPRODeck: $e');
      }
    }
    return (await _apiVersion()).version;
  }

  Future<({String version, String? updated})> _apiVersion() async {
    final json = jsonDecode(await _getText('$_api/checkDBVer.php')) as List;
    final latest = json.first as Map<String, dynamic>;
    return (
      version: '${latest['database_version']}',
      updated: latest['last_update'] as String?,
    );
  }

  Future<String> _getText(String url) async {
    final response = await _client
        .get(Uri.parse(url), headers: httpHeaders)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
    }
    return utf8.decode(response.bodyBytes);
  }

  Future<_CardData> _fetchBest() async {
    final path = _file.path;
    if (_dataUrl.isNotEmpty) {
      try {
        final bytes = await _getBytes('$_dataUrl/cards.json.gz');
        _setStep(DownloadStep.preparing);
        return await inBackground(() => _storeSlim(bytes, path));
      } catch (e) {
        debugPrint('GitHub data failed, using YGOPRODeck: $e');
        _setStep(DownloadStep.connecting);
      }
    }
    final latest = await _apiVersion();
    // Their servers keep copies for half an hour. A limit that differs for each
    // version, and is always above the number of cards, skips older copies.
    final digits = latest.version.replaceAll(RegExp('[^0-9]'), '');
    final limit = 1000000 + (int.tryParse(digits) ?? 0) % 1000000;
    final bytes = await _getBytes(
      '$_api/cardinfo.php?misc=yes&num=$limit&offset=0',
      size: _apiSize,
    );
    _setStep(DownloadStep.preparing);
    return inBackground(
      () => _storeFromApi(bytes, latest.version, latest.updated, path),
    );
  }

  /// Bytes of all cards once unpacked, as of December 2026. The server does not
  /// tell, and the network carries about a seventh of that.
  static const _apiSize = 25300000;

  void _setStep(DownloadStep next) {
    step = next;
    notifyListeners();
  }

  Future<Uint8List> _getBytes(String url, {int? size}) async {
    final request = http.Request('GET', Uri.parse(url))
      ..headers.addAll(httpHeaders);
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 40));
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: request.url);
    }
    final total = size ?? response.contentLength ?? _apiSize;
    final buffer = BytesBuilder(copy: false);
    received = 0;
    _setStep(DownloadStep.receiving);
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 40),
    )) {
      buffer.add(chunk);
      // The size is an estimate, so it is never called complete here.
      final share = min(buffer.length / total, 0.99);
      if (share - received >= 0.01) {
        received = share;
        notifyListeners();
      }
    }
    return buffer.takeBytes();
  }

  void _use(_CardData data) {
    _official = data;
    version = data.version;
    updated = data.updated;
    _oldSchema = data.schema < slimSchema;
    _combine();
  }

  void _combine() {
    final data = _official;
    if (data == null) return;
    final extra = _extra = mergeEarly(
      data.cards,
      _early.cards,
      today: DateTime.now(),
    );
    final (knownIds, knownNames) = (_byId, _byName);
    cards = [...data.cards, ...extra.cards];
    for (final card in cards) {
      final page = extra.pages[card.id];
      sets.apply(card, early: page);
    }
    setNames = {...extra.setNames, ...data.setNames};
    _byId = {
      ...extra.aliases,
      for (final c in cards) ?c.temporaryId: c,
      for (final c in cards)
        for (final id in c.alternateIds) id: c,
      for (final c in cards) c.id: c,
    };
    _byKonamiId = {
      for (final c in cards)
        if (c.konamiId != null) c.konamiId!: c,
    };
    _byName = {for (final c in cards) c.name: c};
    if (knownIds.isNotEmpty) {
      addedCards += cards
          .where(
            (c) =>
                !knownIds.containsKey(c.id) &&
                !knownIds.containsKey(c.temporaryId) &&
                !knownNames.containsKey(c.name),
          )
          .length;
    }
    archetypes = {
      for (final c in cards)
        if (c.archetype != null) c.archetype!,
    }.toList()..sort();
    races = {
      for (final c in cards)
        if (c.kind == CardKind.monster && (c.race ?? '').isNotEmpty) c.race!,
    }.toList()..sort();
    status = CardDataStatus.ready;
    notifyListeners();
  }
}

class _CardData {
  _CardData(this.schema, this.version, this.updated, this.setNames, this.cards);
  final int schema;
  final String version;
  final String? updated;
  final Map<String, String> setNames;
  final List<YgoCard> cards;
}

Future<_CardData> _parse(List<int> bytes) async {
  final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final cards = <YgoCard>[];
  for (final c in json['cards'] as List) {
    cards.add(YgoCard.fromSlim(c as Map<String, dynamic>));
    if (pause() case final turn?) await turn;
  }
  if (cards.isEmpty) throw const FormatException('No cards in data');
  return _CardData(
    json['schema'] as int? ?? 1,
    json['version'] as String,
    json['updated'] as String?,
    Map<String, String>.from(json['sets'] as Map? ?? const {}),
    cards,
  );
}

Future<_CardData> _storeSlim(Uint8List gzipped, String path) async {
  final bytes = await gunzip(gzipped);
  final data = await _parse(bytes); // Check it before replacing the old file.
  await writeAtomically(File(path), bytes);
  return data;
}

Future<_CardData> _storeFromApi(
  Uint8List bytes,
  String version,
  String? updated,
  String path,
) async {
  final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final raw = json['data'] as List;
  final start = jsonEncode({
    'schema': slimSchema,
    'version': version,
    'updated': ?updated,
    'sets': setNamesFromApi(raw),
  });
  final cards = <String>[];
  for (final c in raw) {
    cards.add(jsonEncode(slimFromApi(c as Map<String, dynamic>)));
    if (pause() case final turn?) await turn;
  }
  final out = utf8.encode(
    '${start.substring(0, start.length - 1)},"cards":[${cards.join(',')}]}',
  );
  final data = await _parse(out);
  await writeAtomically(File(path), out);
  return data;
}
