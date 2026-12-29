import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/card.dart';
import '../models/deck.dart';
import '../models/game_format.dart';
import 'card_repository.dart';
import 'files.dart';

/// Where a card goes: the Side Deck if asked, otherwise Main or Extra.
DeckSection sectionFor(YgoCard card, {bool side = false}) => side
    ? DeckSection.side
    : card.isExtraDeck
    ? DeckSection.extra
    : DeckSection.main;

class DeckRepository extends ChangeNotifier {
  DeckRepository({required Directory dir}) : _dir = dir;

  final Directory _dir;
  final List<Deck> _decks = [];
  Future<void> _writes = Future.value();
  void Function()? _renumber;

  /// Most recently changed first.
  List<Deck> get decks => List.unmodifiable(_decks);

  File _file(String id) => File(childPath(_dir, '$id.json'));

  /// Cards get a temporary number until their release. Once [cards] knows the
  /// passcode that replaced it, decks are corrected.
  void follow(CardRepository cards) {
    void renumber() {
      for (final deck in _decks) {
        var changed = false;
        for (final section in DeckSection.values) {
          final ids = deck.section(section);
          for (final (i, id) in ids.indexed) {
            final card = cards.byId(id);
            if (card == null ||
                card.id == id ||
                card.alternateIds.contains(id)) {
              continue;
            }
            ids[i] = card.id;
            changed = true;
          }
        }
        if (changed) _write(deck);
      }
    }

    List<YgoCard>? seen;
    cards.addListener(() {
      if (identical(seen, cards.cards)) return;
      seen = cards.cards;
      renumber();
    });
    _renumber = renumber;
    renumber();
  }

  Deck? byId(String id) => _decks.where((d) => d.id == id).firstOrNull;

  Future<void> load() async {
    _decks.clear();
    if (await _dir.exists()) {
      await for (final entry in _dir.list()) {
        if (entry is! File || !entry.path.endsWith('.json')) continue;
        try {
          _decks.add(
            Deck.fromJson(
              jsonDecode(await entry.readAsString()) as Map<String, dynamic>,
            ),
          );
        } catch (e) {
          debugPrint('Skipped unreadable deck ${entry.path}: $e');
        }
      }
    }
    _sort();
    _renumber?.call();
    notifyListeners();
  }

  void _sort() => _decks.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  Future<Deck> create(
    String name,
    GameFormat format, {
    List<int>? main,
    List<int>? extra,
    List<int>? side,
  }) async {
    final deck = Deck(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      format: format,
      main: main,
      extra: extra,
      side: side,
    );
    _decks.add(deck);
    await save(deck);
    return deck;
  }

  Future<Deck> duplicate(Deck deck, String name) => create(
    name,
    deck.format,
    main: List.of(deck.main),
    extra: List.of(deck.extra),
    side: List.of(deck.side),
  );

  /// Call after changing [deck]. Writes run one after another.
  Future<void> save(Deck deck) {
    deck.updatedAt = DateTime.now();
    _sort();
    return _write(deck);
  }

  Future<void> _write(Deck deck) {
    notifyListeners();
    final bytes = utf8.encode(jsonEncode(deck.toJson()));
    return _queue(() => writeAtomically(_file(deck.id), bytes));
  }

  /// Returns false when the deck already holds three copies.
  bool addCard(Deck deck, YgoCard card, DeckSection section) {
    if (deck.count(card.id) >= 3) return false;
    deck.section(section).add(card.id);
    save(deck);
    return true;
  }

  void removeCard(Deck deck, YgoCard card, DeckSection section) {
    if (deck.section(section).remove(card.id)) save(deck);
  }

  void moveCard(Deck deck, YgoCard card, DeckSection from, DeckSection to) {
    if (!deck.section(from).remove(card.id)) return;
    deck.section(to).add(card.id);
    save(deck);
  }

  Future<void> delete(Deck deck) {
    _decks.remove(deck);
    notifyListeners();
    return _queue(() async {
      final file = _file(deck.id);
      if (await file.exists()) await file.delete();
    });
  }

  Future<void> _queue(Future<void> Function() write) {
    final result = _writes.then((_) => write());
    _writes = result.catchError((Object e) => debugPrint('Deck write: $e'));
    return result;
  }
}
