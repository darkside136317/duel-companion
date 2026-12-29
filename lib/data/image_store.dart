import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../logic/wiki_picture.dart';
import '../models/card.dart';
import 'card_repository.dart';
import 'files.dart';
import 'picture_source.dart';

const _images = 'https://images.ygoprodeck.com/images';
const _yamlCards =
    'https://raw.githubusercontent.com/DawnbrandBots/yaml-yugi/master/data/cards';

/// The back of a card, which YGOPRODeck hands out for some cards it has no
/// picture of: the small and the large file, hash by size in bytes.
const knownCardBacks = {
  117521: '5d3559736e073f0a6c8544b367a75d57',
  328690: '3cbf97aabe414be9945fd9cd1884cc7e',
};

enum CardImageSize {
  small('cards_small'),
  full('cards');

  const CardImageSize(this.folder);
  final String folder;
}

/// Downloads each image of a card or a set once and keeps it.
///
/// YGOPRODeck blocks clients that request the same images again and again. It
/// gets new cards some days after their reveal. Until then their picture comes
/// from the Yugipedia wiki.
class ImageStore {
  ImageStore({
    required Directory dir,
    required http.Client client,
    this.wikiPace = const Duration(seconds: 1),
    this.cardBacks = knownCardBacks,
  }) : _dir = dir,
       _client = client;

  final Directory _dir;
  final http.Client _client;

  final Map<int, String> cardBacks;

  /// Least time between two pictures from the wiki.
  final Duration wikiPace;
  final _gate = TaskGate(6);
  final _wikiGate = TaskGate(1);
  DateTime? _wikiAskedAt;

  /// The wiki refused an answer, so leave it alone until then.
  DateTime? _wikiClosedUntil;

  /// Cards whose picture needs more than a look at YGOPRODeck.
  Map<int, _Special> _special = const {};
  List<YgoCard>? _learned;

  /// Pictures on the wiki of other cards that YGOPRODeck has none of.
  late final Map<int, String> _found = _readFound();

  /// Cards looked up since the app started.
  final _lookUps = <int, Future<String?>>{};

  final _pending = <String, _Job>{};
  final _failedAt = <String, DateTime>{};

  File _file(int id, CardImageSize size) =>
      File(childPath(Directory(childPath(_dir, size.folder)), '$id.jpg'));

  /// Learns from [cards] which of them are new.
  void follow(CardRepository cards) {
    void learn() => this.learn(cards.cards);
    cards.addListener(learn);
    learn();
  }

  @visibleForTesting
  Future<void> learn(List<YgoCard> cards) async {
    if (cards.isEmpty || identical(cards, _learned)) return;
    _learned = cards;
    final since = DateTime.now()
        .subtract(const Duration(days: 120))
        .toIso8601String();
    bool isRecent(YgoCard card) =>
        [?card.tcgDate, ?card.ocgDate].any((d) => d.compareTo(since) > 0);
    _special = {
      for (final card in cards)
        if (card.early || card.wikiPicture != null || isRecent(card))
          card.id: _Special(
            wikiPicture: card.wikiPicture,
            early: card.early,
            recent: isRecent(card),
          ),
    };
    await _dropOldStandIns();
  }

  /// The stored image, if it was downloaded before.
  File? cached(int id, CardImageSize size) {
    if (_special[id]?.early ?? false) return standIn(id);
    final file = _file(id, size);
    return file.existsSync() && !_isCardBack(file) ? file : null;
  }

  bool _isCardBack(File file) =>
      cardBacks.containsKey(file.statSync().size) &&
      _showsCardBack(file.readAsBytesSync());

  bool _showsCardBack(List<int> bytes) {
    final hash = cardBacks[bytes.length];
    return hash != null && hash == '${md5.convert(bytes)}';
  }

  String? _wikiPictureOf(int id) => _special[id]?.wikiPicture ?? _found[id];

  /// The stored picture from the wiki.
  File? standIn(int id) {
    final name = _wikiPictureOf(id);
    if (name == null) return null;
    return [
      for (final artwork in [false, true]) _wikiFile(name, artwork: artwork),
    ].where((file) => file.existsSync()).firstOrNull;
  }

