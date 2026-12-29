/// The kinds of print, from the most common to the rarest, with the letters
/// collectors use for them. A set is shown in this order.
const _rarities = <String, String>{
  'Common': 'C',
  'Normal Rare': 'NR',
  'Short Print': 'SP',
  'Super Short Print': 'SSP',
  'Kaiba Corporation Common': 'KCC',
  'Normal Parallel Rare': 'NPR',
  'Duel Terminal Normal Parallel Rare': 'DNPR',
  'Duel Terminal Normal Rare Parallel Rare': 'DNRPR',
  'Rare': 'R',
  'Rare Parallel Rare': 'RPR',
  'Duel Terminal Rare Parallel Rare': 'DRPR',
  'Kaiba Corporation Rare': 'KCR',
  'Starfoil Rare': 'SFR',
  'Mosaic Rare': 'MSR',
  'Shatterfoil Rare': 'SHR',
  'Super Rare': 'SR',
  'Super Parallel Rare': 'SPR',
  'Duel Terminal Super Parallel Rare': 'DSPR',
  'Ultra Rare': 'UR',
  'Ultra Rare (Special Blue Version)': 'UR',
  'Ultra Rare (Special Purple Version)': 'UR',
  "Ultra Rare (Pharaoh's Rare)": 'PhR',
  'Ultra Parallel Rare': 'UPR',
  'Duel Terminal Ultra Parallel Rare': 'DUPR',
  'Kaiba Corporation Ultra Rare': 'KCUR',
  'Gold Rare': 'GUR',
  'Premium Gold Rare': 'PGR',
  'Millennium Rare': 'MLR',
  'Millennium Super Rare': 'MLSR',
  'Millennium Ultra Rare': 'MLUR',
  'Millennium Gold Rare': 'MLGR',
  'Platinum Rare': 'PlR',
  'Secret Rare': 'ScR',
  'Secret Rare (Special Red Version)': 'ScR',
  'Secret Rare (Special Blue Version)': 'ScR',
  'Secret Parallel Rare': 'ScPR',
  'Duel Terminal Secret Parallel Rare': 'DScPR',
  'Ultra Secret Rare': 'UScR',
  'Extra Secret Rare': 'EScR',
  'Extra Secret Parallel Rare': 'EScPR',
  'Millennium Secret Rare': 'MLScR',
  'Gold Secret Rare': 'GScR',
  'Platinum Secret Rare': 'PScR',
  'Prismatic Secret Rare': 'PrScR',
  'Ultimate Rare': 'UtR',
  "Collector's Rare": 'CR',
  'Holographic Rare': 'HGR',
  'Holographic Parallel Rare': 'HGPR',
  'Ghost Rare': 'GR',
  'Ghost/Gold Rare': 'GGR',
  'Starlight Rare': 'StR',
  '20th Secret Rare': '20ScR',
  'Quarter Century Secret Rare': 'QCScR',
  '10000 Secret Rare': '10000ScR',
  'Grand Master Rare': 'GMR',
};

final _ranks = {for (final (i, name) in _rarities.keys.indexed) name: i};
final _byLowerCase = {
  for (final name in _rarities.keys) name.toLowerCase(): name,
  'starfoil': 'Starfoil Rare',
  'extra secret': 'Extra Secret Rare',
  'cr': "Collector's Rare",
  'ur': 'Ultra Rare',
  'str': 'Starlight Rare',
};

/// The usual name of a rarity. null for the other things that end up in that
/// field, such as "New", "Reprint" or a number of copies.
String? cleanRarity(String? name) {
  final trimmed = name?.trim() ?? '';
  return _byLowerCase[trimmed.toLowerCase()] ??
      // A kind that came after this app.
      (trimmed.endsWith(' Rare') ? trimmed : null);
}

/// Position from common to rare. Unknown ones come last: new kinds are rare.
int rarityRank(String name) => _ranks[name] ?? _ranks.length;

/// "UR" for "Ultra Rare".
String rarityLetters(String name) =>
    _rarities[name] ??
    name.split(' ').where((w) => w.isNotEmpty).map((w) => w[0]).join();

int compareRarities(String a, String b) {
  final byRank = rarityRank(a).compareTo(rarityRank(b));
  return byRank != 0 ? byRank : a.compareTo(b);
}
