import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

/// Liste der gemeinsamen Unternehmungen.
class SplitListScreen extends StatelessWidget {
  const SplitListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Gemeinsam teilen')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () {
          final s = store.newSplit('');
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => SplitDetailScreen(splitId: s.id)));
        },
        icon: const Icon(Icons.add),
        label: const Text('Neue Unternehmung'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text(
            'Zum Beispiel ein Urlaub mit Freunden: Alle Ausgaben eintragen, und die App rechnet aus, wer wem wie viel zahlt.',
            style: TextStyle(color: AppColors.text2),
          ),
          const SizedBox(height: 12),
          if (store.splits.isEmpty)
            Text('Noch keine Unternehmung angelegt.', style: TextStyle(color: AppColors.muted))
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < store.splits.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Builder(
                      builder: (context) {
                        final s = store.splits[i];
                        final total = s.expenses.fold(0.0, (a, x) => a + x.amount);
                        return ListTile(
                          title: Text(
                            s.name.isEmpty ? 'Ohne Namen' : s.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${longDate(s.created)} · ${s.expenses.length} Ausgaben · ${euro(total)}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => SplitDetailScreen(splitId: s.id))),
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

class SplitDetailScreen extends StatefulWidget {
  const SplitDetailScreen({super.key, required this.splitId});

  final String splitId;

  @override
  State<SplitDetailScreen> createState() => _SplitDetailScreenState();
}

class _SplitDetailScreenState extends State<SplitDetailScreen> {
  final _name = TextEditingController();
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  SplitEvent? _find(AppStore store) {
    for (final s in store.splits) {
      if (s.id == widget.splitId) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = _find(store);
    if (s == null) return const Scaffold(body: SizedBox());
    if (!_initialized) {
      _name.text = s.name;
      _initialized = true;
    }
    final result = store.calcSplit(s);
    final me = store.myHousehold.id;
    final total = s.expenses.fold(0.0, (a, x) => a + x.amount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gemeinsam teilen'),
        actions: [
          IconButton(
            tooltip: 'Unternehmung löschen',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await confirm(
                context,
                'Unternehmung löschen?',
                'Alle Ausgaben dieser Unternehmung und offene Ausgleiche unter Auslagen werden entfernt.',
                yes: 'Löschen',
                danger: true,
              );
              if (!ok || !context.mounted) return;
              store.deleteSplit(s);
              Navigator.pop(context);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name der Unternehmung', hintText: 'z. B. Urlaub im Harz'),
            onChanged: (v) => store.renameSplit(s, v.trim()),
          ),
          const SizedBox(height: 16),
          _membersCard(store, s),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Ausgaben',
            children: [
              if (s.expenses.isEmpty)
                Text('Noch keine Ausgaben eingetragen.', style: TextStyle(color: AppColors.muted)),
              for (final x in s.expenses)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(x.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('bezahlt von ${store.householdName(x.payer)} · ${store.ratioText(s, x.present)}'),
                  trailing: Text(euro(x.amount), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                  onTap: () => _expenseSheet(store, s, x),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: s.members.isEmpty ? null : () => _expenseSheet(store, s, null),
                icon: const Icon(Icons.add),
                label: const Text('Ausgabe hinzufügen'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              ),
              if (s.members.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Wähle zuerst oben aus, wer dabei ist.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (s.expenses.isNotEmpty)
            SectionCard(
              title: 'Ergebnis',
              children: [
                Text(
                  'Gesamt ${euro(total)} · ${s.members.length} Personen aus ${result.households.length} Haushalten',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 8),
                for (final h in result.households)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(h.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text(
                                'bezahlt ${euro(result.paid[h.id] ?? 0)} · Anteil ${euro(result.share[h.id] ?? 0)}',
                                style: TextStyle(fontSize: 13, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        _balanceText(result.balance[h.id] ?? 0),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                const Text('So wird ausgeglichen', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                if (result.transfers.isEmpty) const Text('Alles ausgeglichen, niemand muss etwas zahlen.'),
                for (final t in result.transfers) _transferRow(store, s, t, me),
                if (store.splitHasOwnTransfers(s) && !s.booked) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () {
                      store.bookSplit(s);
                      toast(context, 'In Auslagen übernommen.');
                    },
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: const Text('In Auslagen übernehmen'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Übernommen werden nur Beträge, die euch betreffen.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ],
                if (s.booked)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.okBg, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      'In Auslagen übernommen. Änderst du noch etwas, kannst du neu übernehmen.',
                      style: TextStyle(color: AppColors.okFg, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _balanceText(double b) {
    final color = b > 0.005 ? incomeColor : (b < -0.005 ? debtColor : AppColors.muted);
    final text = b.abs() < 0.005 ? '± ${euro(0)}' : '${b > 0 ? '+' : '−'} ${euro(b.abs())}';
    return Text(
      text,
      style: TextStyle(fontWeight: FontWeight.w700, color: color),
    );
  }

  Widget _transferRow(AppStore store, SplitEvent s, Transfer t, String me) {
    final mine = t.from == me || t.to == me;
    final done = s.booked && store.transferSettled(s, t);
    final text = t.from == me
        ? 'Ihr zahlt an ${store.householdName(t.to)}'
        : (t.to == me
              ? '${store.householdName(t.from)} zahlt euch'
              : '${store.householdName(t.from)} zahlt an ${store.householdName(t.to)}');
    final style = TextStyle(color: done ? AppColors.muted : null, decoration: done ? TextDecoration.lineThrough : null);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: mine && !done ? AppColors.okBg : AppColors.soft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(child: Text(text, style: style)),
          if (done)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(10)),
              child: const Text('erledigt', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          Text(euro(t.amount), style: style.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _membersCard(AppStore store, SplitEvent s) {
    return SectionCard(
      title: 'Wer ist dabei?',
      children: [
        Text(
          'Tippe die Personen an, die mitmachen. Gespeicherte Personen stehen beim nächsten Mal wieder zur Auswahl.',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        for (final h in store.households) ...[
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Text(h.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              Text(
                '${store.people.where((p) => p.household == h.id && s.members.contains(p.id)).length} von ${store.people.where((p) => p.household == h.id).length} dabei',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in store.people.where((p) => p.household == h.id))
                FilterChip(
                  label: Text(p.name),
                  selected: s.members.contains(p.id),
                  onSelected: (_) => store.toggleMember(s, p.id),
                ),
              if (store.people.every((p) => p.household != h.id))
                Text('Noch keine Personen', style: TextStyle(color: AppColors.muted)),
            ],
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _addPersonDialog(store, s),
          icon: const Icon(Icons.person_add_alt),
          label: const Text('Neue Person speichern'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  Future<void> _addPersonDialog(AppStore store, SplitEvent s) async {
    final name = TextEditingController();
    final hhName = TextEditingController();
    String hh = store.myHousehold.id;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) {
          return AlertDialog(
            title: const Text('Neue Person'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Name', hintText: 'z. B. Opa Heinz'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: hh,
                    decoration: const InputDecoration(labelText: 'Gehört zu Haushalt'),
                    items: [
                      for (final h in store.households) DropdownMenuItem(value: h.id, child: Text(h.name)),
                      const DropdownMenuItem(value: 'new', child: Text('Neuer Haushalt …')),
                    ],
                    onChanged: (v) => setD(() => hh = v ?? hh),
                  ),
                  if (hh == 'new') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: hhName,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Name des Haushalts',
                        hintText: 'z. B. Familie Schulz',
                      ),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!, style: TextStyle(color: AppColors.error)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
              FilledButton(
                onPressed: () {
                  if (name.text.trim().isEmpty) {
                    setD(() => error = 'Bitte einen Namen eingeben.');
                    return;
                  }
                  var target = hh;
                  if (hh == 'new') {
                    if (hhName.text.trim().isEmpty) {
                      setD(() => error = 'Bitte den Namen des Haushalts eingeben.');
                      return;
                    }
                    target = store.addHousehold(hhName.text).id;
                  }
                  final p = store.addPerson(name.text, target);
                  store.toggleMember(s, p.id);
                  Navigator.pop(c);
                },
                child: const Text('Speichern'),
              ),
            ],
          );
        },
      ),
    );
    name.dispose();
    hhName.dispose();
  }

  Future<void> _expenseSheet(AppStore store, SplitEvent s, SplitExpense? x) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StoreScope(
        store: store,
        child: _ExpenseEditor(split: s, expense: x),
      ),
    );
  }
}

class _ExpenseEditor extends StatefulWidget {
  const _ExpenseEditor({required this.split, this.expense});

  final SplitEvent split;
  final SplitExpense? expense;

  @override
  State<_ExpenseEditor> createState() => _ExpenseEditorState();
}

class _ExpenseEditorState extends State<_ExpenseEditor> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  late String _payer;
  late Set<String> _present;
  String? _error;

  @override
  void initState() {
    super.initState();
    final x = widget.expense;
    _title.text = x?.title ?? '';
    _amount.text = x == null ? '' : moneyInput(x.amount);
    _payer = x?.payer ?? '';
    _present = {...(x?.present ?? widget.split.members)};
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = widget.split;
    final hhs = store.splitHouseholds(s);
    if (!hhs.any((h) => h.id == _payer)) {
      _payer = hhs.any((h) => h.me) ? hhs.firstWhere((h) => h.me).id : (hhs.isEmpty ? '' : hhs.first.id);
    }
    final candidates = {...s.members, ..._present};

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.expense == null ? 'Neue Ausgabe' : 'Ausgabe bearbeiten',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _title,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Was?', hintText: 'z. B. Kino'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Betrag', suffixText: '€'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Bezahlt von', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final h in hhs)
                  ChoiceChip(
                    label: Text(h.name),
                    selected: _payer == h.id,
                    onSelected: (_) => setState(() => _payer = h.id),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Wer war dabei? (${store.ratioText(s, _present)})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            for (final h in hhs) ...[
              const SizedBox(height: 10),
              Text(
                h.name,
                style: TextStyle(fontSize: 14, color: AppColors.text2, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in store.people.where((p) => p.household == h.id && candidates.contains(p.id)))
                    FilterChip(
                      label: Text(p.name),
                      selected: _present.contains(p.id),
                      onSelected: (v) => setState(() => v ? _present.add(p.id) : _present.remove(p.id)),
                    ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                final amount = parseMoney(_amount.text);
                if (_title.text.trim().isEmpty) {
                  setState(() => _error = 'Bitte eintragen, wofür bezahlt wurde.');
                  return;
                }
                if (amount == null || amount <= 0) {
                  setState(() => _error = 'Bitte einen Betrag eingeben, zum Beispiel 88,00.');
                  return;
                }
                if (_present.isEmpty) {
                  setState(() => _error = 'Mindestens eine Person muss dabei gewesen sein.');
                  return;
                }
                final x = SplitExpense(
                  id: widget.expense?.id ?? store.newId(),
                  title: _title.text.trim(),
                  amount: amount,
                  payer: _payer,
                  present: _present.toList(),
                );
                if (widget.expense == null) {
                  store.addSplitExpense(s, x);
                } else {
                  store.replaceSplitExpense(s, x);
                }
                Navigator.pop(context);
              },
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: const Text('Speichern'),
            ),
            if (widget.expense != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () {
                  store.deleteSplitExpense(s, widget.expense!.id);
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Ausgabe löschen'),
                style: TextButton.styleFrom(foregroundColor: AppColors.debt),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
