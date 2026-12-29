import 'package:http/http.dart' as http;

import 'files.dart';

/// Newest revision of the YGOResources database when this was written.
const knownRevision = 33733;

/// The newest revision of the YGOResources database, which is [since] or later.
///
/// Its server names it in a header, but does not let web pages see that one. So
/// they search: the manifest of a revision is null when nothing came after it.
Future<int> latestRevision(
  http.Response answer,
  int since,
  Future<http.Response> Function(int revision) manifest,
) async {
  final named = int.tryParse(answer.headers['x-cache-revision'] ?? '');
  if (named != null) return named;
  if (_nothingNew(answer)) return since;

  Future<bool> isLatest(int revision) async =>
      _nothingNew(await manifest(revision));

  var low = since + 1;
  var step = 32;
  while (!await isLatest(low + step)) {
    low += step + 1;
    step *= 2;
  }
  var high = low + step;
  while (low < high) {
    final middle = (low + high) ~/ 2;
    if (await isLatest(middle)) {
      high = middle;
    } else {
      low = middle + 1;
    }
  }
  return high;
}

bool _nothingNew(http.Response answer) {
  if (answer.statusCode != 200) throw HttpStatusError(answer.statusCode);
  return answer.body.trim() == 'null';
}
