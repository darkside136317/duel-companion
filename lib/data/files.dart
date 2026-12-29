import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:path/path.dart' as p;

const httpHeaders = {'User-Agent': 'DuelCompanion/1.0'};

/// The server answered with something other than 200.
class HttpStatusError implements Exception {
  const HttpStatusError(this.status);
  final int status;

  @override
  String toString() => 'HTTP $status';
}

int _tempCounter = 0;

/// Writes to a temporary file first, so a crash never leaves half a file.
Future<void> writeAtomically(File target, List<int> bytes) async {
  await target.parent.create(recursive: true);
  final temp = File('${target.path}.${_tempCounter++}.tmp');
  await temp.writeAsBytes(bytes, flush: true);
  await temp.rename(target.path);
}

Future<int> directorySize(Directory dir) async {
  if (!await dir.exists()) return 0;
  var total = 0;
  await for (final entry in dir.list(recursive: true)) {
    if (entry is! File) continue;
    try {
      total += await entry.length();
    } on FileSystemException {
      // A temporary file that got its final name meanwhile.
    }
  }
  return total;
}

Future<void> clearDirectory(Directory dir) async {
  if (await dir.exists()) await dir.delete(recursive: true);
}

String childPath(Directory dir, String name) => p.join(dir.path, name);

/// Lets at most [limit] tasks run at the same time.
class TaskGate {
  TaskGate(this.limit);
  final int limit;
  int _running = 0;
  final _waiting = Queue<Completer<void>>();

  Future<T> run<T>(Future<T> Function() task) async {
    if (_running >= limit) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future; // The finishing task hands over its slot.
    } else {
      _running++;
    }
    try {
      return await task();
    } finally {
      if (_waiting.isEmpty) {
        _running--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }
}
