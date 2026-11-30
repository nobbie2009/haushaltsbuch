import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Symbole, die man einer Kategorie geben kann.
const categoryIcons = <String, (String, IconData)>{
  'cart': ('Einkaufswagen', Icons.shopping_cart_outlined),
  'drop': ('Drogerie', Icons.water_drop_outlined),
  'box': ('Paket', Icons.inventory_2_outlined),
  'home': ('Haus', Icons.home_outlined),
  'dots': ('Sonstiges', Icons.more_horiz),
  'gift': ('Geschenk', Icons.card_giftcard_outlined),
  'car': ('Auto', Icons.directions_car_outlined),
  'heart': ('Gesundheit', Icons.favorite_outline),
  'shirt': ('Kleidung', Icons.checkroom_outlined),
  'book': ('Bücher, Schule', Icons.menu_book_outlined),
  'food': ('Essen gehen', Icons.restaurant_outlined),
  'bolt': ('Strom, Nebenkosten', Icons.bolt_outlined),
  'pet': ('Haustier', Icons.pets_outlined),
  'phone': ('Handy, Internet', Icons.smartphone_outlined),
  'sport': ('Freizeit', Icons.sports_soccer_outlined),
  'travel': ('Urlaub', Icons.luggage_outlined),
};

IconData iconFor(String key) => (categoryIcons[key] ?? categoryIcons['dots']!).$2;

/// Farben mit genug Kontrast für weiße Symbole.
const categoryColors = <(int, String)>[
  (0xFF0F766E, 'Petrol'),
  (0xFF15803D, 'Grün'),
  (0xFF1D4ED8, 'Blau'),
  (0xFF0369A1, 'Himmelblau'),
  (0xFF7E22CE, 'Lila'),
  (0xFFBE185D, 'Pink'),
  (0xFFB91C1C, 'Rot'),
  (0xFFC2410C, 'Orange'),
  (0xFFA16207, 'Ocker'),
  (0xFF57534E, 'Grau'),
];

Color get incomeColor => AppColors.income;
Color get overColor => AppColors.over;
Color get debtColor => AppColors.debt;
Color get brandColor => AppColors.brand;

/// Einnahme-Arten.
const incomeTypes = ['Gehalt', 'Rente', 'Erstattung', 'Sonstiges'];

/// Rundes Symbol einer Kategorie.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, required this.icon, required this.color, this.size = 40});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: size * 0.55),
    );
  }
}
