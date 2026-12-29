import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:path_provider/path_provider.dart';

export 'dart:io'
    show
        Directory,
        File,
        FileSystemException,
        HttpException,
        PathNotFoundException;

Future<Directory> appFolder() => getApplicationSupportDirectory();

/// Whether the system deletes what the app stored when it is not used.
bool get mayLoseData => false;

int _tempCounter = 0;

/// Writes to a temporary file first, so a crash never leaves half a file.
Future<void> writeAtomically(File target, List<int> bytes) async {
  await target.parent.create(recursive: true);
  final temp = File('${target.path}.${_tempCounter++}.tmp');
  await temp.writeAsBytes(bytes, flush: true);
  await temp.rename(target.path);
}

/// Runs [task] where it does not hold up the screen.
Future<T> inBackground<T>(FutureOr<T> Function() task) => Isolate.run(task);

/// For long loops in such a task: something to wait for when the screen needs
/// its turn. Never the case here, as the task runs elsewhere.
Future<void>? pause() => null;

Future<List<int>> gunzip(List<int> bytes) async => gzip.decode(bytes);
