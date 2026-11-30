import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../icons.dart';
import '../main.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final month = DateTime(DateTime.now().year, DateTime.now().month);
    final spent = store.spentByCategory(month);
    return Scaffold(
      appBar: AppBar(title: const Text('Kategorien')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showCategoryEditor(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Neue Kategorie'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text('Ausgaben im ${monthLabel(month)}', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                if (store.categories.isEmpty)
                  const Padding(padding: EdgeInsets.all(16), child: Text('Noch keine Kategorien.')),
                for (var i = 0; i < store.categories.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _CategoryTile(category: store.categories[i], spent: spent[store.categories[i].id] ?? 0),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Das Budget ist nur ein Richtwert. Die App zeigt an, wenn es knapp wird, sperrt aber nichts.',
            style: TextStyle(fontSize: 14, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.spent});

  final ExpenseCategory category;
  final double spent;

  @override
  Widget build(BuildContext context) {
    final c = category;
    final over = c.budget > 0 && spent > c.budget;
    return InkWell(
      onTap: () => showCategoryEditor(context, c),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CategoryBadge(icon: iconFor(c.icon), color: Color(c.color), size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                ),
                Text(
                  c.budget > 0 ? 'Budget ${euro(c.budget)}' : 'Kein Budget',
                  style: TextStyle(color: AppColors.text2),
                ),
                const SizedBox(width: 4),
                Icon(Icons.edit_outlined, size: 20, color: AppColors.muted),
              ],
            ),
            if (c.budget > 0) ...[
              const SizedBox(height: 10),
              Bar(value: spent / c.budget, color: over ? overColor : Color(c.color), height: 8),
            ],
            const SizedBox(height: 6),
            Text(
              '${euro(spent)} ausgegeben${c.budget > 0 ? ' · ${over ? '${euro(spent - c.budget)} drüber' : 'noch ${euro(c.budget - spent)}'}' : ''}',
              style: TextStyle(fontSize: 14, color: over ? overColor : AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCategoryEditor(BuildContext context, ExpenseCategory? c) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => StoreScope(
      store: StoreScope.of(context),
      child: _CategoryEditor(category: c),
    ),
  );
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({this.category});

  final ExpenseCategory? category;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  final _name = TextEditingController();
  final _budget = TextEditingController();
  late String _icon;
  int? _color;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    _name.text = c?.name ?? '';
    _budget.text = c != null && c.budget > 0 ? moneyInput(c.budget) : '';
    _icon = c?.icon ?? 'gift';
    _color = c?.color;
  }

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  void _save(AppStore store) {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Bitte einen Namen eingeben.');
      return;
    }
    final dup = store.categories.any((x) => x != widget.category && x.name.toLowerCase() == name.toLowerCase());
    if (dup) {
      setState(() => _error = 'Diese Kategorie gibt es schon.');
      return;
    }
    final budgetText = _budget.text.trim();
    final budget = budgetText.isEmpty ? 0.0 : parseMoney(budgetText);
    if (budget == null) {
      setState(() => _error = 'Das Budget ist keine gültige Zahl.');
      return;
    }
    final color = _color ?? nextCategoryColor(store);
    if (widget.category == null) {
      store.addCategory(name, budget, color, _icon);
    } else {
      store.updateCategory(widget.category!, name: name, budget: budget, color: color, icon: _icon);
    }
    Navigator.pop(context);
  }

  Future<void> _delete(AppStore store) async {
    final c = widget.category!;
    if (store.categoryInUse(c)) {
      toast(context, 'Die Kategorie wird noch von Einträgen benutzt und kann nicht gelöscht werden.');
      return;
    }
    final ok = await confirm(
      context,
      '„${c.name}“ löschen?',
      'Die Kategorie wird entfernt.',
      yes: 'Löschen',
      danger: true,
    );
    if (!ok || !mounted) return;
    store.deleteCategory(c);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final color = _color ?? nextCategoryColor(store);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.category == null ? 'Neue Kategorie' : 'Kategorie bearbeiten',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name', hintText: 'z. B. Geschenke'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _budget,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Monatsbudget (freiwillig)',
                hintText: 'leer = kein Budget',
                suffixText: '€',
              ),
            ),
            const SizedBox(height: 16),
            const Text('Symbol', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in categoryIcons.entries)
                  Semantics(
                    selected: _icon == e.key,
                    button: true,
                    label: e.value.$1,
                    child: InkWell(
                      onTap: () => setState(() => _icon = e.key),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _icon == e.key ? Color(color) : AppColors.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _icon == e.key ? AppColors.text : AppColors.border,
                            width: _icon == e.key ? 2 : 1,
                          ),
                        ),
                        child: Icon(e.value.$2, color: _icon == e.key ? Colors.white : AppColors.text),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Farbe', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in categoryColors)
                  Semantics(
                    selected: color == c.$1,
                    button: true,
                    label: c.$2,
                    child: InkWell(
                      onTap: () => setState(() => _color = c.$1),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(c.$1),
                          shape: BoxShape.circle,
                          border: color == c.$1 ? Border.all(color: AppColors.text, width: 3) : null,
                        ),
                        child: color == c.$1 ? const Icon(Icons.check, color: Colors.white) : null,
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _save(store),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: const Text('Speichern'),
            ),
            if (widget.category != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => _delete(store),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Kategorie löschen'),
                style: TextButton.styleFrom(foregroundColor: AppColors.debt),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
