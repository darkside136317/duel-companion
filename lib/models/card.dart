import '../logic/rarities.dart';
import '../logic/text_normalizer.dart';
import 'game_format.dart';

enum CardKind { monster, spell, trap, other }

class YgoCard {
  YgoCard({
    required this.id,
    required this.name,
    required this.type,
    required this.frame,
    required this.desc,
    this.race,
    this.attribute,
    this.archetype,
    this.atk,
    this.def,
    this.level,
    this.scale,
    this.link,
    this.linkMarkers = const [],
    this.banTcg = BanStatus.unlimited,
    this.banOcg = BanStatus.unlimited,
    this.inTcg = true,
    this.inOcg = true,
    this.tcgDate,
    this.ocgDate,
    this.konamiId,
    this.treatedAs,
    this.alternateIds = const [],
    this.tcgCodes,
    this.temporaryId,
    this.early = false,
  }) : searchName = compactText(name),
       searchText = looseText(desc);

  /// The passcode printed on the card.
  final int id;
  final String name;

  /// Human readable type, e.g. "Synchro Tuner Effect Monster".
  final String type;

  /// YGOPRODeck frame type, e.g. "xyz_pendulum".
  final String frame;
  final String desc;
  final String? race;
  final String? attribute;
  final String? archetype;

  /// ATK and DEF of -1 mean "?".
  final int? atk;
  final int? def;
  final int? level;
  final int? scale;
  final int? link;
  final List<String> linkMarkers;
  final BanStatus banTcg;
  final BanStatus banOcg;
  final bool inTcg;
  final bool inOcg;

  /// First release in each region as "yyyy-MM-dd". Can lie in the future.
  final String? tcgDate;
  final String? ocgDate;
  final int? konamiId;

  /// Name this card is always treated as, when it differs from [name].
  final String? treatedAs;

  /// Passcodes of other artworks of this same card.
  final List<int> alternateIds;

  /// English set codes known to YGOPRODeck, separated by spaces, each with its
  /// rarities: "YS17-EN041=Ultra_Rare,Secret_Rare".
  final String? tcgCodes;

  /// Number YGOPRODeck used before the printed passcode was known. Decks made
  /// back then still hold it.
  final int? temporaryId;

  /// From YAML Yugi, as YGOPRODeck does not have it yet. Its number is made up,
  /// so YGOPRODeck has no picture either. Name and text can still change.
  final bool early;

  final String searchName;
  final String searchText;

  /// The Asian-English edition is not part of the card data. CardRepository
  /// fills it in from its own source, along with the day of the reveal.
  BanStatus banAe = BanStatus.unlimited;

  /// In the list that follows the current one, once it is announced.
  BanStatus? nextBanAe;
  bool inAe = false;
  String? aeDate;

  /// When the card was made public, as "yyyy-MM-dd". Only good for sorting: it
  /// is an estimate. The later of two cards on one day has the higher
  /// [revealPage].
  late String revealedOn = [?tcgDate, ?ocgDate].fold(
    '',
    (first, date) => first.isEmpty || date.compareTo(first) < 0 ? date : first,
  );
  int revealPage = 0;

  /// Its picture on the Yugipedia wiki, where that is known. It stands in as
  /// long as YGOPRODeck has none.
  String? wikiPicture;

  CardKind get kind => switch (frame) {
    'spell' => CardKind.spell,
    'trap' => CardKind.trap,
    'skill' || 'token' => CardKind.other,
    _ => CardKind.monster,
  };

  bool get isPendulum => frame.endsWith('_pendulum');
  bool get isLink => frame == 'link';
  bool get isXyz => frame.startsWith('xyz');

  /// Frame without the pendulum suffix: normal, effect, ritual, fusion...
  String get baseFrame => frame.replaceFirst('_pendulum', '');

  bool get isExtraDeck =>
      const {'fusion', 'synchro', 'xyz', 'link'}.contains(baseFrame);

  /// Tokens, Speed Duel skills and the "???" placeholder never go in a deck.
  bool get canBeInDeck => kind != CardKind.other && (inTcg || inOcg);

  /// Name used by the "3 copies" rule.
  String get deckName => treatedAs ?? name;

  BanStatus ban(GameFormat format) => switch (format) {
    GameFormat.tcg => banTcg,
    GameFormat.ocg => banOcg,
    GameFormat.ae => banAe,
  };

  bool isReleasedIn(GameFormat format) => switch (format) {
    GameFormat.tcg => inTcg,
    GameFormat.ocg => inOcg,
    GameFormat.ae => inAe,
  };

  /// Release date in [format] alone.
  String? dateIn(GameFormat format) => switch (format) {
    GameFormat.tcg => tcgDate,
    GameFormat.ocg => ocgDate,
    GameFormat.ae => aeDate,
  };

  /// The region to show for [format]: that one, or else another that has the
  /// card, so cards of one region only are listed with their date too.
  GameFormat regionFor(GameFormat format) =>
      [format, ...format.others].where((f) => dateIn(f) != null).firstOrNull ??
      [format, ...format.others].where(isReleasedIn).firstOrNull ??
      format;

  /// Release date in [format], or else in another region.
  String? newestDate(GameFormat format) => dateIn(regionFor(format));

