import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Kassenzettel oder Einnahme erfassen bzw. bearbeiten.
class EntryForm extends StatefulWidget {
  const EntryForm({super.key, this.entry, required this.initialMonth});

  final Entry? entry;
  final DateTime initialMonth;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  late bool _income;
  late DateTime _date;
  late String _category;
  late bool _lent;
  bool _net = true;
  final _amount = TextEditingController();
  final _shop = TextEditingController();
  final _note = TextEditingController();
  final _person = TextEditingController();
  String? _error;

  bool get _editing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    final now = DateTime.now();
    final inMonth = widget.initialMonth.year == now.year && widget.initialMonth.month == now.month;
    _income = e?.income ?? false;
    _date = e?.date ?? (inMonth ? dateOnly(now) : widget.initialMonth);
    _category = e?.category ?? '';
    _lent = e?.isLent ?? false;
    if (e != null) {
      _amount.text = moneyInput(e.amount);
      _shop.text = e.shop;
      _note.text = e.note;
      _person.text = e.person ?? '';
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _shop.dispose();
    _note.dispose();
    _person.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  void _save() {
    final store = StoreScope.of(context);
    final amount = parseMoney(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Bitte einen Betrag eingeben, zum Beispiel 12,50.');
      return;
    }
    if (!_income && _shop.text.trim().isEmpty) {
      setState(() => _error = 'Bitte eintragen, wo eingekauft wurde.');
      return;
    }
    var cat = _category;
    if (_income) {
      if (!incomeTypes.contains(cat)) cat = incomeTypes.first;
    } else if (store.categoryById(cat) == null) {
      if (store.categories.isEmpty) {
        setState(() => _error = 'Bitte zuerst unter „Kategorien“ eine Kategorie anlegen.');
        return;
      }
      cat = store.categories.first.id;
    }
    final lent = !_income && _lent && _person.text.trim().isNotEmpty;
    final old = widget.entry;
    final e = Entry(
      id: old?.id ?? store.newId(),
      date: _date,
      shop: _shop.text.trim().isEmpty ? (_income ? cat : '') : _shop.text.trim(),
      category: cat,
      amount: amount,
      note: _note.text.trim(),
      income: _income,
      person: lent ? _person.text.trim() : null,
      settled: lent && old != null && old.isLent ? old.settled : false,
      settledAt: lent && old != null && old.isLent ? old.settledAt : null,
      lentHidden: lent && old != null && old.isLent ? old.lentHidden : false,
    );
    store.replaceEntry(e);
    if (lent && _net && store.openWith(e.person!).$2 > 0.005) store.netWith(e.person!);
    Navigator.pop(context, e);
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      'Eintrag löschen?',
      'Das lässt sich nicht rückgängig machen.',
      yes: 'Löschen',
      danger: true,
    );
    if (!ok || !mounted) return;
    StoreScope.of(context).deleteEntry(widget.entry!.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (!_income && store.categoryById(_category) == null && store.categories.isNotEmpty) {
      _category = store.categories.first.id;
    }
    if (_income && !incomeTypes.contains(_category)) _category = incomeTypes.first;
    const gap = SizedBox(height: 16);

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Eintrag bearbeiten' : 'Neuer Eintrag')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Ausgabe'), icon: Icon(Icons.north_east)),
              ButtonSegment(value: true, label: Text('Einnahme'), icon: Icon(Icons.south_west)),
            ],
            selected: {_income},
            onSelectionChanged: (s) => setState(() {
              _income = s.first;
              _category = _income ? incomeTypes.first : (store.categories.isEmpty ? '' : store.categories.first.id);
            }),
          ),
          gap,
          TextField(
            controller: _amount,
            autofocus: !_editing,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(labelText: 'Betrag', hintText: '0,00', suffixText: '€'),
            onChanged: (_) => setState(() => _error = null),
          ),
          gap,
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Datum', suffixIcon: Icon(Icons.calendar_today_outlined)),
              child: Text('${dayLabel(_date)}${_date.year}', style: const TextStyle(fontSize: 17)),
            ),
          ),
          gap,
          if (_income)
            TextField(
              controller: _shop,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Von wem (freiwillig)',
                hintText: 'z. B. Arbeitgeber, Rentenkasse',
              ),
            )
          else
            Autocomplete<String>(
              initialValue: TextEditingValue(text: _shop.text),
              optionsBuilder: (v) {
                final q = v.text.trim().toLowerCase();
                if (q.isEmpty) return const Iterable<String>.empty();
                return store.knownShops().where((s) => s.toLowerCase().startsWith(q)).take(5);
              },
              onSelected: (s) => _shop.text = s,
              fieldViewBuilder: (context, controller, focus, onSubmit) {
                return TextField(
                  controller: controller,
                  focusNode: focus,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Geschäft', hintText: 'z. B. Edeka'),
                  onChanged: (v) {
                    _shop.text = v;
                    if (_error != null) setState(() => _error = null);
                  },
                );
              },
            ),
          gap,
          Text(_income ? 'Art der Einnahme' : 'Kategorie', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _income
                ? [
                    for (final t in incomeTypes)
                      ChoiceChip(
                        label: Text(t),
                        selected: _category == t,
                        onSelected: (_) => setState(() => _category = t),
                      ),
                  ]
                : [
                    for (final c in store.categories)
                      ChoiceChip(
                        avatar: CategoryBadge(icon: iconFor(c.icon), color: Color(c.color), size: 24),
                        label: Text(c.name),
                        selected: _category == c.id,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _category = c.id),
                      ),
                  ],
          ),
          gap,
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: _income ? 'Notiz (freiwillig)' : 'Wofür (freiwillig)',
              hintText: _income ? 'z. B. Nebenjob, Erstattung Brille' : 'z. B. Wocheneinkauf',
            ),
          ),
          if (!_income) ...[
            gap,
            Card(
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _lent,
                    onChanged: (v) => setState(() => _lent = v ?? false),
                    title: const Text('Für jemand anderen ausgelegt'),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  if (_lent)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: TextField(
                        controller: _person,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Für wen?', hintText: 'z. B. Frau Krause'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  if (_lent && store.openWith(_person.text).$2 > 0.005)
                    CheckboxListTile(
                      value: _net,
                      onChanged: (v) => setState(() => _net = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text('Mit meiner Schuld verrechnen'),
                      subtitle: Text(
                        'Du schuldest ${_person.text.trim()} noch ${euro(store.openWith(_person.text).$2)}.',
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[gap, Text(_error!, style: TextStyle(color: AppColors.error, fontSize: 15))],
          gap,
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: const Text('Speichern', style: TextStyle(fontSize: 17)),
          ),
          if (_editing) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Eintrag löschen'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.debt,
                side: BorderSide(color: AppColors.debt),
                minimumSize: const Size.fromHeight(52),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
