import 'dart:io';

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'screens/categories_screen.dart';
import 'screens/lent_screen.dart';
import 'screens/overview_screen.dart';
import 'screens/stats_screen.dart';
import 'store.dart';
import 'sync/google_auth.dart';
import 'sync/sync_service.dart';
import 'theme.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('de_DE');
  final dir = await getApplicationDocumentsDirectory();
  final store = await AppStore.open(File('${dir.path}/haushaltsbuch.json'));
  final sync = SyncService(store: store, dir: dir, auth: GoogleAuth());
  runApp(HaushaltsbuchApp(store: store, sync: sync, checkUpdates: !Platform.isIOS));
  // Der Abgleich startet im Hintergrund, die App ist sofort bedienbar.
  sync.start();
}

/// Macht den Abgleich (gemeinsames Buch) überall erreichbar. Null in Tests.
class SyncScope extends InheritedWidget {
  const SyncScope({super.key, required this.sync, required super.child});

  final SyncService? sync;

  static SyncService? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SyncScope>()?.sync;

  @override
  bool updateShouldNotify(SyncScope oldWidget) => sync != oldWidget.sync;
}

/// Macht die Daten überall in der App verfügbar.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

class HaushaltsbuchApp extends StatelessWidget {
  const HaushaltsbuchApp({super.key, required this.store, this.sync, this.checkUpdates = true});

  final AppStore store;
  final SyncService? sync;
  final bool checkUpdates;

  @override
  Widget build(BuildContext context) {
    return SyncScope(
      sync: sync,
      child: StoreScope(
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
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // Beim Zurückkehren in die App gleich nach Neuem im gemeinsamen Buch schauen.
    _lifecycle = AppLifecycleListener(onResume: () => SyncScope.of(context)?.sync());
    if (widget.checkUpdates) {
      WidgetsBinding.instance.addPostFrameCallback((_) => checkForUpdate(context, silent: true));
    }
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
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
