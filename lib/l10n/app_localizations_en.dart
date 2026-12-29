// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Duel Companion';

  @override
  String get tabCards => 'Cards';

  @override
  String get tabDecks => 'Decks';

  @override
  String get tabDuel => 'Duel';

  @override
  String get tabSettings => 'Settings';

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get retry => 'Try again';

  @override
  String get clear => 'Clear';

  @override
  String get setupTitle => 'Get the card data';

  @override
  String get setupBody =>
      'You only do this once, and it uses about 4 MB of data. After that you can look up cards, build decks and track life points without a connection.';

  @override
  String get setupButton => 'Download';

  @override
  String get setupBusyTitle => 'Getting the cards ready';

  @override
  String get setupBusyBody =>
      'This happens only once and can take a minute or two. Keep the app open.';

  @override
  String get setupFailed =>
      'Download failed. Check your connection and try again.';

  @override
  String get connecting => 'Connecting to the server…';

  @override
  String downloading(int percent) {
    return 'Downloading the cards: $percent%';
  }

  @override
  String get processing => 'Download complete. Sorting the cards…';

  @override
  String get searchHint => 'Name, effect or set code';

  @override
  String closeMatches(String query) {
    return 'Nothing matches \"$query\" exactly. These names are close:';
  }

  @override
  String get codes => 'Set codes';

  @override
  String get noCodes =>
      'No set codes are known for this card. Upcoming cards usually get theirs after release.';

  @override
  String get codesMayMiss =>
      'This is the list stored in the app. Newer codes and release dates are added when you are online.';

  @override
  String get offlineImages => 'Offline images';

  @override
  String get download => 'Download';

  @override
  String get downloadImages => 'Download offline images';

  @override
  String get stopDownload => 'Stop';

  @override
  String offlineProgress(String done, String total) {
    return '$done of $total images';
  }

  @override
  String offlineLeft(String size) {
    return 'about $size MB left';
  }

  @override
  String offlineTime(String time) {
    return 'about $time left';
  }

  @override
  String minutes(int count) {
    return '$count min';
  }

  @override
  String hoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get offlineComplete =>
      'Every card has its image. They work without a connection.';

  @override
  String offlineConfirm(String count, String size) {
    return 'This downloads the images of $count cards, about $size MB. Use Wi-Fi and keep the app open. You can stop and carry on later.';
  }

  @override
  String get offlineKeepOpen =>
      'Keep the app open. You can use the rest of it meanwhile.';

  @override
  String get offlineStopped =>
      'Stopped because the connection was lost. Downloaded images are kept.';

  @override
  String get offlineBlocked =>
      'The image server is refusing downloads for now. Try again in an hour or more.';

  @override
  String get offlineNoSpace =>
      'Images cannot be saved. The phone may be out of space.';

  @override
  String offlineFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '1 image',
    );
    return '$_temp0 could not be downloaded. Download again to retry.';
  }

  @override
  String resultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String get noResults =>
      'No cards match. Try fewer words or clear the filters.';

  @override
  String get filters => 'Filters';

  @override
  String get apply => 'Show results';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortNewest => 'Latest reveals';

  @override
  String upcoming(String date) {
    return 'Coming $date';
  }

  @override
  String newCards(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new cards added.',
      one: '1 new card added.',
    );
    return '$_temp0';
  }

  @override
  String dataDate(String date) {
    return 'Data from $date';
  }

  @override
  String earlyCount(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Plus $count newly revealed cards',
      one: 'Plus 1 newly revealed card',
    );
    return '$_temp0 from YAML Yugi (checked $date)';
  }

  @override
  String get earlyCard =>
      'This card was only just revealed. Its name and effect are unofficial translations and can still change. The image is from Yugipedia. If there is none yet, the app adds it later.';

  @override
  String get upcomingUndated => 'Coming, date not known yet';

  @override
  String get sortRelevance => 'Best match';

  @override
  String get sortName => 'Name';

  @override
  String get sortLevel => 'Level / Rank / Link';

  @override
  String get cardKind => 'Card type';

  @override
  String get all => 'All';

  @override
  String get monster => 'Monster';

  @override
  String get spell => 'Spell';

  @override
  String get trap => 'Trap';

  @override
  String get monsterFrame => 'Monster frame';

  @override
  String get ability => 'Ability';

  @override
  String get spellTrapType => 'Spell/Trap type';

  @override
  String get attribute => 'Attribute';

  @override
  String get monsterRace => 'Monster type';

  @override
  String get archetype => 'Archetype';

  @override
  String get levelRange => 'Level / Rank / Link';

  @override
  String get from => 'From';

  @override
  String get to => 'To';

  @override
  String get banStatus => 'Banlist status';

  @override
  String releasedOnly(String format) {
    return 'Only cards released in $format';
  }

  @override
  String get forbidden => 'Forbidden';

  @override
  String get limited => 'Limited';

  @override
  String get semiLimited => 'Semi-Limited';

  @override
  String get unlimited => 'Unlimited';

  @override
  String get notReleased => 'Not released';

  @override
  String get cardInfo => 'Card';

  @override
  String get rulings => 'Rulings';

  @override
  String get passcode => 'Passcode';

  @override
  String treatedAs(String name) {
    return 'Always treated as \"$name\"';
  }

  @override
  String get addToDeck => 'Add to deck';

  @override
  String addedToDeck(String deck) {
    return 'Added to $deck';
  }

  @override
  String alreadyThree(String deck) {
    return '$deck already has 3 copies';
  }

  @override
  String get copyText => 'Copy card text';

  @override
  String get copied => 'Copied';

  @override
  String get noRulingId => 'This card has no entry in the ruling database yet.';

  @override
  String get noRulings => 'No rulings are recorded for this card.';

  @override
  String get rulingsFailed =>
      'Could not load the rulings. They need a connection the first time.';

  @override
  String get qaFailed => 'Could not load this question.';

  @override
  String get cardNotes => 'Notes on this card';

  @override
  String qaTitle(int count) {
    return 'Q&A ($count)';
  }

  @override
  String get question => 'Question';

  @override
  String get answer => 'Answer';

  @override
  String get japaneseOnly => 'Japanese only';

  @override
  String showMore(int count) {
    return 'Show more ($count left)';
  }

  @override
  String get rulingSource =>
      'Source: YGOResources, from the official OCG database. TCG rulings can differ.';

  @override
  String get newDeck => 'New deck';

  @override
  String get deckName => 'Deck name';

  @override
  String get importYdk => 'Import .ydk';

  @override
  String get noDecks => 'No decks yet. Create one or import a .ydk file.';

  @override
  String get rename => 'Rename';

  @override
  String get duplicate => 'Duplicate';

  @override
  String copyOf(String name) {
    return '$name (copy)';
  }

  @override
  String deleteDeckTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get deleteDeckBody => 'This cannot be undone.';

  @override
  String get importEmpty => 'This file has no deck in it.';

  @override
  String importUnknown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards were not recognized and were skipped.',
      one: '1 card was not recognized and was skipped.',
    );
    return '$_temp0';
  }

  @override
  String get importFailed => 'Could not read this file.';

  @override
  String get exportFailed => 'Could not export the deck.';

  @override
  String get shareYdk => 'Share .ydk';

  @override
  String get saveYdk => 'Save .ydk to phone';

  @override
  String get saved => 'Saved';

  @override
  String get testHand => 'Test hand';

  @override
  String get drawAgain => 'Draw again';

  @override
  String get emptyMain => 'Add cards to the Main Deck first.';

  @override
  String get addCards => 'Add cards';

  @override
  String get addToMain => 'Main/Extra';

  @override
  String get addToSide => 'Side';

  @override
  String get moveToSide => 'Move one to Side';

  @override
  String get moveToMain => 'Move one out of Side';

  @override
  String get viewCard => 'View card';

  @override
  String get emptySection => 'Empty';

  @override
  String deckLegal(String format) {
    return 'Legal in $format';
  }

  @override
  String deckIssues(int count, String format) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problems',
      one: '1 problem',
    );
    return '$_temp0 in $format';
  }

  @override
  String issueMainSmall(int count, int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return 'Main Deck has $_temp0, needs at least $limit';
  }

  @override
  String issueTooLarge(int count, int limit, String section) {
    return '$section Deck has $count cards, at most $limit';
  }

  @override
  String issueForbidden(String name) {
    return '$name is Forbidden';
  }

  @override
  String issueCopies(int count, int limit, String name) {
    return '$name: $count copies, at most $limit';
  }

  @override
  String issueNotReleased(String name) {
    return '$name is not released in this format';
  }

  @override
  String issueUnknown(String name) {
    return 'Unknown card $name';
  }

  @override
  String get you => 'You';

  @override
  String get opponent => 'Opponent';

  @override
  String get undo => 'Undo';

  @override
  String get history => 'History';

  @override
  String get noHistory => 'No changes yet.';

  @override
  String get diceAndCoins => 'Dice and coins';

  @override
  String newDuel(int lp) {
    return 'New duel ($lp LP)';
  }

  @override
  String get newDuelTitle => 'Start a new duel?';

  @override
  String get newDuelBody => 'LP, history and clock will be reset.';

  @override
  String get start => 'Start';

  @override
  String get flipOpponent => 'Turn the opponent\'s side around';

  @override
  String get startClock => 'Start clock';

  @override
  String get pauseClock => 'Pause clock';

  @override
  String get halve => 'Halve LP';

  @override
  String get lose => 'Lose LP';

  @override
  String get gain => 'Gain LP';

  @override
  String get setLp => 'Set LP';

  @override
  String get backspace => 'Delete digit';

  @override
  String get dice => 'Dice';

  @override
  String get coins => 'Coins';

  @override
  String get roll => 'Roll';

  @override
  String get flip => 'Flip';

  @override
  String total(int count) {
    return 'Total: $count';
  }

  @override
  String headsTails(int heads, int tails) {
    return 'Heads $heads, tails $tails';
  }

  @override
  String get heads => 'Heads';

  @override
  String get tails => 'Tails';

  @override
  String get howMany => 'How many';

  @override
  String get language => 'Language';

  @override
  String get followPhone => 'Same as phone';

  @override
  String get theme => 'Theme';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get defaultFormat => 'Default format';

  @override
  String get cardData => 'Card data';

  @override
  String dataVersion(int count, String version) {
    return 'Version $version, $count cards';
  }

  @override
  String get checkUpdate => 'Check for updates';

  @override
  String get upToDate => 'Card data is up to date.';

  @override
  String get updated => 'Card data was updated.';

  @override
  String get updateFailed => 'Could not update. Check your connection.';

  @override
  String get storage => 'Storage';

  @override
  String get images => 'Card images';

  @override
  String get savedRulings => 'Saved rulings';

  @override
  String get clearTitle => 'Clear this data?';

  @override
  String get clearBody => 'It will be downloaded again when you need it.';

  @override
  String get about => 'About';

  @override
  String get credits =>
      'Card data, card images and set images: YGOPRODeck. Rulings and set contents: YGOResources. Set codes, rarities, the AE banlist and just revealed cards: YAML Yugi, Yugipedia. Images of just revealed cards: Yugipedia. Rarities and dates of older sets: YGOJSON.';

  @override
  String get disclaimer =>
      'Unofficial fan app. Yu-Gi-Oh! and its card text and images belong to Konami.';

  @override
  String get licenses => 'Open-source licenses';

  @override
  String get tabSets => 'Sets';

  @override
  String get sortReleased => 'Latest releases';

  @override
  String get setSearchHint => 'Set name or code, e.g. PASO';

  @override
  String get setsUpcoming => 'Coming soon';

  @override
  String get setsUndated => 'Release date not known';

  @override
  String get setsReleased => 'Released';

  @override
  String setCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets',
      one: '1 set',
    );
    return '$_temp0';
  }

  @override
  String get smallSets => 'With 1–2 card sets';

  @override
  String closeSets(String query) {
    return 'No set matches \"$query\" exactly. These names are close:';
  }

  @override
  String get noSets =>
      'No set matches. Try a part of the name, or a code such as PASO.';

  @override
  String setProgress(int known, int total) {
    return '$known/$total cards known (estimate)';
  }

  @override
  String get setEstimate =>
      'A ? marks a number that is not revealed yet. The total is an estimate.';

  @override
  String get noRarities => 'The data source has no rarities for this set yet.';

  @override
  String get rarityUnknown => 'Rarity not known';

  @override
  String get notRevealed => 'Not revealed yet';

  @override
  String get allNumbers => 'All numbers';

  @override
  String get mainPart => 'Main part';

  @override
  String get numberUnknown => 'Number not known yet';

  @override
  String get effectUnknown => 'Its effect is not known yet.';

  @override
  String partOf(String part) {
    return 'Part $part';
  }

  @override
  String get viewList => 'Show as a list';

  @override
  String get viewGrid => 'Show as a grid';

  @override
  String get newInSet => 'New';

  @override
  String get reprint => 'Reprint';

  @override
  String get byRarity => 'By rarity';

  @override
  String get byNumber => 'By number';

  @override
  String newAndReprints(int fresh, String region, int reprints) {
    return '$fresh new in the $region, $reprints reprints';
  }

  @override
  String banNext(String date, String status) {
    return 'From $date: $status';
  }

  @override
  String get formatHelp =>
      'AE is the English edition for Asia. It has a banlist and a card pool of its own.';

  @override
  String get installHint =>
      'To use this like an app, tap Share, choose “Add to Home Screen”, and open it from the new icon. If you only use it in Safari, saved decks may be deleted after 7 days without use.';

  @override
  String get understood => 'Got it';

  @override
  String applyCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count cards',
      one: 'Show 1 card',
    );
    return '$_temp0';
  }

  @override
  String codeMatches(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards have a code',
      one: '1 card has a code',
    );
    return '$_temp0 that starts with \"$query\"';
  }

  @override
  String nameMatches(int count, String query) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards have',
      one: '1 card has',
    );
    return '$_temp0 \"$query\" in the name or text';
  }

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get pickCard => 'Pick a card to see its details here.';

  @override
  String get pickSet => 'Pick a set to see its cards here.';

  @override
  String get pickDeck => 'Pick a deck to edit it here.';
}