  /// Whether [file] shows the artwork alone and not the whole card.
  static bool isArtwork(File file) => file.path.endsWith(_artwork);

  /// Whether [file] is a picture from the wiki.
  static bool isStandIn(File file) =>
      isArtwork(file) || file.path.endsWith(_wholeCard);

  /// Where the picture in [file] came from, if that was YGOPRODeck.
  static String source(File file) =>
      '$_images/${p.url.joinAll(p.split(file.path).reversed.take(2).toList().reversed)}';

  /// [stillNeeded] is asked just before the request goes out, so images
  /// scrolled past are never downloaded. Callers asking for the same image
  /// share one request, which is skipped only when none of them needs it.
  Future<File> fetch(
    int id,
    CardImageSize size, {
    bool Function()? stillNeeded,
  }) async {
    final early = _special[id]?.early ?? false;
    if (!early) {
      try {
        final stored = _file(id, size);
        // Kept by an app that did not know better.
        if (cached(id, size) == null) await _delete(stored);
        final file = await _fetchOnce(
          '${size.folder}/$id',
          stored,
          stillNeeded,
        );
        await _dropStandIn(id);
        return file;
      } on HttpStatusError catch (e) {
        if (e.status != 404) rethrow;
      }
    }
    // YAML Yugi is where the early ones come from, so it has no more to tell.
    final name = _wikiPictureOf(id) ?? (early ? null : await _lookUp(id));
    if (name == null) throw const ImageMissing();
    return standIn(id) ?? await _fetchFromWiki(name, stillNeeded);
  }

  File get _foundFile => File(childPath(_dir, 'found.json'));

  Map<int, String> _readFound() {
    try {
      if (!_foundFile.existsSync()) return {};
      final json = jsonDecode(_foundFile.readAsStringSync()) as Map;
      return {
        for (final MapEntry(:key, :value) in json.entries)
          int.parse(key as String): value as String,
      };
    } catch (e) {
      debugPrint('Found pictures are unreadable: $e');
      return {};
    }
  }

  Future<void> _saveFound() => writeAtomically(
    _foundFile,
    utf8.encode(
      jsonEncode({
        for (final MapEntry(:key, :value) in _found.entries) '$key': value,
      }),
    ),
  );

  /// Asks YAML Yugi for the picture of a card that is out for longer.
  Future<String?> _lookUp(int id) =>
      _lookUps[id] ??= id > 99999999 ? Future.value() : _askYamlYugi(id);

  Future<String?> _askYamlYugi(int id) async {
    try {
      final file = '${'$id'.padLeft(8, '0')}.json';
      final response = await _client
          .get(Uri.parse('$_yamlCards/$file'), headers: httpHeaders)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;
      final name = wikiPicture(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
      );
      if (name == null) return null;
      _found[id] = name;
      await _saveFound();
      return name;
    } catch (e) {
      debugPrint('No picture found for $id: $e');
      return null;
    }
  }

  /// Pictures of new cards say "SAMPLE" at first and are replaced later. Asks
  /// once a week whether that happened to a stored one.
  Future<void> renew(int id, CardImageSize size) async {
    final special = _special[id];
    if (special == null || special.early || !special.recent) return;
    final file = _file(id, size);
    final key = '${size.folder}/$id';
    if (_pending.containsKey(key) || !_renewing.add(key)) return;
    try {
      if (!await file.exists()) return;
      final storedAt = await file.lastModified();
      final now = DateTime.now();
      if (now.difference(storedAt) < const Duration(days: 7)) return;
      final response = await _gate.run(
        () => getPicture(
          _client,
          '$_images/$key.jpg',
          // A day of margin, as the clock of the phone can be off.
          since: storedAt.subtract(const Duration(days: 1)),
        ),
      );
      switch (response.statusCode) {
        case 200 when !_showsCardBack(response.bodyBytes):
          await writeAtomically(file, response.bodyBytes);
        case 304:
          await file.setLastModified(now);
      }
    } catch (e) {
      debugPrint('Image $key is not renewed: $e');
    } finally {
      _renewing.remove(key);
    }
  }

  final _renewing = <String>{};

  File _setFile(String code) =>
      File(childPath(Directory(childPath(_dir, 'sets')), '$code.jpg'));

