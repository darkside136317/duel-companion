import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/card_repository.dart';
import 'data/code_repository.dart';
import 'data/image_downloader.dart';
import 'data/settings.dart';
import 'l10n/app_localizations.dart';
import 'screens/cards/card_search_screen.dart';
import 'screens/decks/deck_list_screen.dart';
import 'screens/duel/duel_screen.dart';
import 'screens/sets/set_list_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'widgets/card_data_gate.dart';
import 'widgets/common.dart';
import 'widgets/install_hint.dart';
import 'widgets/two_pane.dart';

class DuelCompanionApp extends StatelessWidget {
  const DuelCompanionApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: settings.themeMode,
      locale: settings.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    );
  }

  ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF1B6B73),
      brightness: brightness,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _setsOpened = false;
  bool _checkedForUpdate = false;
  late final AppLifecycleListener _lifecycle;
  late final CardRepository _cards = context.read<CardRepository>();

  @override
  void initState() {
    super.initState();
    _cards.addListener(_checkOnce);
    _checkOnce();
    // Phones keep apps open for days, so coming back counts as opening.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_checkedForUpdate) _check();
        context.read<ImageDownloader>().resume();
        context.read<CodeRepository>().fetchNew();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _cards.removeListener(_checkOnce);
    super.dispose();
  }

  /// First check, as soon as the stored cards are on screen.
  void _checkOnce() {
    if (_checkedForUpdate || _cards.status != CardDataStatus.ready) return;
    _checkedForUpdate = true;
    _check();
  }

  /// Looks for new cards quietly and only speaks up when some arrived.
  Future<void> _check() async {
    final result = await _cards.checkIfDue();
    final added = _cards.addedCards;
    if (result == UpdateResult.updated && added > 0 && mounted) {
      context.toast(context.l10n.newCards(added));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 600;
    // The page keeps its place in the row, and with it what was typed, when a
    // window changes its size.
    return Scaffold(
      body: Row(
        children: [
          if (wide) _rail(size),
          Expanded(
            key: const ValueKey('page'),
            child: Column(
              children: [
                const InstallHint(),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    children: [
                      CardDataGate(
                        child: TwoPane(
                          list: const CardSearchScreen(),
                          hint: l.pickCard,
                          icon: Icons.touch_app_outlined,
                        ),
                      ),
                      // Not before it is looked at, as it fetches pictures.
                      _setsOpened
                          ? CardDataGate(
                              child: TwoPane(
                                list: const SetListScreen(),
                                hint: l.pickSet,
                                icon: Icons.inventory_2_outlined,
                              ),
                            )
                          : const SizedBox.shrink(),
                      CardDataGate(
                        child: TwoPane(
                          list: const DeckListScreen(),
                          hint: l.pickDeck,
                          icon: Icons.style_outlined,
                        ),
                      ),
                      DuelScreen(visible: _tab == 3),
                      // Built on opening, so the storage sizes are fresh.
                      _tab == 4
                          ? const SettingsScreen()
                          : const SizedBox.shrink(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _select,
              destinations: [
                for (final (icon, selected, label) in _destinations(l))
                  NavigationDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selected),
                    label: label,
                  ),
              ],
            ),
    );
  }

  void _select(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tab = tab;
      _setsOpened |= tab == 1;
    });
  }

  List<(IconData, IconData, String)> _destinations(AppLocalizations l) => [
    (Icons.search, Icons.search, l.tabCards),
    (Icons.inventory_2_outlined, Icons.inventory_2, l.tabSets),
    (Icons.style_outlined, Icons.style, l.tabDecks),
    (Icons.calculate_outlined, Icons.calculate, l.tabDuel),
    (Icons.settings_outlined, Icons.settings, l.tabSettings),
  ];

  Widget _rail(Size size) {
    final extended = size.width >= 1200;
    return NavigationRail(
      selectedIndex: _tab,
      onDestinationSelected: _select,
      scrollable: true,
      extended: extended,
      minExtendedWidth: 200,
      // A phone on its side has no height for the names.
      labelType: extended || size.height < 480
          ? NavigationRailLabelType.none
          : NavigationRailLabelType.all,
      backgroundColor: context.colors.surfaceContainer,
      destinations: [
        for (final (icon, selected, label) in _destinations(context.l10n))
          NavigationRailDestination(
            icon: Icon(icon),
            selectedIcon: Icon(selected),
            label: Text(label),
          ),
      ],
    );
  }
}
