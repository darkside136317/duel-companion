import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/card_repository.dart';
import '../../data/deck_repository.dart';
import '../../data/settings.dart';
import '../../data/storage.dart';
import '../../logic/ydk_codec.dart';
import '../../models/deck.dart';
import '../../widgets/common.dart';

const _maxDeckFileBytes = 1024 * 1024;

String _fileName(Deck deck) {
  final safe = deck.name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_');
  return '${safe.trim().isEmpty ? 'deck' : safe.trim()}.ydk';
}

/// Lets the user pick a `.ydk` file. Returns the new deck, if any.
Future<Deck?> importDeck(BuildContext context) async {
  final l = context.l10n;
  final cards = context.read<CardRepository>();
  final decks = context.read<DeckRepository>();
  final format = context.read<Settings>().format;
  try {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    final size = await file.length();
    if (size != null && size > _maxDeckFileBytes) {
      if (context.mounted) context.toast(l.importEmpty);
      return null;
    }
    final text = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    final result = parseYdk(text, cards.byId);
    if (result.isEmpty) {
      if (context.mounted) context.toast(l.importEmpty);
      return null;
    }
    final deck = await decks.create(
      p.basenameWithoutExtension(file.name),
      format,
      main: result.main,
      extra: result.extra,
      side: result.side,
    );
    if (result.unknown.isNotEmpty && context.mounted) {
      context.toast(l.importUnknown(result.unknown.length));
    }
    return deck;
  } catch (e) {
    debugPrint('Import failed: $e');
    if (context.mounted) context.toast(l.importFailed);
    return null;
  }
}

Future<void> shareDeck(BuildContext context, Deck deck) async {
  try {
    final name = _fileName(deck);
    final bytes = utf8.encode(writeYdk(deck));
    final XFile file;
    if (kIsWeb) {
      file = XFile.fromData(bytes, name: name, mimeType: 'text/plain');
    } else {
      final folder = await getTemporaryDirectory();
      file = XFile(p.join(folder.path, name));
      await writeAtomically(File(file.path), bytes);
    }
    await SharePlus.instance.share(ShareParams(files: [file]));
  } catch (e) {
    debugPrint('Share failed: $e');
    if (context.mounted) context.toast(context.l10n.exportFailed);
  }
}

Future<void> saveDeckFile(BuildContext context, Deck deck) async {
  try {
    final uri = await FilePicker.saveFile(
      fileName: _fileName(deck),
      bytes: Uint8List.fromList(utf8.encode(writeYdk(deck))),
    );
    if (uri != null && context.mounted) context.toast(context.l10n.saved);
  } catch (e) {
    debugPrint('Save failed: $e');
    if (context.mounted) context.toast(context.l10n.exportFailed);
  }
}