  File? cachedSet(String code) {
    final file = _setFile(code);
    return file.existsSync() ? file : null;
  }

  /// Picture of the product whose codes start with [code]. Many have none,
  /// which is remembered for a week.
  Future<File> fetchSet(String code, {bool Function()? stillNeeded}) async {
    if (!_plainCode.hasMatch(code)) throw const ImageMissing();
    return _fetchOnce(
      'sets/$code',
      _setFile(code),
      stillNeeded,
      retryAfter: const Duration(days: 7),
    );
  }

  static final _plainCode = RegExp(r'^[A-Z0-9]+$');

  /// Fetches a picture, by default from YGOPRODeck. When there is none, that is
  /// remembered for as long as [retryAfter].
  Future<File> _fetchOnce(
    String key,
    File file,
    bool Function()? stillNeeded, {
    Duration retryAfter = const Duration(days: 1),
    Future<File> Function()? download,
    TaskGate? gate,
  }) async {
    final none = File('${file.path}.none');
    if (await none.exists()) {
      final since = DateTime.now().difference(await none.lastModified());
      if (since < retryAfter) throw const ImageMissing();
    }
    // Remembered as part of the job, so callers that share it do so once.
    return _fetch(key, file, stillNeeded, () async {
      try {
        return await (download ?? () => _download(key, file))();
      } on HttpStatusError catch (e) {
        if (e.status == 404) await writeAtomically(none, const []);
        rethrow;
      }
    }, gate ?? _gate);
  }

  /// Another caller may have been faster.
  static Future<void> _delete(File file) async {
    try {
      await file.delete();
    } on PathNotFoundException {
      return;
    }
  }

  static const _artwork = '.art';
  static const _wholeCard = '.card';

  Directory get _wikiFolder => Directory(childPath(_dir, 'wiki'));

  File _wikiFile(String name, {required bool artwork}) => File(
    childPath(_wikiFolder, '${_hash(name)}${artwork ? _artwork : _wholeCard}'),
  );

  static String _hash(String name) => '${md5.convert(utf8.encode(name))}';

  /// Pictures there lie in folders named after the hash of their name.
  Future<File> _fetchFromWiki(String name, bool Function()? stillNeeded) {
    final hash = _hash(name);
    return _fetchOnce(
      'wiki/$hash',
      _wikiFile(name, artwork: false),
      stillNeeded,
      download: () => _downloadFromWiki(name, hash),
      gate: _wikiGate,
    );
  }

