import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/image_store.dart';
import '../logic/set_catalog.dart';
import '../models/game_format.dart';
import 'common.dart';

/// One colour for each region, wherever sets are shown.
Color regionColor(GameFormat region) => switch (region) {
  GameFormat.tcg => const Color(0xFF1F5FA8),
  GameFormat.ocg => const Color(0xFFB3392F),
  GameFormat.ae => const Color(0xFF2E7D4F),
};

class RegionBadge extends StatelessWidget {
  const RegionBadge(this.region, {super.key});
  final GameFormat region;

  @override
  Widget build(BuildContext context) =>
      TagLabel(region.label, color: regionColor(region), onColor: Colors.white);
}

/// A short word on a coloured background.
class TagLabel extends StatelessWidget {
  const TagLabel(
    this.text, {
    super.key,
    required this.color,
    required this.onColor,
  });
  final String text;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      maxLines: 1,
      style: context.text.labelSmall?.copyWith(
        color: onColor,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// Picture of the pack or box, or its code where there is no picture.
class SetImage extends StatefulWidget {
  const SetImage(this.set, {super.key});
  final CardSet set;

  @override
  State<SetImage> createState() => _SetImageState();
}

class _SetImageState extends State<SetImage> {
  File? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SetImage old) {
    super.didUpdateWidget(old);
    if (old.set.code != widget.set.code) {
      _file = null;
      _load();
    }
  }

  Future<void> _load() async {
    final store = context.read<ImageStore>();
    final code = widget.set.code;
    bool current() => mounted && widget.set.code == code;
    _file = store.cachedSet(code);
    if (_file != null) return;
    // Wait a moment, so flinging through a list does not queue every image.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!current()) return;
    try {
      final file = await store.fetchSet(code, stillNeeded: current);
      if (current()) setState(() => _file = file);
    } catch (_) {
      // Offline, scrolled past, or there is none: the code stays.
    }
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerHighest,
        border: Border(
          bottom: BorderSide(color: regionColor(widget.set.region), width: 3),
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(4),
      child: ExcludeSemantics(
        child: FittedBox(
          child: Text(
            widget.set.code,
            textScaler: TextScaler.noScaling,
            style: context.text.labelMedium,
          ),
        ),
      ),
    );
    final file = _file;
    return file == null
        ? placeholder
        : Image.file(
            file,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => placeholder,
          );
  }
}
