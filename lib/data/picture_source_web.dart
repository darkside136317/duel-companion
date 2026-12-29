import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// Also read by `web/sw.js`, which answers with these pictures.
const _cacheName = 'pictures';

/// Width and height of the card back that YGOPRODeck hands out for some cards
/// it has no picture of. Real pictures are 268 or 813 pixels wide.
const _cardBack = (930, 1350);

const _timeout = Duration(seconds: 30);

/// Averages, as the browser does not tell how large these pictures are.
const _smallBytes = 27400;
const _fullBytes = 150000;

/// Whether there can be room for the pictures of all cards. Chrome counts each
/// of them as some 7 MB, as it hides the true size from the page.
bool get allPicturesFit => web.window.navigator.vendor.startsWith('Apple');

bool _full = false;

/// The browser had no room for a picture.
bool get picturesFull => _full;

/// Decks and card data share the room with the pictures, so some stays free.
Future<bool> _hasRoom() async {
  try {
    final room = await web.window.navigator.storage.estimate().toDart;
    return room.usage < room.quota * 0.8;
  } catch (_) {
    return true; // Older browsers do not tell.
  }
}

Future<web.Cache?> _cache() async {
  try {
    return await web.window.caches.open(_cacheName).toDart;
  } catch (e) {
    debugPrint('Pictures cannot be kept: $e');
    return null;
  }
}

/// Puts the picture at [url] in the browser's cache, again if [since] is set.
/// The answer has the status, but nobody can read the picture.
Future<http.Response> getPicture(
  http.Client client,
  String url, {
  DateTime? since,
}) async {
  final cache = await _cache();
  if (since != null || await cache?.match(url.toJS).toDart == null) {
    // Throws without a connection. All else, even an error, looks the same.
    final response = await web.window
        .fetch(
          url.toJS,
          web.RequestInit(
            mode: 'no-cors',
            credentials: 'omit',
            cache: since == null ? 'default' : 'reload',
          ),
        )
        .toDart
        .timeout(_timeout);
    try {
      _full = !await _hasRoom();
      if (!_full) await cache?.put(url.toJS, response).toDart;
    } catch (e) {
      debugPrint('No room for $url: $e');
      _full = true;
    }
  }
  // Trying to show it tells whether it is a picture.
  final picture = web.HTMLImageElement()..src = url;
  var found = true;
  try {
    await picture.decode().toDart.timeout(_timeout);
    found = (picture.naturalWidth, picture.naturalHeight) != _cardBack;
  } catch (_) {
    found = false;
  }
  if (found) return http.Response('', 200);
  await cache?.delete(url.toJS).toDart;
  return http.Response('', 404);
}

Future<int> picturesSize() async {
  final kept = await (await _cache())?.keys().toDart;
  return [
    for (final request in kept?.toDart ?? const <web.Request>[])
      request.url.contains('/cards/') ? _fullBytes : _smallBytes,
  ].fold<int>(0, (sum, size) => sum + size);
}

Future<void> forgetPictures() async {
  _full = false;
  try {
    await web.window.caches.delete(_cacheName).toDart;
  } catch (e) {
    debugPrint('Pictures stay: $e');
  }
}
