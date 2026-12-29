import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Duel Companion'**
  String get appTitle;

  /// No description provided for @tabCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get tabCards;

  /// No description provided for @tabDecks.
  ///
  /// In en, this message translates to:
  /// **'Decks'**
  String get tabDecks;

  /// No description provided for @tabDuel.
  ///
  /// In en, this message translates to:
  /// **'Duel'**
  String get tabDuel;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Get the card data'**
  String get setupTitle;

  /// No description provided for @setupBody.
  ///
  /// In en, this message translates to:
  /// **'You only do this once, and it uses about 4 MB of data. After that you can look up cards, build decks and track life points without a connection.'**
  String get setupBody;

  /// No description provided for @setupButton.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get setupButton;

  /// No description provided for @setupBusyTitle.
  ///
  /// In en, this message translates to:
  /// **'Getting the cards ready'**
  String get setupBusyTitle;

  /// No description provided for @setupBusyBody.
  ///
  /// In en, this message translates to:
  /// **'This happens only once and can take a minute or two. Keep the app open.'**
  String get setupBusyBody;

  /// No description provided for @setupFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Check your connection and try again.'**
  String get setupFailed;

  /// No description provided for @connecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to the server…'**
  String get connecting;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading the cards: {percent}%'**
  String downloading(int percent);

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Download complete. Sorting the cards…'**
  String get processing;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Name, effect or set code'**
  String get searchHint;

  /// No description provided for @closeMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\" exactly. These names are close:'**
  String closeMatches(String query);

  /// No description provided for @codes.
  ///
  /// In en, this message translates to:
  /// **'Set codes'**
  String get codes;

  /// No description provided for @noCodes.
  ///
  /// In en, this message translates to:
  /// **'No set codes are known for this card. Upcoming cards usually get theirs after release.'**
  String get noCodes;

  /// No description provided for @codesMayMiss.
  ///
  /// In en, this message translates to:
  /// **'This is the list stored in the app. Newer codes and release dates are added when you are online.'**
  String get codesMayMiss;

  /// No description provided for @offlineImages.
  ///
  /// In en, this message translates to:
  /// **'Offline images'**
  String get offlineImages;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloadImages.
  ///
  /// In en, this message translates to:
  /// **'Download offline images'**
  String get downloadImages;

  /// No description provided for @stopDownload.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopDownload;

  /// No description provided for @offlineProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} images'**
  String offlineProgress(String done, String total);

  /// No description provided for @offlineLeft.
  ///
  /// In en, this message translates to:
  /// **'about {size} MB left'**
  String offlineLeft(String size);

  /// No description provided for @offlineTime.
  ///
  /// In en, this message translates to:
  /// **'about {time} left'**
  String offlineTime(String time);

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String minutes(int count);

  /// No description provided for @hoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String hoursMinutes(int hours, int minutes);

  /// No description provided for @offlineComplete.
  ///
  /// In en, this message translates to:
  /// **'Every card has its image. They work without a connection.'**
  String get offlineComplete;

  /// No description provided for @offlineConfirm.
  ///
  /// In en, this message translates to:
  /// **'This downloads the images of {count} cards, about {size} MB. Use Wi-Fi and keep the app open. You can stop and carry on later.'**
  String offlineConfirm(String count, String size);

  /// No description provided for @offlineKeepOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep the app open. You can use the rest of it meanwhile.'**
  String get offlineKeepOpen;

  /// No description provided for @offlineStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped because the connection was lost. Downloaded images are kept.'**
  String get offlineStopped;

  /// No description provided for @offlineBlocked.
  ///
  /// In en, this message translates to:
  /// **'The image server is refusing downloads for now. Try again in an hour or more.'**
  String get offlineBlocked;

  /// No description provided for @offlineNoSpace.
  ///
  /// In en, this message translates to:
  /// **'Images cannot be saved. The phone may be out of space.'**
  String get offlineNoSpace;

  /// No description provided for @offlineFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image} other{{count} images}} could not be downloaded. Download again to retry.'**
  String offlineFailed(int count);

  /// No description provided for @resultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card} other{{count} cards}}'**
  String resultCount(int count);

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No cards match. Try fewer words or clear the filters.'**
  String get noResults;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get apply;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Latest reveals'**
  String get sortNewest;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Coming {date}'**
  String upcoming(String date);

  /// No description provided for @newCards.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new card added.} other{{count} new cards added.}}'**
  String newCards(int count);

  /// No description provided for @dataDate.
  ///
  /// In en, this message translates to:
  /// **'Data from {date}'**
  String dataDate(String date);

  /// No description provided for @earlyCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Plus 1 newly revealed card} other{Plus {count} newly revealed cards}} from YAML Yugi (checked {date})'**
  String earlyCount(int count, String date);

  /// No description provided for @earlyCard.
  ///
  /// In en, this message translates to:
  /// **'This card was only just revealed. Its name and effect are unofficial translations and can still change. The image is from Yugipedia. If there is none yet, the app adds it later.'**
  String get earlyCard;

  /// No description provided for @upcomingUndated.
  ///
  /// In en, this message translates to:
  /// **'Coming, date not known yet'**
  String get upcomingUndated;

  /// No description provided for @sortRelevance.
  ///
  /// In en, this message translates to:
  /// **'Best match'**
  String get sortRelevance;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortLevel.
  ///
  /// In en, this message translates to:
  /// **'Level / Rank / Link'**
  String get sortLevel;

  /// No description provided for @cardKind.
  ///
  /// In en, this message translates to:
  /// **'Card type'**
  String get cardKind;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @monster.
  ///
  /// In en, this message translates to:
  /// **'Monster'**
  String get monster;

  /// No description provided for @spell.
  ///
  /// In en, this message translates to:
  /// **'Spell'**
  String get spell;

  /// No description provided for @trap.
  ///
  /// In en, this message translates to:
  /// **'Trap'**
  String get trap;

  /// No description provided for @monsterFrame.
  ///
  /// In en, this message translates to:
  /// **'Monster frame'**
  String get monsterFrame;

  /// No description provided for @ability.
  ///
  /// In en, this message translates to:
  /// **'Ability'**
  String get ability;

  /// No description provided for @spellTrapType.
  ///
  /// In en, this message translates to:
  /// **'Spell/Trap type'**
  String get spellTrapType;

  /// No description provided for @attribute.
  ///
  /// In en, this message translates to:
  /// **'Attribute'**
  String get attribute;

  /// No description provided for @monsterRace.
  ///
  /// In en, this message translates to:
  /// **'Monster type'**
  String get monsterRace;

  /// No description provided for @archetype.
  ///
  /// In en, this message translates to:
  /// **'Archetype'**
  String get archetype;

  /// No description provided for @levelRange.
  ///
  /// In en, this message translates to:
  /// **'Level / Rank / Link'**
  String get levelRange;

  /// No description provided for @from.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// No description provided for @to.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// No description provided for @banStatus.
  ///
  /// In en, this message translates to:
  /// **'Banlist status'**
  String get banStatus;

  /// No description provided for @releasedOnly.
  ///
  /// In en, this message translates to:
  /// **'Only cards released in {format}'**
  String releasedOnly(String format);

  /// No description provided for @forbidden.
  ///
  /// In en, this message translates to:
  /// **'Forbidden'**
  String get forbidden;

  /// No description provided for @limited.
  ///
  /// In en, this message translates to:
  /// **'Limited'**
  String get limited;

  /// No description provided for @semiLimited.
  ///
  /// In en, this message translates to:
  /// **'Semi-Limited'**
  String get semiLimited;

  /// No description provided for @unlimited.
  ///
  /// In en, this message translates to:
  /// **'Unlimited'**
  String get unlimited;

  /// No description provided for @notReleased.
  ///
  /// In en, this message translates to:
  /// **'Not released'**
  String get notReleased;

  /// No description provided for @cardInfo.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get cardInfo;

  /// No description provided for @rulings.
  ///
  /// In en, this message translates to:
  /// **'Rulings'**
  String get rulings;

  /// No description provided for @passcode.
  ///
  /// In en, this message translates to:
  /// **'Passcode'**
  String get passcode;

  /// No description provided for @treatedAs.
  ///
  /// In en, this message translates to:
  /// **'Always treated as \"{name}\"'**
  String treatedAs(String name);

  /// No description provided for @addToDeck.
  ///
  /// In en, this message translates to:
  /// **'Add to deck'**
  String get addToDeck;

  /// No description provided for @addedToDeck.
  ///
  /// In en, this message translates to:
  /// **'Added to {deck}'**
  String addedToDeck(String deck);

  /// No description provided for @alreadyThree.
  ///
  /// In en, this message translates to:
  /// **'{deck} already has 3 copies'**
  String alreadyThree(String deck);

  /// No description provided for @copyText.
  ///
  /// In en, this message translates to:
  /// **'Copy card text'**
  String get copyText;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @noRulingId.
  ///
  /// In en, this message translates to:
  /// **'This card has no entry in the ruling database yet.'**
  String get noRulingId;

  /// No description provided for @noRulings.
  ///
  /// In en, this message translates to:
  /// **'No rulings are recorded for this card.'**
  String get noRulings;

  /// No description provided for @rulingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the rulings. They need a connection the first time.'**
  String get rulingsFailed;

  /// No description provided for @qaFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this question.'**
  String get qaFailed;

  /// No description provided for @cardNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes on this card'**
  String get cardNotes;

  /// No description provided for @qaTitle.
  ///
  /// In en, this message translates to:
  /// **'Q&A ({count})'**
  String qaTitle(int count);

  /// No description provided for @question.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get question;

  /// No description provided for @answer.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get answer;

  /// No description provided for @japaneseOnly.
  ///
  /// In en, this message translates to:
  /// **'Japanese only'**
  String get japaneseOnly;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more ({count} left)'**
  String showMore(int count);

  /// No description provided for @rulingSource.
  ///
  /// In en, this message translates to:
  /// **'Source: YGOResources, from the official OCG database. TCG rulings can differ.'**
  String get rulingSource;

  /// No description provided for @newDeck.
  ///
  /// In en, this message translates to:
  /// **'New deck'**
  String get newDeck;

  /// No description provided for @deckName.
  ///
  /// In en, this message translates to:
  /// **'Deck name'**
  String get deckName;

  /// No description provided for @importYdk.
  ///
  /// In en, this message translates to:
  /// **'Import .ydk'**
  String get importYdk;

  /// No description provided for @noDecks.
  ///
  /// In en, this message translates to:
  /// **'No decks yet. Create one or import a .ydk file.'**
  String get noDecks;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @copyOf.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String copyOf(String name);

  /// No description provided for @deleteDeckTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteDeckTitle(String name);

  /// No description provided for @deleteDeckBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get deleteDeckBody;

  /// No description provided for @importEmpty.
  ///
  /// In en, this message translates to:
  /// **'This file has no deck in it.'**
  String get importEmpty;

  /// No description provided for @importUnknown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card was not recognized and was skipped.} other{{count} cards were not recognized and were skipped.}}'**
  String importUnknown(int count);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this file.'**
  String get importFailed;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the deck.'**
  String get exportFailed;

  /// No description provided for @shareYdk.
  ///
  /// In en, this message translates to:
  /// **'Share .ydk'**
  String get shareYdk;

  /// No description provided for @saveYdk.
  ///
  /// In en, this message translates to:
  /// **'Save .ydk to phone'**
  String get saveYdk;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @testHand.
  ///
  /// In en, this message translates to:
  /// **'Test hand'**
  String get testHand;

  /// No description provided for @drawAgain.
  ///
  /// In en, this message translates to:
  /// **'Draw again'**
  String get drawAgain;

  /// No description provided for @emptyMain.
  ///
  /// In en, this message translates to:
  /// **'Add cards to the Main Deck first.'**
  String get emptyMain;

  /// No description provided for @addCards.
  ///
  /// In en, this message translates to:
  /// **'Add cards'**
  String get addCards;

  /// No description provided for @addToMain.
  ///
  /// In en, this message translates to:
  /// **'Main/Extra'**
  String get addToMain;

  /// No description provided for @addToSide.
  ///
  /// In en, this message translates to:
  /// **'Side'**
  String get addToSide;

  /// No description provided for @moveToSide.
  ///
  /// In en, this message translates to:
  /// **'Move one to Side'**
  String get moveToSide;

  /// No description provided for @moveToMain.
  ///
  /// In en, this message translates to:
  /// **'Move one out of Side'**
  String get moveToMain;

  /// No description provided for @viewCard.
  ///
  /// In en, this message translates to:
  /// **'View card'**
  String get viewCard;

  /// No description provided for @emptySection.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get emptySection;

  /// No description provided for @deckLegal.
  ///
  /// In en, this message translates to:
  /// **'Legal in {format}'**
  String deckLegal(String format);

  /// No description provided for @deckIssues.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 problem} other{{count} problems}} in {format}'**
  String deckIssues(int count, String format);

  /// No description provided for @issueMainSmall.
  ///
  /// In en, this message translates to:
  /// **'Main Deck has {count, plural, =1{1 card} other{{count} cards}}, needs at least {limit}'**
  String issueMainSmall(int count, int limit);

  /// No description provided for @issueTooLarge.
  ///
  /// In en, this message translates to:
  /// **'{section} Deck has {count} cards, at most {limit}'**
  String issueTooLarge(int count, int limit, String section);

  /// No description provided for @issueForbidden.
  ///
  /// In en, this message translates to:
  /// **'{name} is Forbidden'**
  String issueForbidden(String name);

  /// No description provided for @issueCopies.
  ///
  /// In en, this message translates to:
  /// **'{name}: {count} copies, at most {limit}'**
  String issueCopies(int count, int limit, String name);

  /// No description provided for @issueNotReleased.
  ///
  /// In en, this message translates to:
  /// **'{name} is not released in this format'**
  String issueNotReleased(String name);

  /// No description provided for @issueUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown card {name}'**
  String issueUnknown(String name);

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @opponent.
  ///
  /// In en, this message translates to:
  /// **'Opponent'**
  String get opponent;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @noHistory.
  ///
  /// In en, this message translates to:
  /// **'No changes yet.'**
  String get noHistory;

  /// No description provided for @diceAndCoins.
  ///
  /// In en, this message translates to:
  /// **'Dice and coins'**
  String get diceAndCoins;

  /// No description provided for @newDuel.
  ///
  /// In en, this message translates to:
  /// **'New duel ({lp} LP)'**
  String newDuel(int lp);

  /// No description provided for @newDuelTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new duel?'**
  String get newDuelTitle;

  /// No description provided for @newDuelBody.
  ///
  /// In en, this message translates to:
  /// **'LP, history and clock will be reset.'**
  String get newDuelBody;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @flipOpponent.
  ///
  /// In en, this message translates to:
  /// **'Turn the opponent\'s side around'**
  String get flipOpponent;

  /// No description provided for @startClock.
  ///
  /// In en, this message translates to:
  /// **'Start clock'**
  String get startClock;

  /// No description provided for @pauseClock.
  ///
  /// In en, this message translates to:
  /// **'Pause clock'**
  String get pauseClock;

  /// No description provided for @halve.
  ///
  /// In en, this message translates to:
  /// **'Halve LP'**
  String get halve;

  /// No description provided for @lose.
  ///
  /// In en, this message translates to:
  /// **'Lose LP'**
  String get lose;

  /// No description provided for @gain.
  ///
  /// In en, this message translates to:
  /// **'Gain LP'**
  String get gain;

  /// No description provided for @setLp.
  ///
  /// In en, this message translates to:
  /// **'Set LP'**
  String get setLp;

  /// No description provided for @backspace.
  ///
  /// In en, this message translates to:
  /// **'Delete digit'**
  String get backspace;

  /// No description provided for @dice.
  ///
  /// In en, this message translates to:
  /// **'Dice'**
  String get dice;

  /// No description provided for @coins.
  ///
  /// In en, this message translates to:
  /// **'Coins'**
  String get coins;

  /// No description provided for @roll.
  ///
  /// In en, this message translates to:
  /// **'Roll'**
  String get roll;

  /// No description provided for @flip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get flip;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total: {count}'**
  String total(int count);

  /// No description provided for @headsTails.
  ///
  /// In en, this message translates to:
  /// **'Heads {heads}, tails {tails}'**
  String headsTails(int heads, int tails);

  /// No description provided for @heads.
  ///
  /// In en, this message translates to:
  /// **'Heads'**
  String get heads;

  /// No description provided for @tails.
  ///
  /// In en, this message translates to:
  /// **'Tails'**
  String get tails;

  /// No description provided for @howMany.
  ///
  /// In en, this message translates to:
  /// **'How many'**
  String get howMany;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @followPhone.
  ///
  /// In en, this message translates to:
  /// **'Same as phone'**
  String get followPhone;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @defaultFormat.
  ///
  /// In en, this message translates to:
  /// **'Default format'**
  String get defaultFormat;

  /// No description provided for @cardData.
  ///
  /// In en, this message translates to:
  /// **'Card data'**
  String get cardData;

  /// No description provided for @dataVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}, {count} cards'**
  String dataVersion(int count, String version);

  /// No description provided for @checkUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkUpdate;

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'Card data is up to date.'**
  String get upToDate;

  /// No description provided for @updated.
  ///
  /// In en, this message translates to:
  /// **'Card data was updated.'**
  String get updated;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update. Check your connection.'**
  String get updateFailed;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @images.
  ///
  /// In en, this message translates to:
  /// **'Card images'**
  String get images;

  /// No description provided for @savedRulings.
  ///
  /// In en, this message translates to:
  /// **'Saved rulings'**
  String get savedRulings;

  /// No description provided for @clearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear this data?'**
  String get clearTitle;

  /// No description provided for @clearBody.
  ///
  /// In en, this message translates to:
  /// **'It will be downloaded again when you need it.'**
  String get clearBody;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @credits.
  ///
  /// In en, this message translates to:
  /// **'Card data, card images and set images: YGOPRODeck. Rulings and set contents: YGOResources. Set codes, rarities, the AE banlist and just revealed cards: YAML Yugi, Yugipedia. Images of just revealed cards: Yugipedia. Rarities and dates of older sets: YGOJSON.'**
  String get credits;

  /// No description provided for @disclaimer.
  ///
  /// In en, this message translates to:
  /// **'Unofficial fan app. Yu-Gi-Oh! and its card text and images belong to Konami.'**
  String get disclaimer;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get licenses;

  /// No description provided for @tabSets.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get tabSets;

  /// No description provided for @sortReleased.
  ///
  /// In en, this message translates to:
  /// **'Latest releases'**
  String get sortReleased;

  /// No description provided for @setSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Set name or code, e.g. PASO'**
  String get setSearchHint;

  /// No description provided for @setsUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get setsUpcoming;

  /// No description provided for @setsUndated.
  ///
  /// In en, this message translates to:
  /// **'Release date not known'**
  String get setsUndated;

  /// No description provided for @setsReleased.
  ///
  /// In en, this message translates to:
  /// **'Released'**
  String get setsReleased;

  /// No description provided for @setCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 set} other{{count} sets}}'**
  String setCount(int count);

  /// No description provided for @smallSets.
  ///
  /// In en, this message translates to:
  /// **'With 1–2 card sets'**
  String get smallSets;

  /// No description provided for @closeSets.
  ///
  /// In en, this message translates to:
  /// **'No set matches \"{query}\" exactly. These names are close:'**
  String closeSets(String query);

  /// No description provided for @noSets.
  ///
  /// In en, this message translates to:
  /// **'No set matches. Try a part of the name, or a code such as PASO.'**
  String get noSets;

  /// No description provided for @setProgress.
  ///
  /// In en, this message translates to:
  /// **'{known}/{total} cards known (estimate)'**
  String setProgress(int known, int total);

  /// No description provided for @setEstimate.
  ///
  /// In en, this message translates to:
  /// **'A ? marks a number that is not revealed yet. The total is an estimate.'**
  String get setEstimate;

  /// No description provided for @noRarities.
  ///
  /// In en, this message translates to:
  /// **'The data source has no rarities for this set yet.'**
  String get noRarities;

  /// No description provided for @rarityUnknown.
  ///
  /// In en, this message translates to:
  /// **'Rarity not known'**
  String get rarityUnknown;

  /// No description provided for @notRevealed.
  ///
  /// In en, this message translates to:
  /// **'Not revealed yet'**
  String get notRevealed;

  /// No description provided for @allNumbers.
  ///
  /// In en, this message translates to:
  /// **'All numbers'**
  String get allNumbers;

  /// No description provided for @mainPart.
  ///
  /// In en, this message translates to:
  /// **'Main part'**
  String get mainPart;

  /// No description provided for @numberUnknown.
  ///
  /// In en, this message translates to:
  /// **'Number not known yet'**
  String get numberUnknown;

  /// No description provided for @effectUnknown.
  ///
  /// In en, this message translates to:
  /// **'Its effect is not known yet.'**
  String get effectUnknown;

  /// No description provided for @partOf.
  ///
  /// In en, this message translates to:
  /// **'Part {part}'**
  String partOf(String part);

  /// No description provided for @viewList.
  ///
  /// In en, this message translates to:
  /// **'Show as a list'**
  String get viewList;

  /// No description provided for @viewGrid.
  ///
  /// In en, this message translates to:
  /// **'Show as a grid'**
  String get viewGrid;

  /// No description provided for @newInSet.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newInSet;

  /// No description provided for @reprint.
  ///
  /// In en, this message translates to:
  /// **'Reprint'**
  String get reprint;

  /// No description provided for @byRarity.
  ///
  /// In en, this message translates to:
  /// **'By rarity'**
  String get byRarity;

  /// No description provided for @byNumber.
  ///
  /// In en, this message translates to:
  /// **'By number'**
  String get byNumber;

  /// No description provided for @newAndReprints.
  ///
  /// In en, this message translates to:
  /// **'{fresh} new in the {region}, {reprints} reprints'**
  String newAndReprints(int fresh, String region, int reprints);

  /// No description provided for @banNext.
  ///
  /// In en, this message translates to:
  /// **'From {date}: {status}'**
  String banNext(String date, String status);

  /// No description provided for @formatHelp.
  ///
  /// In en, this message translates to:
  /// **'AE is the English edition for Asia. It has a banlist and a card pool of its own.'**
  String get formatHelp;

  /// No description provided for @installHint.
  ///
  /// In en, this message translates to:
  /// **'To use this like an app, tap Share, choose “Add to Home Screen”, and open it from the new icon. If you only use it in Safari, saved decks may be deleted after 7 days without use.'**
  String get installHint;

  /// No description provided for @understood.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get understood;

  /// No description provided for @applyCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 card} other{Show {count} cards}}'**
  String applyCount(int count);

  /// No description provided for @codeMatches.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card has a code} other{{count} cards have a code}} that starts with \"{query}\"'**
  String codeMatches(int count, String query);

  /// No description provided for @nameMatches.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card has} other{{count} cards have}} \"{query}\" in the name or text'**
  String nameMatches(int count, String query);

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @pickCard.
  ///
  /// In en, this message translates to:
  /// **'Pick a card to see its details here.'**
  String get pickCard;

  /// No description provided for @pickSet.
  ///
  /// In en, this message translates to:
  /// **'Pick a set to see its cards here.'**
  String get pickSet;

  /// No description provided for @pickDeck.
  ///
  /// In en, this message translates to:
  /// **'Pick a deck to edit it here.'**
  String get pickDeck;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
