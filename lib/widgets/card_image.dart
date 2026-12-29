import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/image_store.dart';
import '../models/card.dart';
import 'common.dart';

const cardAspectRatio = 813 / 1185;

/// Card art from the image store. Shows the name until the image is there.
class CardImage extends StatefulWidget {
  const CardImage(
    this.card, {
    super.key,
    this.size = CardImageSize.small,
    this.showName = true,
  });

  final YgoCard card;
  final CardImageSize size;
  final bool showName;

  @override
  State<CardImage> createState() => _CardImageState();
}

class _CardImageState extends State<CardImage> {
  File? _file;
  File? _preview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CardImage old) {
    super.didUpdateWidget(old);
    if (old.card.id != widget.card.id ||
        old.card.early != widget.card.early ||
        old.card.wikiPicture != widget.card.wikiPicture ||
        old.size != widget.size) {
      _file = _preview = null;
      _load();
    }
  }

  Future<void> _load() async {
    final store = context.read<ImageStore>();
    final id = widget.card.id;
    final size = widget.size;
    bool current() => mounted && widget.card.id == id && widget.size == size;

    _file = store.cached(id, size);
    if (_file != null) {
      store.renew(id, size); // Seen the next time the card is shown.
      return;
    }
    // The small picture stands in for the large one, for good when offline. A
    // new card may still have the one from before YGOPRODeck knew it.
    if (size == CardImageSize.full) {
      _preview = store.cached(id, CardImageSize.small);
    }
    _preview ??= store.standIn(id);
    // Wait a moment, so flinging through a list does not queue every image.
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!current()) return;
    try {
      final file = await store.fetch(id, size, stillNeeded: current);
      if (current()) setState(() => _file = file);
    } catch (_) {
      // Offline, or scrolled past: the placeholder stays.
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = _file ?? _preview;
    final color = frameColor(widget.card);
    final onColor = color.computeLuminance() > 0.4
        ? Colors.black
        : Colors.white;
    return AspectRatio(
      aspectRatio: cardAspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: file != null && ImageStore.isArtwork(file)
            ? _Artwork(
                file,
                name: widget.card.name,
                showName: widget.showName,
                color: color,
                onColor: onColor,
              )
            : file != null
            ? Image.file(
                file,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                semanticLabel: widget.card.name,
                errorBuilder: (_, _, _) => ColoredBox(color: color),
              )
            : Container(
                color: color,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(3),
                child: widget.showName
                    ? Text(
                        widget.card.name,
                        textAlign: TextAlign.center,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontSize: 9, color: onColor),
                      )
                    : null,
              ),
      ),
    );
  }
}

/// Just the artwork is known so far, so it goes where it is on a card.
class _Artwork extends StatelessWidget {
  const _Artwork(
    this.file, {
    required this.name,
    required this.showName,
    required this.color,
    required this.onColor,
  });
  final File file;
  final String name;
  final bool showName;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      return Container(
        color: color,
        padding: EdgeInsets.symmetric(
          horizontal: width * 0.1,
          vertical: width * 0.05,
        ),
        child: Column(
          children: [
            SizedBox(
              height: width * 0.22,
              child: showName
                  ? Center(
                      child: Text(
                        name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: width * 0.08,
                          height: 1.15,
                          color: onColor,
                        ),
                      ),
                    )
                  : null,
            ),
            AspectRatio(
              aspectRatio: 1,
              child: Image.file(
                file,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                semanticLabel: name,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      );
    },
  );
}
