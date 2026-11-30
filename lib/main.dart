import 'dart:io';

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'screens/categories_screen.dart';
import 'screens/lent_screen.dart';
import 'screens/overview_screen.dart';
import 'screens/stats_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');
  final dir = await getApplicationDocumentsDirectory();
  final store = await AppStore.open(File('${dir.path}/haushaltsbuch.json'));
  runApp(HaushaltsbuchApp(store: store));
}

/// Macht die Daten überall in der App verfügbar.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

class HaushaltsbuchApp extends StatelessWidget {
  const HaushaltsbuchApp({super.key, required this.store, this.checkUpdates = true});

  final AppStore store;
  final bool checkUpdates;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Haushaltsbuch',
          debugShowCheckedModeBanner: false,
          locale: const Locale('de', 'DE'),
          supportedLocales: const [Locale('de', 'DE')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildTheme(store.themeSeed, Brightness.light),
          darkTheme: buildTheme(store.themeSeed, Brightness.dark),
          themeMode: switch (store.themeMode) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          builder: (context, child) {
            final theme = Theme.of(context);
            AppColors.dark = theme.brightness == Brightness.dark;
            AppColors.brand = theme.colorScheme.primary;
            return child!;
          },
          home: HomeShell(checkUpdates: checkUpdates),
        ),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.checkUpdates = true});

  final bool checkUpdates;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    if (widget.checkUpdates) {
      WidgetsBinding.instance.addPostFrameCallback((_) => checkForUpdate(context, silent: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    const screens = [OverviewScreen(), StatsScreen(), LentScreen(), CategoriesScreen()];
    return Scaffold(
      body: IndexedStack(index: _tab, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt),
            label: 'Übersicht',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Statistik',
          ),
          NavigationDestination(icon: Icon(Icons.swap_horiz), label: 'Auslagen'),
          NavigationDestination(icon: Icon(Icons.sell_outlined), selectedIcon: Icon(Icons.sell), label: 'Kategorien'),
        ],
      ),
    );
  }
}
