import 'dart:convert';
import 'dart:io';

import 'package:duel_companion/models/card.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  test('tools/build_data.py writes the same format as the app', () {
    final out = Directory.systemTemp.createTempSync('duel_companion_data');
    addTearDown(() => out.deleteSync(recursive: true));
    final run = Process.runSync('python', [
      'tools/build_data.py',
      out.path,
      '--source',
      'test/fixtures/api_cards.json',
    ]);
    expect(run.exitCode, 0, reason: '${run.stderr}');
    final bytes = File('${out.path}/cards.json.gz').readAsBytesSync();
    final built = jsonDecode(utf8.decode(gzip.decode(bytes)));
    final raw = jsonDecode(fixture('api_cards.json'))['data'] as List;
    expect(built['sets'], setNamesFromApi(raw));
    expect(built['sets'], isNotEmpty);
    expect(built['schema'], slimSchema);
    expect(built['cards'], [
      for (final raw in jsonDecode(fixture('api_cards.json'))['data'] as List)
        slimFromApi(raw as Map<String, dynamic>),
    ]);
  });
}
