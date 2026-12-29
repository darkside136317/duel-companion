/// The banlists and card pools the app can switch between. "AE" is the
/// Asian-English edition of the OCG, with a list and a pool of its own.
///
/// The order is that of the regions in the list of set codes.
enum GameFormat {
  tcg('TCG'),
  ocg('OCG'),
  ae('AE');

  const GameFormat(this.label);
  final String label;

  /// The formats whose release dates stand in when this one has none.
  List<GameFormat> get others => switch (this) {
    tcg => const [ocg, ae],
    ocg => const [tcg, ae],
    ae => const [ocg, tcg],
  };

  static GameFormat parse(String? value) => values.asNameMap()[value] ?? tcg;
}

enum BanStatus {
  forbidden(0),
  limited(1),
  semiLimited(2),
  unlimited(3);

  const BanStatus(this.maxCopies);
  final int maxCopies;

  /// Accepts the current YGOPRODeck wording and the older "Banned".
  static BanStatus parse(Object? value) => switch (value) {
    'Forbidden' || 'Banned' || 0 => BanStatus.forbidden,
    'Limited' || 1 => BanStatus.limited,
    'Semi-Limited' || 2 => BanStatus.semiLimited,
    _ => BanStatus.unlimited,
  };
}
