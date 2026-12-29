import 'package:flutter/foundation.dart';

import 'files.dart';
import 'image_store.dart';
import 'keep_awake.dart';
import 'picture_source.dart';

enum DownloadProblem { offline, blocked, storage }

/// Fetches the small image of every card, for use without a connection.
///
/// Images already on the device are skipped, so it can stop at any time and
/// carry on later.
class ImageDownloader extends ChangeNotifier {
  ImageDownloader(this._store, {this.pace = const Duration(milliseconds: 400)});

  final ImageStore _store;

  /// Least time one worker spends on an image. Five workers then stay well
  /// below the 20 requests a second at which YGOPRODeck blocks a device.
  final Duration pace;
  static const _workers = 5;

  /// Average of 90 images picked at random on 2026-12-25.
  static const averageBytes = 27400;

  int total = 0;
  int done = 0;
  int failed = 0;
  DownloadProblem? problem;

  int _fetched = 0;
  int _failuresInARow = 0;
  final _time = Stopwatch();

  /// Identifies the current run, so one that was stopped cannot disturb the next.
  Object? _run;
  List<int> _wanted = const [];

  bool get running => _run != null;
  int get remaining => total - done;

  /// null until there is enough to judge by.
  Duration? get timeLeft =>
      _fetched < 20 ? null : _time.elapsed * ((remaining - failed) / _fetched);

  /// Counts what is stored already.
  Future<void> measure(List<int> ids) async {
    if (running) return;
    final stored = await _store.storedIds(CardImageSize.small);
    if (running) return;
    total = ids.length;
    done = ids.where(stored.contains).length;
    notifyListeners();
  }

  Future<void> start(List<int> ids) async {
    if (running) return;
    final run = _run = Object();
    problem = null;
    failed = _fetched = _failuresInARow = 0;
    _wanted = ids;
    _store.forgetFailures();
    keepAwake(this, true);
    notifyListeners();
    try {
      final stored = await _store.storedIds(CardImageSize.small);
      final missing = ids.where((id) => !stored.contains(id)).toList();
      if (!identical(run, _run)) return;
      total = ids.length;
      done = total - missing.length;
      notifyListeners();
      _time
        ..reset()
        ..start();
      final queue = missing.iterator;
      await Future.wait([
        for (var i = 0; i < _workers; i++)
          () async {
            while (identical(run, _run) && queue.moveNext()) {
              await Future.wait([
                _fetch(queue.current, run),
                Future<void>.delayed(pace),
              ]);
            }
          }(),
      ]);
    } finally {
      if (identical(run, _run)) stop();
    }
  }

  void stop() {
    _run = null;
    _time.stop();
    keepAwake(this, false);
    notifyListeners();
  }

  /// Goes on after the connection was lost, as happens in the background.
  void resume() {
    if (!running && problem == DownloadProblem.offline) start(_wanted);
  }

  Future<void> _fetch(int id, Object run) async {
    bool current() => identical(run, _run);
    try {
      await _store.fetch(id, CardImageSize.small, stillNeeded: current);
      if (picturesFull) throw const FileSystemException('No room');
      if (!current()) return;
      done++;
      _fetched++;
      _failuresInARow = 0;
    } on ImageSkipped {
      return;
    } catch (e) {
      if (!current()) return;
      _failed(e);
    }
    notifyListeners();
  }

  void _failed(Object error) {
    failed++;
    final reason = switch (error) {
      HttpStatusError(status: 403 || 429) => DownloadProblem.blocked,
      // One missing picture says nothing about the others.
      HttpStatusError(status: 404) => null,
      FileSystemException() => DownloadProblem.storage,
      _ => ++_failuresInARow >= 10 ? DownloadProblem.offline : null,
    };
    if (reason == null) return;
    problem = reason;
    stop();
  }
}
