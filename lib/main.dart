import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/card_repository.dart';
import 'data/code_repository.dart';
import 'data/deck_repository.dart';
import 'data/duel_controller.dart';
import 'data/files.dart';
import 'data/image_downloader.dart';
import 'data/image_store.dart';
import 'data/ruling_repository.dart';
import 'data/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final (prefs, root) = await (
    SharedPreferences.getInstance(),
    getApplicationSupportDirectory(),
  ).wait;
  Directory folder(String name) => Directory(childPath(root, name));

  final client = http.Client();
  final cards = CardRepository(dir: folder('data'), client: client);
  final decks = DeckRepository(dir: folder('decks'));
  final images = ImageStore(dir: folder('images'), client: client);
  final rulings = RulingRepository(dir: folder('rulings'), client: client);
  decks.follow(cards);
  images.follow(cards);
  cards.load();
  decks.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => Settings(prefs)),
        ChangeNotifierProvider(create: (_) => DuelController(prefs)),
        ChangeNotifierProvider.value(value: cards),
        ChangeNotifierProvider.value(value: decks),
        Provider.value(value: rulings),
        ChangeNotifierProvider(
          create: (_) => CodeRepository(
            cards: cards,
            rulings: rulings,
            dir: folder('data'),
          ),
        ),
        Provider.value(value: images),
        ChangeNotifierProvider(create: (_) => ImageDownloader(images)),
      ],
      child: const DuelCompanionApp(),
    ),
  );
}
