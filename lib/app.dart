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
    return Scaffold(
      body: Column(
        children: [
          const InstallHint(),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                const CardDataGate(child: CardSearchScreen()),
                // Not before it is looked at, as it fetches pictures.
                _setsOpened
                    ? const CardDataGate(child: SetListScreen())
                    : const SizedBox.shrink(),
                const CardDataGate(child: DeckListScreen()),
                DuelScreen(visible: _tab == 3),
                // Built on opening, so the storage sizes are fresh.
                _tab == 4 ? const SettingsScreen() : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() {
            _tab = i;
            _setsOpened |= i == 1;
          });
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.search),
            label: l.tabCards,
          ),
          NavigationDestination(
            icon: const Icon(Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2),
            label: l.tabSets,
          ),
          NavigationDestination(
            icon: const Icon(Icons.style_outlined),
            selectedIcon: const Icon(Icons.style),
            label: l.tabDecks,
          ),
          NavigationDestination(
            icon: const Icon(Icons.calculate_outlined),
            selectedIcon: const Icon(Icons.calculate),
            label: l.tabDuel,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: l.tabSettings,
          ),
        ],
      ),
    );
  }
}
