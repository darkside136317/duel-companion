import 'dart:io';

import 'package:flutter/material.dart';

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
  Widget build(BuildContext context) => Image.file(
    file,
    fit: fit,
    gaplessPlayback: true,
    semanticLabel: label,
    excludeFromSemantics: label == null,
    errorBuilder: (_, _, _) => orElse,
  );
}
