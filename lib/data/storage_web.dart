import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// Files that are needed at once, so their contents stay in memory.
const _keptInMemory = {'/images/found.json'};

Future<Directory> appFolder() async {
  await _disk.open();
  return const Directory('/');
}

/// Safari does so after seven days, unless the page is on the home screen.
bool get mayLoseData =>
    defaultTargetPlatform == TargetPlatform.iOS &&
    !web.window.matchMedia('(display-mode: standalone)').matches;

/// The database writes a file completely or not at all.
Future<void> writeAtomically(File target, List<int> bytes) =>
    target.writeAsBytes(bytes);

/// Browsers have no isolates, so [task] should [pause] when it takes long.
Future<T> inBackground<T>(FutureOr<T> Function() task) async {
  await _nextTurn();
  return task();
}

/// For long loops in such a task: something to wait for when the screen needs
/// its turn.
Future<void>? pause() => _busy.elapsedMilliseconds < 12 ? null : _nextTurn();

final _busy = Stopwatch()..start();

Future<void> _nextTurn() async {
  await Future<void>.delayed(const Duration(milliseconds: 1));
  _busy.reset();
}

Future<List<int>> gunzip(List<int> bytes) async {
  // Some servers have unpacked it already.
  if (bytes.length < 2 || bytes[0] != 0x1f || bytes[1] != 0x8b) return bytes;
  final packed = web.Blob([_ownBuffer(bytes).toJS].toJS).stream();
  final unpacked = packed.pipeThrough(
    web.DecompressionStream('gzip') as web.ReadableWritablePair,
  );
  final buffer = await web.Response(unpacked).arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}

/// A view would take the whole buffer behind it along.
Uint8List _ownBuffer(List<int> bytes) =>
    bytes is Uint8List && bytes.lengthInBytes == bytes.buffer.lengthInBytes
    ? bytes
    : Uint8List.fromList(bytes);

class FileSystemException implements Exception {
  const FileSystemException([this.message = '', this.path = '']);
  final String message;
  final String? path;

  @override
  String toString() => '$runtimeType: $message, path = $path';
}

class PathNotFoundException extends FileSystemException {
  const PathNotFoundException(String path) : super('Not found', path);
}

class HttpException implements Exception {
  const HttpException(this.message, {this.uri});
  final String message;
  final Uri? uri;

  @override
  String toString() => 'HttpException: $message, uri = $uri';
}

sealed class FileSystemEntity {
  const FileSystemEntity(this.path);
  final String path;
}

class Directory extends FileSystemEntity {
  const Directory(super.path);

  Iterable<String> get _files {
    final start = path.endsWith('/') ? path : '$path/';
    return _disk.info.keys.where((name) => name.startsWith(start));
  }

  Future<bool> exists() async => _files.isNotEmpty;

  /// Files directly in here. With [recursive], those in folders below as well.
  Stream<FileSystemEntity> list({bool recursive = false}) {
    final start = path.endsWith('/') ? path.length : path.length + 1;
    return Stream.fromIterable([
      for (final name in _files)
        if (recursive || !name.contains('/', start)) File(name),
    ]);
  }

  Future<void> delete({bool recursive = false}) =>
      _disk.delete(_files.toList());
}

class File extends FileSystemEntity {
  const File(super.path);

  _Info get _info => _disk.info[path] ?? (throw PathNotFoundException(path));

  bool existsSync() => _disk.info.containsKey(path);
  Future<bool> exists() async => existsSync();
  Future<int> length() async => _info.size;
  ({int size}) statSync() => (size: _info.size);
  Future<DateTime> lastModified() async => _info.modified;

  Future<Uint8List> readAsBytes() async {
    _info;
    return _disk.read(path);
  }

  Future<String> readAsString() async => utf8.decode(await readAsBytes());

  Uint8List readAsBytesSync() =>
      _disk.memory[path] ??
      (throw FileSystemException('Only readable with some delay', path));
  String readAsStringSync() => utf8.decode(readAsBytesSync());

  Future<File> writeAsBytes(List<int> bytes) async {
    await _disk.write(path, _ownBuffer(bytes), DateTime.now());
    return this;
  }

  Future<void> setLastModified(DateTime time) =>
      _disk.touch(path, _Info(_info.size, time));

  Future<File> rename(String newPath) async {
    await _disk.write(newPath, await readAsBytes(), _info.modified);
    await _disk.delete([path]);
    return File(newPath);
  }

  Future<void> delete() async {
    _info;
    await _disk.delete([path]);
  }
}

class _Info {
  const _Info(this.size, this.modified);
  final int size;
  final DateTime modified;

  JSAny get _stored => [size.toJS, modified.millisecondsSinceEpoch.toJS].toJS;

