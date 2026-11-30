import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../main.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  bool _year = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int _y = DateTime.now().year;

  void _shift(int d) => setState(() {
    if (_year) {
      _y += d;
    } else {
      _month = addMonths(_month, d);
    }
  });

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistik')),
      body: SwipeArea(
        onPrev: () => _shift(-1),
        onNext: () => _shift(1),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Monat')),
                ButtonSegment(value: true, label: Text('Jahr')),
              ],
              selected: {_year},
              onSelectionChanged: (s) => setState(() => _year = s.first),
            ),
            const SizedBox(height: 16),
            PeriodSwitcher(
              label: _year ? '$_y' : monthLabel(_month),
              onPrev: () => _shift(-1),
              onNext: () => _shift(1),
              prevLabel: _year ? 'Vorheriges Jahr' : 'Vorheriger Monat',
              nextLabel: _year ? 'Nächstes Jahr' : 'Nächster Monat',
            ),
            const SizedBox(height: 12),
            ...(_year ? _yearView(store) : _monthView(store)),
          ],
        ),
      ),
    );
  }

  List<Widget> _monthView(AppStore store) {
    final spent = store.spentInMonth(_month);
    final prevMonth = addMonths(_month, -1);
    final prev = store.spentInMonth(prevMonth);
    final diff = spent - prev;
    final byCat = store.spentByCategory(_month);
    return [
      SectionCard(
        children: [
          StatTile(label: 'Ausgegeben im ${monthNames[_month.month - 1]}', value: euro(spent), big: true),
          const SizedBox(height: 4),
          Text(
            'Vormonat ${monthNames[prevMonth.month - 1]}: ${euro(prev)} · ${euro(diff.abs())} ${diff >= 0 ? 'mehr' : 'weniger'}',
          ),
        ],
      ),
      const SizedBox(height: 16),
      _CategoryPie(byCat: byCat),
      const SizedBox(height: 16),
      SectionCard(
        title: 'Nach Kategorie',
        children: [
          if (store.categories.isEmpty) const Text('Noch keine Kategorien angelegt.'),
          for (final c in store.categories) ...[
            _CategoryRow(
              name: c.name,
              icon: iconFor(c.icon),
              color: Color(c.color),
              spent: byCat[c.id] ?? 0,
              budget: c.budget,
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    ];
  }

  List<Widget> _yearView(AppStore store) {
    final vals = store.monthTotals(_y);
    final total = vals.fold(0.0, (a, b) => a + b);
    final filled = vals.where((v) => v > 0).length;
    final prevTotal = store.monthTotals(_y - 1).fold(0.0, (a, b) => a + b);
    final now = DateTime.now();
    return [
      SectionCard(
        children: [
          Row(
            children: [
              Expanded(
                child: StatTile(label: _y == now.year ? '$_y bis jetzt' : '$_y gesamt', value: euro(total)),
              ),
              Expanded(
                child: StatTile(label: 'Im Schnitt pro Monat', value: euro(filled == 0 ? 0 : total / filled)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('Vorjahr ${_y - 1}: ${euro(prevTotal)}'),
        ],
      ),
      const SizedBox(height: 16),
      SectionCard(
        title: 'Ausgaben pro Monat',
        children: [
          _MonthBars(values: vals, highlight: _y == now.year ? now.month - 1 : -1),
          const SizedBox(height: 6),
          Text('Beträge in Euro, gerundet.', style: TextStyle(fontSize: 13, color: AppColors.muted)),
        ],
      ),
      const SizedBox(height: 16),
      _CategoryPie(byCat: store.spentByCategoryInYear(_y)),
    ];
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.name,
    required this.icon,
    required this.color,
    required this.spent,
    required this.budget,
  });

  final String name;
  final IconData icon;
  final Color color;
  final double spent;
  final double budget;

  @override
  Widget build(BuildContext context) {
    final over = budget > 0 && spent > budget;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CategoryBadge(icon: icon, color: color, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            Text(euro(spent), style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 6),
        Bar(value: budget > 0 ? spent / budget : (spent > 0 ? 1 : 0), color: over ? overColor : color),
        const SizedBox(height: 4),
        Text(
          budget > 0
              ? 'Budget ${euro(budget)} · ${over ? '${euro(spent - budget)} drüber' : 'noch ${euro(budget - spent)}'}'
              : 'Kein Budget',
          style: TextStyle(fontSize: 13, color: over ? overColor : AppColors.muted),
        ),
      ],
    );
  }
}

/// Kuchendiagramm (Ring) der Ausgaben nach Kategorie.
class _CategoryPie extends StatelessWidget {
  const _CategoryPie({required this.byCat});

  final Map<String, double> byCat;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final slices = <(String, double, Color, IconData)>[];
    var other = 0.0;
    byCat.forEach((id, v) {
      final c = store.categoryById(id);
      if (v <= 0) return;
      if (c == null) {
        other += v;
      } else {
        slices.add((c.name, v, Color(c.color), iconFor(c.icon)));
      }
    });
    if (other > 0) slices.add(('Ohne Kategorie', other, AppColors.outline, Icons.help_outline));
    slices.sort((a, b) => b.$2.compareTo(a.$2));
    final total = slices.fold(0.0, (a, s) => a + s.$2);

    return SectionCard(
      title: 'Aufteilung',
      children: [
        if (total == 0)
          const Text('Noch keine Ausgaben in diesem Zeitraum.')
        else ...[
          Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: Semantics(
                label:
                    'Kuchendiagramm: ${slices.map((s) => '${s.$1} ${(s.$2 / total * 100).round()} Prozent').join(', ')}',
                child: CustomPaint(
                  painter: _PiePainter([for (final s in slices) (s.$2 / total, s.$3)]),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Gesamt', style: TextStyle(color: AppColors.muted)),
                        Text(euro(total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final s in slices)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  CategoryBadge(icon: s.$4, color: s.$3, size: 24),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.$1)),
                  Text('${(s.$2 / total * 100).round()} %', style: TextStyle(color: AppColors.muted)),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 92,
                    child: Text(
                      euro(s.$2),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter(this.parts);

  final List<(double, Color)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 34.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    var start = -math.pi / 2;
    final gap = parts.length > 1 ? 0.02 : 0.0;
    for (final p in parts) {
      final sweep = p.$1 * 2 * math.pi;
      final paint = Paint()
        ..color = p.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawArc(rect, start + gap / 2, math.max(0.001, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_PiePainter old) => true;
}

class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.values, required this.highlight});

  final List<double> values;
  final int highlight;

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold(0.0, math.max);
    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 12; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FittedBox(
                      child: Text(
                        values[i] > 0 ? values[i].round().toString() : '–',
                        style: TextStyle(fontSize: 10, color: AppColors.text2),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      height: maxV == 0 ? 0 : 140 * values[i] / maxV,
                      decoration: BoxDecoration(
                        color: i == highlight ? brandColor : AppColors.barLight,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      child: Text(
                        monthShort[i],
                        style: TextStyle(fontSize: 11, fontWeight: i == highlight ? FontWeight.w700 : FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
