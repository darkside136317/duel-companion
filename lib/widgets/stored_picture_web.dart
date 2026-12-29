import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/image_store.dart';
import '../data/storage.dart';

class StoredPicture extends StatelessWidget {
  const StoredPicture(
    this.file, {
    super.key,
    required this.fit,
    this.label,
    required this.orElse,
  });
  final File file;
  final BoxFit fit;

  /// What it shows. Without one, screen readers skip it.
  final String? label;

  /// Shown when the file is no picture.
  final Widget orElse;

  @override
  Widget build(BuildContext context) => Image(
    image: ImageStore.isStandIn(file)
        ? _FilePicture(file.path)
        // The page may not read these, so the browser itself shows them.
        : NetworkImage(
            ImageStore.source(file),
            webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
          ),
    fit: fit,
    gaplessPlayback: true,
    semanticLabel: label,
    excludeFromSemantics: label == null,
    errorBuilder: (_, _, _) => orElse,
  );
}

@immutable
class _FilePicture extends ImageProvider<_FilePicture> {
  const _FilePicture(this.path);
  final String path;

  @override
  Future<_FilePicture> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _FilePicture key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: File(
      path,
    ).readAsBytes().then(ui.ImmutableBuffer.fromUint8List).then(decode),
    scale: 1,
    debugLabel: path,
  );

  @override
  bool operator ==(Object other) => other is _FilePicture && other.path == path;

  @override
  int get hashCode => path.hashCode;
}
