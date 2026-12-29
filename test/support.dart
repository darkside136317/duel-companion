import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/data/code_repository.dart';
import 'package:duel_companion/data/set_source.dart';
import 'package:duel_companion/models/card.dart';
import 'package:flutter/services.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Real YGOPRODeck cards, passed through the same steps as in the app.
final List<YgoCard> cards = [
  for (final raw in jsonDecode(fixture('api_cards.json'))['data'] as List)
    YgoCard.fromSlim(
      jsonDecode(jsonEncode(slimFromApi(raw as Map<String, dynamic>)))
          as Map<String, dynamic>,
    ),
];

YgoCard named(String name) => cards.firstWhere((c) => c.name == name);

YgoCard? lookup(int id) =>
    cards.where((c) => c.id == id || c.alternateIds.contains(id)).firstOrNull;

YgoCard? lookupName(String name) =>
    cards.where((c) => c.name == name).firstOrNull;

/// The real codes of the cards above, in place of the full lists.
class CodeAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final name = switch (key) {
      codesAsset => 'card_codes.json',
      extrasAsset => 'card_extras.json',
      _ => throw StateError('Unexpected asset $key'),
    };
    final bytes = gzip.encode(utf8.encode(fixture(name)));
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

/// A white picture of this size, with a valid header.
Uint8List png(int width, int height) {
  List<int> number(int n) => [
    n >> 24 & 255,
    n >> 16 & 255,
    n >> 8 & 255,
    n & 255,
  ];
  int crc(List<int> bytes) {
    var c = 0xffffffff;
    for (final byte in bytes) {
      c ^= byte;
      for (var i = 0; i < 8; i++) {
        c = c & 1 == 1 ? 0xedb88320 ^ (c >> 1) : c >> 1;
      }
    }
    return c ^ 0xffffffff;
  }

  List<int> chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    return [...number(data.length), ...body, ...number(crc(body))];
  }

  final row = [0, for (var i = 0; i < width; i++) 255];
  return Uint8List.fromList([
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, //
    ...chunk('IHDR', [...number(width), ...number(height), 8, 0, 0, 0, 0]),
    ...chunk('IDAT', zlib.encode([for (var i = 0; i < height; i++) ...row])),
    ...chunk('IEND', []),
  ]);
}