  factory YgoCard.fromSlim(Map<String, dynamic> j) => YgoCard(
    id: j['id'] as int,
    name: j['n'] as String,
    type: j['t'] as String,
    frame: j['f'] as String,
    desc: j['d'] as String,
    race: j['r'] as String?,
    attribute: j['at'] as String?,
    archetype: j['ar'] as String?,
    atk: j['a'] as int?,
    def: j['df'] as int?,
    level: j['l'] as int?,
    scale: j['s'] as int?,
    link: j['lk'] as int?,
    linkMarkers: _list<String>(j['lm']),
    banTcg: BanStatus.parse(j['bt']),
    banOcg: BanStatus.parse(j['bo']),
    inTcg: j['tcg'] == 1,
    inOcg: j['ocg'] == 1,
    tcgDate: j['td'] as String?,
    ocgDate: j['od'] as String?,
    konamiId: j['k'] as int?,
    treatedAs: j['ta'] as String?,
    alternateIds: _list<int>(j['im']),
    tcgCodes: j['c'] as String?,
    temporaryId: j['b'] as int?,
    early: j['e'] == 1,
  );

  static List<T> _list<T>(Object? value) =>
      value == null ? const [] : List<T>.from(value as List);
}

/// Raise this when the stored form gains data, so phones fetch it again.
const slimSchema = 4;

/// Reduces one YGOPRODeck card to the compact form stored on the device.
///
/// `tools/build_data.py` produces the same format. Keep the two in step.
Map<String, dynamic> slimFromApi(Map<String, dynamic> raw) {
  final miscList = raw['misc_info'] as List?;
  final misc = (miscList == null || miscList.isEmpty)
      ? const <String, dynamic>{}
      : miscList.first as Map<String, dynamic>;
  final formats = (misc['formats'] as List?) ?? const [];
  final ban =
      raw['banlist_info'] as Map<String, dynamic>? ?? const <String, dynamic>{};
  final id = raw['id'] as int;
  final name = raw['name'] as String;
  final isLink = raw['frameType'] == 'link';
  final alternates = [
    for (final image in (raw['card_images'] as List?) ?? const [])
      if (image['id'] != id) image['id'] as int,
  ];
  final temporaryId = misc['beta_id'];
  final codes = <String, Set<String>>{};
  for (final set in (raw['card_sets'] as List?) ?? const []) {
    final rarity = cleanRarity(set['set_rarity'] as String?);
    (codes[set['set_code'] as String] ??= {}).addAll([?rarity]);
  }
  final treatedAs = misc['treated_as'];
  final banTcg = BanStatus.parse(ban['ban_tcg']);
  final banOcg = BanStatus.parse(ban['ban_ocg']);

  return {
    'id': id,
    'n': name,
    't': raw['humanReadableCardType'] ?? raw['type'],
    'f': raw['frameType'],
    'd': (raw['desc'] as String? ?? '').replaceAll('\r\n', '\n').trim(),
    if (raw['race'] != null) 'r': raw['race'],
    if (raw['attribute'] != null) 'at': raw['attribute'],
    if (raw['archetype'] != null) 'ar': raw['archetype'],
    if (raw['atk'] != null) 'a': raw['atk'],
    if (raw['def'] != null && !isLink) 'df': raw['def'],
    if (raw['level'] != null && !isLink) 'l': raw['level'],
    if (raw['scale'] != null) 's': raw['scale'],
    if (raw['linkval'] != null) 'lk': raw['linkval'],
    if (raw['linkmarkers'] != null) 'lm': raw['linkmarkers'],
    if (banTcg != BanStatus.unlimited) 'bt': banTcg.maxCopies,
    if (banOcg != BanStatus.unlimited) 'bo': banOcg.maxCopies,
    if (formats.contains('TCG') && name != '???') 'tcg': 1,
    if (formats.contains('OCG') && name != '???') 'ocg': 1,
    if (misc['tcg_date'] != null) 'td': misc['tcg_date'],
    if (misc['ocg_date'] != null) 'od': misc['ocg_date'],
    if (misc['konami_id'] != null) 'k': misc['konami_id'],
    if (treatedAs != null && treatedAs != name) 'ta': treatedAs,
    if (alternates.isNotEmpty) 'im': alternates,
    if (codes.isNotEmpty)
      'c': [
        for (final MapEntry(key: code, value: rarities) in codes.entries)
          rarities.isEmpty
              ? code
              : '$code=${rarities.join(',').replaceAll(' ', '_')}',
      ].join(' '),
    // Real passcodes have eight digits. Smaller values here are not card numbers.
    if (temporaryId is int && temporaryId > 99999999 && temporaryId != id)
      'b': temporaryId,
  };
}

/// Names of the products in the card data, by the first part of their codes:
/// "YS17" -> "Starter Deck: Link Strike".
Map<String, String> setNamesFromApi(List<dynamic> rawCards) => {
  for (final card in rawCards)
    for (final set in (card['card_sets'] as List?) ?? const [])
      (set['set_code'] as String).split('-').first: plainName(
        set['set_name'] as String,
      ),
};

/// "Legendary 5D&apos;s Decks" -> "Legendary 5D's Decks".
String plainName(String name) => name
    .replaceAll('&apos;', "'")
    .replaceAll('&#039;', "'")
    .replaceAll('&quot;', '"')
    .replaceAll('&amp;', '&');
