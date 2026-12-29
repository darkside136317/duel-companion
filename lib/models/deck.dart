import 'game_format.dart';

enum DeckSection { main, extra, side }

class Deck {
  Deck({
    required this.id,
    required this.name,
    this.format = GameFormat.tcg,
    List<int>? main,
    List<int>? extra,
    List<int>? side,
    DateTime? updatedAt,
  }) : main = main ?? [],
       extra = extra ?? [],
       side = side ?? [],
       updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;
  GameFormat format;
  final List<int> main;
  final List<int> extra;
  final List<int> side;
  DateTime updatedAt;

  List<int> section(DeckSection s) => switch (s) {
    DeckSection.main => main,
    DeckSection.extra => extra,
    DeckSection.side => side,
  };

  Iterable<int> get all => main.followedBy(extra).followedBy(side);

  int count(int cardId) => all.where((id) => id == cardId).length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'format': format.name,
    'main': main,
    'extra': extra,
    'side': side,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Deck.fromJson(Map<String, dynamic> j) => Deck(
    id: j['id'] as String,
    name: j['name'] as String,
    format: GameFormat.parse(j['format'] as String?),
    main: List<int>.from(j['main'] as List),
    extra: List<int>.from(j['extra'] as List),
    side: List<int>.from(j['side'] as List),
    updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
  );
}
