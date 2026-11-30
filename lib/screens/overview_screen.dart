import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'entry_form.dart';
import 'settings_screen.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int d) => setState(() => _month = addMonths(_month, d));

  Future<void> _openForm([Entry? entry]) async {
    final saved = await Navigator.of(context).push<Entry>(
      MaterialPageRoute(
        builder: (_) => EntryForm(entry: entry, initialMonth: _month),
      ),
    );
    if (saved != null && mounted) {
      setState(() => _month = DateTime(saved.date.year, saved.date.month));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final entries = store.entriesInMonth(_month);
    final spent = store.spentInMonth(_month);
    final income = store.incomeInMonth(_month);
    final budget = store.totalBudget();
    final over = budget > 0 && spent > budget;

    final groups = <DateTime, List<Entry>>{};
    for (final e in entries) {
      groups.putIfAbsent(dateOnly(e.date), () => []).add(e);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Haushaltsbuch'),
        actions: [
          IconButton(
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Kassenzettel'),
      ),
      body: SwipeArea(
        onPrev: () => _shift(-1),
        onNext: () => _shift(1),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            PeriodSwitcher(
              label: monthLabel(_month),
              onPrev: () => _shift(-1),
              onNext: () => _shift(1),
              prevLabel: 'Vorheriger Monat',
              nextLabel: 'Nächster Monat',
            ),
            const SizedBox(height: 12),
            SectionCard(
              children: [
                StatTile(label: 'Ausgegeben im ${monthNames[_month.month - 1]}', value: euro(spent), big: true),
                if (budget > 0) ...[
                  const SizedBox(height: 10),
                  Bar(value: spent / budget, color: over ? overColor : brandColor, height: 12),
                  const SizedBox(height: 6),
                  Text(
                    over
                        ? '${euro(spent - budget)} über dem Budget von ${euro(budget)}'
                        : 'Noch ${euro(budget - spent)} von ${euro(budget)} Budget',
                    style: TextStyle(color: over ? overColor : AppColors.text2),
                  ),
                ],
                const Divider(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(label: 'Einnahmen', value: euro(income), color: incomeColor),
                    ),
                    Expanded(
                      child: StatTile(label: 'Ausgelegt, offen', value: euro(store.owedToMeOpen())),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (entries.isEmpty)
              const _EmptyHint()
            else ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Tipp: Lange auf einen Eintrag drücken, um ihn zu ändern oder zu löschen.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 8),
              for (final day in groups.keys) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          dayLabel(day),
                          style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted),
                        ),
                      ),
                      Text(
                        euro(groups[day]!.where((e) => !e.income).fold(0.0, (a, e) => a + e.amount)),
                        style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < groups[day]!.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _EntryTile(entry: groups[day]![i], onEdit: () => _openForm(groups[day]![i])),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outline),
      ),
      child: Text(
        'In diesem Monat ist noch nichts eingetragen.\nTippe unten auf „Kassenzettel“.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16, color: AppColors.text2),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.onEdit});

  final Entry entry;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final e = entry;
    final cat = e.income ? null : store.categoryById(e.category);
    final parts = [
      e.income ? 'Einnahme: ${e.category}' : (cat?.name ?? 'Ohne Kategorie'),
      if (e.note.isNotEmpty) e.note,
      if (e.isLent) 'für ${e.person}',
    ];
    return Semantics(
      onLongPressHint: 'Bearbeiten',
      child: ListTile(
        onLongPress: onEdit,
        leading: CategoryBadge(
          icon: e.income ? Icons.south : iconFor(cat?.icon ?? 'dots'),
          color: e.income ? incomeColor : Color(cat?.color ?? 0xFF57534E),
        ),
        title: Text(e.shop, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(parts.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Text(
          '${e.income ? '+' : '−'} ${euro(e.amount)}',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: e.income ? incomeColor : null),
        ),
      ),
    );
  }
}
