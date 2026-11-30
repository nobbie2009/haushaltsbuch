import 'package:material_ui/material_ui.dart';

/// Farbschemata, die man in den Einstellungen wählen kann.
const themeSeeds = <(int, String)>[
  (0xFF0F766E, 'Petrol'),
  (0xFF1D4ED8, 'Blau'),
  (0xFF7E22CE, 'Lila'),
  (0xFF15803D, 'Grün'),
  (0xFFC2410C, 'Orange'),
  (0xFFBE185D, 'Beere'),
];

/// Farben, die sich nach hell/dunkel richten. Wird beim Aufbau der App gesetzt.
class AppColors {
  static bool dark = false;
  static Color brand = const Color(0xFF0F766E);

  static Color get text => dark ? const Color(0xFFF5F5F4) : const Color(0xFF1C1917);
  static Color get text2 => dark ? const Color(0xFFD6D3D1) : const Color(0xFF44403C);
  static Color get muted => dark ? const Color(0xFFA8A29E) : const Color(0xFF57534E);
  static Color get border => dark ? const Color(0xFF3A3A3A) : const Color(0xFFE7E5E4);
  static Color get outline => dark ? const Color(0xFF6B6B6B) : const Color(0xFFA8A29E);
  static Color get track => dark ? const Color(0xFF3A3A3A) : const Color(0xFFEDECEA);
  static Color get page => dark ? const Color(0xFF121212) : const Color(0xFFF4F5F7);
  static Color get card => dark ? const Color(0xFF1E1E1E) : Colors.white;
  static Color get soft => dark ? const Color(0xFF2A2A2A) : const Color(0xFFF4F5F7);
  static Color get chip => dark ? const Color(0xFF3A3A3A) : const Color(0xFFE7E5E4);
  static Color get okBg => dark ? const Color(0xFF0B3B2E) : const Color(0xFFECFDF5);
  static Color get okFg => dark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46);
  static Color get error => dark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412);
  static Color get income => dark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
  static Color get debt => dark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  static Color get over => dark ? const Color(0xFFFB923C) : const Color(0xFFC2410C);
  static Color get barLight => Color.alphaBlend(brand.withValues(alpha: dark ? 0.45 : 0.4), card);
}

ThemeData buildTheme(int seed, Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: Color(seed), brightness: b);
  final primary = dark ? scheme.primary : Color(seed);
  final card = dark ? const Color(0xFF1E1E1E) : Colors.white;
  final border = dark ? const Color(0xFF3A3A3A) : const Color(0xFFE7E5E4);
  return ThemeData(
    colorScheme: scheme.copyWith(primary: primary),
    scaffoldBackgroundColor: dark ? const Color(0xFF121212) : const Color(0xFFF4F5F7),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        side: BorderSide(color: border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
      filled: true,
      fillColor: card,
    ),
    appBarTheme: AppBarTheme(backgroundColor: card, surfaceTintColor: card),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      height: 72,
      indicatorColor: primary,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? scheme.onPrimary.withValues(alpha: 1) : null),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? TextStyle(fontWeight: FontWeight.w700, color: primary, fontSize: 13)
            : const TextStyle(fontSize: 12),
      ),
    ),
  );
}