  factory _Info._read(JSAny stored) {
    final [size, modified] = (stored as JSArray<JSNumber>).toDart;
    return _Info(
      size.toDartInt,
      DateTime.fromMillisecondsSinceEpoch(modified.toDartInt),
    );
  }
}

final _disk = _Disk();

/// Files in IndexedDB. What there is stays in memory, the contents do not.
class _Disk {
  static const _name = 'duel_companion';
  static const _infoStore = 'info';
  static const _contentStore = 'content';

  final info = <String, _Info>{};
  final memory = <String, Uint8List>{};
  Future<web.IDBDatabase>? _database;

  /// Set when the browser offers no database, as some do in private windows.
  /// Everything then lasts until the page is closed.
  Map<String, Uint8List>? _fallback;

  Future<void> open() async {
    try {
      await _use('readonly', (store) async {
        final all = store(_infoStore);
        final (names, stored) = await (
          all.getAllKeys().done,
          all.getAll().done,
        ).wait;
        final values = (stored! as JSArray<JSAny>).toDart;
        info.clear();
        for (final (i, name) in (names! as JSArray<JSString>).toDart.indexed) {
          info[name.toDart] = _Info._read(values[i]);
        }
      });
      for (final path in _keptInMemory) {
        if (info.containsKey(path)) memory[path] = await read(path);
      }
    } catch (e) {
      debugPrint('Nothing can be stored: $e');
      _fallback = {};
    }
  }

  Future<Uint8List> read(String path) async {
    if (memory[path] ?? _fallback?[path] case final bytes?) return bytes;
    final bytes = await _use(
      'readonly',
      (store) => store(_contentStore).get(path.toJS).done,
    );
    if (bytes == null) throw PathNotFoundException(path);
    return (bytes as JSUint8Array).toDart;
  }

  Future<void> write(String path, Uint8List bytes, DateTime modified) async {
    final entry = _Info(bytes.length, modified);
    if (_fallback case final files?) {
      files[path] = bytes;
    } else {
      await _use('readwrite', (store) async {
        store(_contentStore).put(bytes.toJS, path.toJS);
        store(_infoStore).put(entry._stored, path.toJS);
      });
    }
    info[path] = entry;
    if (_keptInMemory.contains(path)) memory[path] = bytes;
  }

  Future<void> touch(String path, _Info entry) async {
    if (_fallback == null) {
      await _use('readwrite', (store) async {
        store(_infoStore).put(entry._stored, path.toJS);
      });
    }
    info[path] = entry;
  }

  Future<void> delete(List<String> paths) async {
    if (_fallback case final files?) {
      paths.forEach(files.remove);
    } else {
      await _use('readwrite', (store) async {
        for (final path in paths) {
          store(_contentStore).delete(path.toJS);
          store(_infoStore).delete(path.toJS);
        }
      });
    }
    paths.forEach(info.remove);
    paths.forEach(memory.remove);
  }

  /// Runs [action] as one transaction. It must not wait for anything but
  /// requests to the stores it is given.
  Future<T> _use<T>(
    String mode,
    Future<T> Function(web.IDBObjectStore Function(String name) store) action,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final database = await (_database ??= _open());
        final transaction = database.transaction(
          [_infoStore.toJS, _contentStore.toJS].toJS,
          mode,
        );
        final end = Completer<void>();
        void fail(web.Event _) {
          if (end.isCompleted) return;
          end.completeError(
            FileSystemException(transaction.error?.message ?? 'Aborted'),
          );
        }

        transaction
          ..oncomplete = ((web.Event _) => end.complete()).toJS
          ..onerror = fail.toJS
          ..onabort = fail.toJS;
        final (result, _) = await (
          action((name) => transaction.objectStore(name)),
          end.future,
        ).wait;
        return result;
      } catch (e) {
        // Safari drops the connection of pages that were in the background.
        _database = null;
        if (attempt > 0) throw FileSystemException('$e');
      }
    }
  }

  Future<web.IDBDatabase> _open() async {
    final request = web.window.indexedDB.open(_name, 1);
    request.onupgradeneeded = ((web.Event _) {
      final database = request.result! as web.IDBDatabase;
      database.createObjectStore(_infoStore);
      database.createObjectStore(_contentStore);
    }).toJS;
    return (await request.done)! as web.IDBDatabase;
  }
}

extension on web.IDBRequest {
  Future<JSAny?> get done {
    final completer = Completer<JSAny?>();
    onsuccess = ((web.Event _) => completer.complete(result)).toJS;
    onerror = ((web.Event _) => completer.completeError(
      FileSystemException(error?.message ?? 'Failed'),
    )).toJS;
    return completer.future;
  }
}
