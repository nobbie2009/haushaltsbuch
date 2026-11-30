import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets.dart';
import 'split_screens.dart';

class LentScreen extends StatelessWidget {
  const LentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final items = store.lentItems();
    final openPeople = items.where((i) => i.owedToMe && !i.settled).map((i) => i.person).toSet().length;
    final iOwe = store.iOweOpen();
    return Scaffold(
      appBar: AppBar(title: const Text('Ausgelegtes Geld')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatTile(label: 'Bekommst du noch', value: euro(store.owedToMeOpen())),
                        Text(
                          openPeople == 0
                              ? 'Alles zurückbekommen'
                              : (openPeople == 1 ? 'von 1 Person' : 'von $openPeople Personen'),
                          style: TextStyle(fontSize: 13, color: AppColors.text2),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: StatTile(label: 'Schuldest du noch', value: euro(iOwe), color: iOwe > 0 ? debtColor : null),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SplitListScreen())),
            icon: const Icon(Icons.groups_outlined),
            label: const Text('Gemeinsame Ausgaben aufteilen'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(fontSize: 17),
            ),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            Text(
              'Noch nichts ausgelegt. Beim Erfassen eines Kassenzettels kannst du „Für jemand anderen ausgelegt“ ankreuzen.',
              style: TextStyle(color: AppColors.muted),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Builder(
                      builder: (context) {
                        final it = items[i];
                        final color = it.settled ? AppColors.muted : (it.owedToMe ? AppColors.text : debtColor);
                        final status = it.settled
                            ? (it.owedToMe ? 'zurückbekommen' : 'bezahlt')
                            : (it.owedToMe ? 'schuldet dir' : 'du schuldest');
                        return Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it.person,
                                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: color),
                                    ),
                                    if (it.subtitle.isNotEmpty)
                                      Text(it.subtitle, style: TextStyle(fontSize: 14, color: AppColors.muted)),
                                    Text(
                                      '${euro(it.amount)} · $status',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: color,
                                        decoration: it.settled ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                    if (it.settled && it.settledAt != null)
                                      Text(
                                        'erledigt am ${dateTimeLabel(it.settledAt!)}',
                                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                                      ),
                                    if (it.settled && it.remove == null && it.groupLabel != null)
                                      Text(
                                        'Entfernen geht, wenn alle Posten von „${it.groupLabel}“ erledigt sind.',
                                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  it.settled
                                      ? OutlinedButton(onPressed: it.toggle, child: const Text('Wieder offen'))
                                      : FilledButton(
                                          onPressed: it.toggle,
                                          child: Text(it.owedToMe ? 'Erledigt' : 'Bezahlt'),
                                        ),
                                  if (it.remove != null)
                                    TextButton.icon(
                                      onPressed: () async {
                                        final group = it.groupLabel;
                                        final ok = await confirm(
                                          context,
                                          'Aus Auslagen entfernen?',
                                          group != null
                                              ? 'Alle erledigten Posten von „$group“ werden aus den Auslagen entfernt.'
                                              : 'Der Posten verschwindet aus den Auslagen. Der Kassenzettel selbst bleibt erhalten.',
                                          yes: 'Entfernen',
                                          danger: true,
                                        );
                                        if (ok) it.remove!();
                                      },
                                      icon: const Icon(Icons.delete_outline, size: 20),
                                      label: const Text('Entfernen'),
                                      style: TextButton.styleFrom(foregroundColor: AppColors.debt),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