  Future<File> _downloadFromWiki(String name, String hash) async {
    final closed = _wikiClosedUntil;
    if (closed != null && DateTime.now().isBefore(closed)) {
      throw const ImageMissing();
    }
    if (_wikiAskedAt case final last?) {
      final wait = wikiPace - DateTime.now().difference(last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    _wikiAskedAt = DateTime.now();
    final response = await _client
        .get(
          Uri.https(
            'img.yugipedia.com',
            '/${hash[0]}/${hash.substring(0, 2)}/$name',
          ),
          headers: httpHeaders,
        )
        .timeout(const Duration(seconds: 30));
    final status = response.statusCode;
    if (status == 403 || status == 429) {
      _wikiClosedUntil = DateTime.now().add(const Duration(hours: 6));
      throw const ImageMissing();
    }
    if (status != 200) throw HttpStatusError(status);
    final bytes = response.bodyBytes;
    final shape = _shapeOf(bytes);
    if (shape == null) throw const ImageMissing();
    // Cards are 0.69 times as wide as high. Artworks are square.
    final file = _wikiFile(name, artwork: shape > 0.85);
    await writeAtomically(file, bytes);
    return file;
  }

  /// Width divided by height. null when this is no picture.
  static double? _shapeOf(Uint8List bytes) {
    if (bytes.length < 24) return null;
    final data = ByteData.sublistView(bytes);
    return switch (data.getUint32(0)) {
      0x89504E47 => data.getUint32(16) / data.getUint32(20), // PNG
      final start when start >> 8 == 0xFFD8FF => 0, // JPEG: card scans
      _ => null,
    };
  }

  Future<void> _dropStandIn(int id) async {
    final name = _wikiPictureOf(id);
    if (name == null) return;
    for (final artwork in [false, true]) {
      await _delete(_wikiFile(name, artwork: artwork));
    }
    if (_found.remove(id) != null) await _saveFound();
  }

  /// Better pictures get another name on the wiki. The former one can go.
  Future<void> _dropOldStandIns() async {
    try {
      if (!await _wikiFolder.exists()) return;
      final used = {
        ..._found.values.map(_hash),
        for (final card in _special.values)
          if (card.wikiPicture case final name?) _hash(name),
      };
      await for (final file in _wikiFolder.list()) {
        final name = p.basename(file.path).split('.').first;
        if (!used.contains(name) && !_pending.containsKey('wiki/$name')) {
          await _delete(File(file.path));
        }
      }
    } on FileSystemException catch (e) {
      debugPrint('Old pictures stay: $e');
    }
  }

  Future<File> _fetch(
    String key,
    File file,
    bool Function()? stillNeeded,
    Future<File> Function() download,
    TaskGate gate,
  ) {
    final needed = stillNeeded ?? () => true;
    final running = _pending[key];
    if (running != null) {
      running.neededBy.add(needed);
      return running.result;
    }
    final failed = _failedAt[key];
    if (failed != null &&
        DateTime.now().difference(failed) < const Duration(seconds: 30)) {
      return Future.error(const HttpException('Image failed recently'));
    }
    final job = _Job()..neededBy.add(needed);
    // Listed before it starts and unlisted before it ends: a caller must never
    // be handed a job that is already over.
    _pending[key] = job;
    return job.result = gate.run(() async {
      try {
        if (!job.neededBy.any((needed) => needed())) throw const ImageSkipped();
        if (await file.exists()) return file;
        final result = await download();
        _failedAt.remove(key);
        return result;
      } on ImageSkipped {
        rethrow;
      } catch (e) {
        // That there is none is remembered on its own, see [_fetchOnce].
        final none = e is HttpStatusError && e.status == 404;
        if (!none) _failedAt[key] = DateTime.now();
        rethrow;
      } finally {
        _pending.remove(key);
      }
    });
  }

  Future<File> _download(String key, File file) async {
    final response = await getPicture(_client, '$_images/$key.jpg');
    if (response.statusCode != 200) throw HttpStatusError(response.statusCode);
    final bytes = response.bodyBytes;
    if (_showsCardBack(bytes)) throw const ImageMissing();
    await writeAtomically(file, bytes);
    return file;
  }

  /// Cards whose image is on the device, found by listing the folder once.
  Future<Set<int>> storedIds(CardImageSize size) async {
    final folder = Directory(childPath(_dir, size.folder));
    final names = await folder.exists()
        ? await folder.list().map((e) => p.basename(e.path)).toList()
        : const <String>[];
    return {
      for (final id in [..._special.keys, ..._found.keys])
        if (standIn(id) != null) id,
      for (final name in names)
        if (name.endsWith('.jpg'))
          ?int.tryParse(name.substring(0, name.length - 4)),
    };
  }

  /// Lets images that just failed be asked for again at once.
  void forgetFailures() => _failedAt.clear();

  Future<int> size() async => await directorySize(_dir) + await picturesSize();
  Future<void> clear() async {
    // Downloads that are still running would write into the folder.
    await Future.wait([
      for (final job in _pending.values.toList())
        job.result.then<void>((_) {}, onError: (_) {}),
    ]);
    await clearDirectory(_dir);
    await forgetPictures();
    _found.clear();
    _lookUps.clear();
  }
}

class _Job {
  final neededBy = <bool Function()>[];
  late final Future<File> result;
}

class _Special {
  const _Special({this.wikiPicture, required this.early, required this.recent});

  /// Name of its picture on the wiki.
  final String? wikiPicture;

  /// YGOPRODeck does not have the card.
  final bool early;

  /// Its picture can still change.
  final bool recent;
}

/// There is no picture so far.
class ImageMissing extends HttpStatusError {
  const ImageMissing() : super(404);
}

/// Nobody needed the image any more when its turn came.
class ImageSkipped implements Exception {
  const ImageSkipped();
}
