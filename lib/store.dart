import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'format.dart';
import 'icons.dart';
import 'models.dart';

/// Hält alle Daten und speichert sie als JSON-Datei auf dem Handy.
class AppStore extends ChangeNotifier {
  AppStore({this.file}) {
    _reset();
  }

  /// Datei, in die gespeichert wird. Ohne Datei (z. B. in Tests) wird nichts gespeichert.
  final File? file;

  static const dataVersion = 1;

  late List<ExpenseCategory> categories;
  late List<Entry> entries;
  late List<Debt> debts;
  late List<Household> households;
  late List<Person> people;
  late List<SplitEvent> splits;

  /// Farbschema (Startfarbe) und Hell/Dunkel: 'system', 'light' oder 'dark'.
  int themeSeed = 0xFF0F766E;
  String themeMode = 'system';

  final _rnd = Random();

  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(1 << 20).toRadixString(36)}';

  void _reset() {
    categories = [
      ExpenseCategory(id: 'c-lebensmittel', name: 'Lebensmittel', color: 0xFF0F766E, icon: 'cart'),
      ExpenseCategory(id: 'c-drogerie', name: 'Drogerie', color: 0xFF7E22CE, icon: 'drop'),
      ExpenseCategory(id: 'c-online', name: 'Online', color: 0xFF1D4ED8, icon: 'box'),
      ExpenseCategory(id: 'c-haushalt', name: 'Haushalt', color: 0xFFC2410C, icon: 'home'),
      ExpenseCategory(id: 'c-sonstiges', name: 'Sonstiges', color: 0xFF57534E, icon: 'dots'),
    ];
    entries = [];
    debts = [];
    households = [Household(id: 'h-wir', name: 'Wir', me: true)];
    people = [];
    splits = [];
  }

  // ---------------------------------------------------------------- Laden und Speichern

  static Future<AppStore> open(File file) async {
    final store = AppStore(file: file);
    if (await file.exists()) {
      try {
        store.importJson(await file.readAsString(), save: false);
      } catch (_) {
        // Beschädigte Datei nicht überschreiben, sondern beiseitelegen.
        await file.copy('${file.path}.defekt-${DateTime.now().millisecondsSinceEpoch}');
      }
    }
    return store;
  }

  Map<String, dynamic> toJson() => {
    'app': 'haushaltsbuch',
    'version': dataVersion,
    'exported': DateTime.now().toIso8601String(),
    'categories': categories.map((e) => e.toJson()).toList(),
    'entries': entries.map((e) => e.toJson()).toList(),
    'debts': debts.map((e) => e.toJson()).toList(),
    'households': households.map((e) => e.toJson()).toList(),
    'people': people.map((e) => e.toJson()).toList(),
    'splits': splits.map((e) => e.toJson()).toList(),
    'settings': {'themeSeed': themeSeed, 'themeMode': themeMode},
  };

  String exportJson() => const JsonEncoder.withIndent(' ').convert(toJson());

  /// Ersetzt alle Daten durch den Inhalt einer Sicherung. Wirft bei ungültigen Daten.
  void importJson(String text, {bool save = true}) {
    final j = jsonDecode(text);
    if (j is! Map || j['app'] != 'haushaltsbuch') {
      throw const FormatException('Das ist keine Sicherung des Haushaltsbuchs.');
    }
    _loadData(j);
    final st = j['settings'];
    if (st is Map) {
      themeSeed = (st['themeSeed'] as num?)?.toInt() ?? themeSeed;
      themeMode = (st['themeMode'] as String?) ?? themeMode;
    }
    if (save) _changed();
  }

  void _loadData(Map j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] as List?) ?? const []).map((e) => f(Map<String, dynamic>.from(e as Map))).toList();
    final c = list('categories', ExpenseCategory.fromJson);
    final e = list('entries', Entry.fromJson);
    final d = list('debts', Debt.fromJson);
    final h = list('households', Household.fromJson);
    final p = list('people', Person.fromJson);
    final s = list('splits', SplitEvent.fromJson);
    categories = c;
    entries = e;
    debts = d;
    households = h.isEmpty ? [Household(id: 'h-wir', name: 'Wir', me: true)] : h;
    people = p;
    splits = s;
  }

  /// Übernimmt Daten aus dem Abgleich mit dem gemeinsamen Buch. Einstellungen wie das Farbschema bleiben.
  void applySyncedData(Map<String, dynamic> data) {
    _loadData(data);
    _changed();
  }

  /// Zählt jede Änderung mit. Der Abgleich erkennt daran, ob sich zwischendurch etwas getan hat.
  int revision = 0;

  Future<void>? _pending;
  bool _dirty = false;

  void _changed() {
    revision++;
    notifyListeners();
    _scheduleSave();
  }

  void _scheduleSave() {
    if (file == null) return;
    _dirty = true;
    _pending ??= _saveLoop();
  }

  Future<void> _saveLoop() async {
    while (_dirty) {
      _dirty = false;
      final tmp = File('${file!.path}.tmp');
      await tmp.writeAsString(exportJson(), flush: true);
      await tmp.rename(file!.path);
    }
    _pending = null;
  }

  /// Wartet, bis alles gespeichert ist.
  Future<void> flush() async {
    while (_pending != null) {
      await _pending;
    }
  }

  void setTheme({int? seed, String? mode}) {
    if (seed != null) themeSeed = seed;
    if (mode != null) themeMode = mode;
    _changed();
  }

  // ---------------------------------------------------------------- Kategorien

  ExpenseCategory? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  void addCategory(String name, double budget, int color, String icon) {
    categories.add(ExpenseCategory(id: newId(), name: name.trim(), budget: budget, color: color, icon: icon));
    _changed();
  }

  void updateCategory(
    ExpenseCategory c, {
    required String name,
    required double budget,
    required int color,
    required String icon,
  }) {
    c
      ..name = name.trim()
      ..budget = budget
      ..color = color
      ..icon = icon;
    _changed();
  }

  bool categoryInUse(ExpenseCategory c) => entries.any((e) => !e.income && e.category == c.id);

  void deleteCategory(ExpenseCategory c) {
    categories.remove(c);
    _changed();
  }

  // ---------------------------------------------------------------- Einträge

  void addEntry(Entry e) {
    entries.add(e);
    _changed();
  }

  void replaceEntry(Entry e) {
    final i = entries.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      entries[i] = e;
    } else {
      entries.add(e);
    }
    _changed();
  }

  void deleteEntry(String id) {
    entries.removeWhere((e) => e.id == id);
    _changed();
  }

  void toggleEntrySettled(Entry e) {
    e.settled = !e.settled;
    e.settledAt = e.settled ? DateTime.now() : null;
    e.netted = false;
    _changed();
  }

  List<Entry> entriesInMonth(DateTime month) =>
      entries.where((e) => e.date.year == month.year && e.date.month == month.month).toList()..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });

  double spentInMonth(DateTime month) =>
      entriesInMonth(month).where((e) => !e.income).fold(0.0, (a, e) => a + e.amount);

  double incomeInMonth(DateTime month) =>
      entriesInMonth(month).where((e) => e.income).fold(0.0, (a, e) => a + e.amount);

  Map<String, double> spentByCategory(DateTime month) {
    final m = <String, double>{};
    for (final e in entriesInMonth(month).where((e) => !e.income)) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return m;
  }

  Map<String, double> spentByCategoryInYear(int year) {
    final m = <String, double>{};
    for (final e in entries.where((e) => !e.income && e.date.year == year)) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return m;
  }

  /// Ausgaben je Monat eines Jahres (12 Werte).
  List<double> monthTotals(int year) {
    final v = List<double>.filled(12, 0);
    for (final e in entries) {
      if (!e.income && e.date.year == year) v[e.date.month - 1] += e.amount;
    }
    return v;
  }

  double totalBudget() => categories.fold(0.0, (a, c) => a + c.budget);

  /// Namen, die schon einmal als Geschäft verwendet wurden (für Vorschläge).
  List<String> knownShops() {
    final counts = <String, int>{};
    for (final e in entries.where((e) => !e.income)) {
      counts[e.shop] = (counts[e.shop] ?? 0) + 1;
    }
    final l = counts.keys.where((s) => s.isNotEmpty).toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return l;
  }

  // ---------------------------------------------------------------- Auslagen

  List<LentItem> lentItems() {
    final items = <LentItem>[
      for (final e in entries.where((e) => e.isLent && !e.lentHidden))
        LentItem(
          person: e.person!,
          subtitle: [e.shop, shortDate(e.date), if (e.note.isNotEmpty) e.note].join(' · '),
          amount: e.amount,
          owedToMe: true,
          settled: e.settled,
          settledAt: e.settledAt,
          netted: e.netted,
          date: e.date,
          toggle: () => toggleEntrySettled(e),
          remove: e.settled ? () => hideLentEntry(e) : null,
        ),
      for (final d in debts)
        LentItem(
          person: d.person,
          subtitle: d.note,
          amount: d.amount,
          owedToMe: d.owedToMe,
          settled: d.settled,
          settledAt: d.settledAt,
          netted: d.netted,
          date: d.date,
          toggle: () => toggleDebt(d),
          remove: _debtGroupSettled(d) ? () => removeDebtGroup(d) : null,
          groupLabel: d.splitId == null ? null : _splitName(d.splitId!),
        ),
    ];
    items.sort((a, b) {
      if (a.settled != b.settled) return a.settled ? 1 : -1;
      return b.date.compareTo(a.date);
    });
    return items;
  }

  String? _splitName(String id) {
    for (final s in splits) {
      if (s.id == id) return s.name.isEmpty ? 'Gemeinsame Unternehmung' : s.name;
    }
    return null;
  }

  /// Alle Posten derselben Unternehmung erledigt?
  bool _debtGroupSettled(Debt d) {
    if (!d.settled) return false;
    if (d.splitId == null) return true;
    return debts.where((x) => x.splitId == d.splitId).every((x) => x.settled);
  }

  /// Entfernt eine erledigte Auslage (bei Unternehmungen alle zugehörigen Posten).
  void removeDebtGroup(Debt d) {
    if (!_debtGroupSettled(d)) return;
    if (d.splitId == null) {
      debts.remove(d);
    } else {
      debts.removeWhere((x) => x.splitId == d.splitId);
    }
    _changed();
  }

  /// Blendet eine erledigte Auslage aus. Der Kassenzettel selbst bleibt erhalten.
  void hideLentEntry(Entry e) {
    if (!e.settled) return;
    e.lentHidden = true;
    _changed();
  }

  double owedToMeOpen() => lentItems().where((i) => i.owedToMe && !i.settled).fold(0.0, (a, i) => a + i.amount);

  double iOweOpen() => lentItems().where((i) => !i.owedToMe && !i.settled).fold(0.0, (a, i) => a + i.amount);

  // ---------------------------------------------------------------- Verrechnen

  static String _key(String name) => name.trim().toLowerCase();

  /// Offene Beträge mit einer Person: was sie uns schuldet und was wir ihr schulden.
  (double owedToMe, double iOwe) openWith(String person) {
    final k = _key(person);
    var inn = 0.0, out = 0.0;
    for (final e in entries) {
      if (e.isLent && !e.settled && _key(e.person!) == k) inn += e.amount;
    }
    for (final d in debts) {
      if (d.settled || _key(d.person) != k) continue;
      if (d.owedToMe) {
        inn += d.amount;
      } else {
        out += d.amount;
      }
    }
    return (inn, out);
  }

  /// Personen, bei denen es offene Beträge in beide Richtungen gibt.
  List<String> nettablePeople() {
    final names = <String, String>{};
    for (final e in entries.where((e) => e.isLent && !e.settled)) {
      names[_key(e.person!)] = e.person!;
    }
    for (final d in debts.where((d) => !d.settled)) {
      names.putIfAbsent(_key(d.person), () => d.person);
    }
    return names.values.where((n) {
      final (a, b) = openWith(n);
      return a > 0.005 && b > 0.005;
    }).toList();
  }

  /// Rechnet alle offenen Beträge mit einer Person gegeneinander auf.
  /// Alle beteiligten Posten werden als verrechnet erledigt, der Rest bleibt als neuer offener Posten.
  void netWith(String person) {
    final (inn, out) = openWith(person);
    if (inn <= 0.005 || out <= 0.005) return;
    final k = _key(person);
    final now = DateTime.now();
    for (final e in entries) {
      if (e.isLent && !e.settled && _key(e.person!) == k) {
        e
          ..settled = true
          ..settledAt = now
          ..netted = true;
      }
    }
    for (final d in debts) {
      if (!d.settled && _key(d.person) == k) {
        d
          ..settled = true
          ..settledAt = now
          ..netted = true;
      }
    }
    final rest = ((inn - out) * 100).roundToDouble() / 100;
    if (rest.abs() > 0.005) {
      debts.add(
        Debt(
          id: newId(),
          person: person.trim(),
          amount: rest.abs(),
          owedToMe: rest > 0,
          date: dateOnly(now),
          note: 'Rest nach Verrechnung (${euro(inn)} gegen ${euro(out)})',
        ),
      );
    }
    _changed();
  }

  void toggleDebt(Debt d) {
    d.settled = !d.settled;
    d.settledAt = d.settled ? DateTime.now() : null;
    d.netted = false;
    _changed();
  }

  // ---------------------------------------------------------------- Personen und Haushalte

  Household get myHousehold => households.firstWhere((h) => h.me, orElse: () => households.first);

  Household? householdById(String id) {
    for (final h in households) {
      if (h.id == id) return h;
    }
    return null;
  }

  Person? personById(String id) {
    for (final p in people) {
      if (p.id == id) return p;
    }
    return null;
  }

  Household addHousehold(String name) {
    final h = Household(id: newId(), name: name.trim());
    households.add(h);
    _changed();
    return h;
  }

  void renameHousehold(Household h, String name) {
    h.name = name.trim();
    _changed();
  }

  Person addPerson(String name, String householdId) {
    final p = Person(id: newId(), name: name.trim(), household: householdId);
    people.add(p);
    _changed();
    return p;
  }

  // ---------------------------------------------------------------- Teilen-Rechner

  SplitEvent newSplit(String name) {
    final s = SplitEvent(id: newId(), name: name, created: dateOnly(DateTime.now()));
    splits.insert(0, s);
    _changed();
    return s;
  }

  void deleteSplit(SplitEvent s) {
    splits.remove(s);
    debts.removeWhere((d) => d.splitId == s.id && !d.settled);
    _changed();
  }

  void renameSplit(SplitEvent s, String name) {
    s.name = name;
    _changed();
  }

  void toggleMember(SplitEvent s, String personId) {
    if (s.members.contains(personId)) {
      s.members.remove(personId);
    } else {
      s.members.add(personId);
    }
    s.booked = false;
    _changed();
  }

  void addSplitExpense(SplitEvent s, SplitExpense x) {
    s.expenses.add(x);
    s.booked = false;
    _changed();
  }

  void replaceSplitExpense(SplitEvent s, SplitExpense x) {
    final i = s.expenses.indexWhere((e) => e.id == x.id);
    if (i >= 0) s.expenses[i] = x;
    s.booked = false;
    _changed();
  }

  void deleteSplitExpense(SplitEvent s, String id) {
    s.expenses.removeWhere((e) => e.id == id);
    s.booked = false;
    _changed();
  }

  /// Haushalte, die an einer Unternehmung beteiligt sind, in fester Reihenfolge.
  List<Household> splitHouseholds(SplitEvent s) {
    final used = <String>{};
    for (final pid in s.members) {
      final p = personById(pid);
      if (p != null) used.add(p.household);
    }
    for (final x in s.expenses) {
      used.add(x.payer);
      for (final pid in x.present) {
        final p = personById(pid);
        if (p != null) used.add(p.household);
      }
    }
    return households.where((h) => used.contains(h.id)).toList();
  }

  /// Anzahl anwesender Personen je Haushalt.
  Map<String, int> countByHousehold(Iterable<String> present) {
    final c = <String, int>{};
    for (final pid in present) {
      final p = personById(pid);
      if (p != null) c[p.household] = (c[p.household] ?? 0) + 1;
    }
    return c;
  }

  String ratioText(SplitEvent s, Iterable<String> present) {
    final c = countByHousehold(present);
    return splitHouseholds(s).map((h) => '${c[h.id] ?? 0}').join(' : ');
  }

  SplitResult calcSplit(SplitEvent s) {
    final hhs = splitHouseholds(s);
    final paid = {for (final h in hhs) h.id: 0.0};
    final share = {for (final h in hhs) h.id: 0.0};
    for (final x in s.expenses) {
      final c = countByHousehold(x.present);
      final total = c.values.fold(0, (a, b) => a + b);
      if (total == 0) continue;
      paid[x.payer] = (paid[x.payer] ?? 0) + x.amount;
      for (final h in hhs) {
        share[h.id] = share[h.id]! + x.amount * (c[h.id] ?? 0) / total;
      }
    }
    double r(double v) => (v * 100).roundToDouble() / 100;
    final bal = {for (final h in hhs) h.id: r((paid[h.id] ?? 0) - share[h.id]!)};

    final debtors = [
      for (final h in hhs)
        if (bal[h.id]! < -0.005) [h.id, -bal[h.id]!],
    ]..sort((a, b) => (b[1] as double).compareTo(a[1] as double));
    final creditors = [
      for (final h in hhs)
        if (bal[h.id]! > 0.005) [h.id, bal[h.id]!],
    ]..sort((a, b) => (b[1] as double).compareTo(a[1] as double));
    final transfers = <Transfer>[];
    var i = 0, j = 0;
    while (i < debtors.length && j < creditors.length) {
      final amt = r(min(debtors[i][1] as double, creditors[j][1] as double));
      if (amt > 0.005) transfers.add(Transfer(debtors[i][0] as String, creditors[j][0] as String, amt));
      debtors[i][1] = (debtors[i][1] as double) - amt;
      creditors[j][1] = (creditors[j][1] as double) - amt;
      if ((debtors[i][1] as double) < 0.005) i++;
      if ((creditors[j][1] as double) < 0.005) j++;
    }
    return SplitResult(households: hhs, paid: paid, share: share, balance: bal, transfers: transfers);
  }

  String householdName(String id) => householdById(id)?.name ?? '?';

  /// Ist dieser Ausgleich unter Auslagen schon als erledigt markiert?
  bool transferSettled(SplitEvent s, Transfer t) {
    final me = myHousehold.id;
    if (t.from != me && t.to != me) return false;
    final owedToMe = t.to == me;
    final other = householdName(owedToMe ? t.from : t.to);
    return debts.any(
      (d) =>
          d.splitId == s.id &&
          d.settled &&
          d.person == other &&
          d.owedToMe == owedToMe &&
          (d.amount - t.amount).abs() < 0.005,
    );
  }

  bool splitHasOwnTransfers(SplitEvent s) {
    final me = myHousehold.id;
    return calcSplit(s).transfers.any((t) => t.from == me || t.to == me);
  }

  /// Übernimmt die Ausgleichszahlungen, die den eigenen Haushalt betreffen, in die Auslagen.
  /// Offene Posten einer früheren Übernahme werden ersetzt, erledigte bleiben.
  void bookSplit(SplitEvent s) {
    final me = myHousehold.id;
    debts.removeWhere((d) => d.splitId == s.id && !d.settled);
    final note = '${s.name.isEmpty ? 'Gemeinsame Unternehmung' : s.name} · Ausgleich';
    for (final t in calcSplit(s).transfers) {
      if (t.from != me && t.to != me) continue;
      if (transferSettled(s, t)) continue;
      final owedToMe = t.to == me;
      debts.add(
        Debt(
          id: newId(),
          person: householdName(owedToMe ? t.from : t.to),
          amount: t.amount,
          owedToMe: owedToMe,
          date: dateOnly(DateTime.now()),
          note: note,
          splitId: s.id,
        ),
      );
    }
    s.booked = true;
    _changed();
  }
}

/// Standardfarbe für neue Kategorien.
int nextCategoryColor(AppStore store) {
  final used = store.categories.map((c) => c.color).toSet();
  for (final c in categoryColors) {
    if (!used.contains(c.$1)) return c.$1;
  }
  return categoryColors.first.$1;
}
