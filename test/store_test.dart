import 'package:flutter_test/flutter_test.dart';
import 'package:haushaltsbuch/format.dart';
import 'package:haushaltsbuch/models.dart';
import 'package:haushaltsbuch/store.dart';
import 'package:haushaltsbuch/update.dart';

void main() {
  group('parseMoney', () {
    test('liest deutsche und englische Schreibweise', () {
      expect(parseMoney('12,50'), 12.5);
      expect(parseMoney('12.50'), 12.5);
      expect(parseMoney('1.234,56'), 1234.56);
      expect(parseMoney(' 8 € '), 8);
      expect(parseMoney(''), isNull);
      expect(parseMoney('abc'), isNull);
      expect(parseMoney('-3'), isNull);
    });
  });

  test('neue Daten haben keine Beispieleinträge', () {
    final s = AppStore();
    expect(s.entries, isEmpty);
    expect(s.debts, isEmpty);
    expect(s.splits, isEmpty);
    expect(s.people, isEmpty);
    expect(s.categories.every((c) => c.budget == 0), isTrue);
  });

  test('Monatssummen und Budget', () {
    final s = AppStore();
    final cat = s.categories.first;
    s.addEntry(Entry(id: '1', date: DateTime(2026, 11, 3), shop: 'A', category: cat.id, amount: 10));
    s.addEntry(Entry(id: '2', date: DateTime(2026, 11, 20), shop: 'B', category: cat.id, amount: 5.5));
    s.addEntry(Entry(id: '3', date: DateTime(2026, 10, 2), shop: 'C', category: cat.id, amount: 99));
    s.addEntry(
      Entry(id: '4', date: DateTime(2026, 11, 1), shop: 'Lohn', category: 'Gehalt', amount: 2000, income: true),
    );
    expect(s.spentInMonth(DateTime(2026, 11)), 15.5);
    expect(s.incomeInMonth(DateTime(2026, 11)), 2000);
    expect(s.spentByCategory(DateTime(2026, 11))[cat.id], 15.5);
    expect(s.monthTotals(2026)[9], 99);
  });

  test('Sicherung: Export und Import ergeben dieselben Daten', () {
    final a = AppStore();
    a.addEntry(
      Entry(
        id: '1',
        date: DateTime(2026, 11, 3),
        shop: 'Aldi',
        category: a.categories.first.id,
        amount: 31.2,
        person: 'Frau K',
      ),
    );
    a.addCategory('Geschenke', 40, 0xFFBE185D, 'gift');
    final b = AppStore()..importJson(a.exportJson());
    expect(b.entries.single.shop, 'Aldi');
    expect(b.entries.single.person, 'Frau K');
    expect(b.categories.last.name, 'Geschenke');
    expect(b.categories.last.icon, 'gift');
    expect(() => b.importJson('{"foo":1}'), throwsFormatException);
  });

  group('Teilen-Rechner', () {
    late AppStore s;
    late SplitEvent ev;
    late List<String> wir, weber, lehmann;

    setUp(() {
      s = AppStore();
      final hWir = s.myHousehold.id;
      final hWeber = s.addHousehold('Familie Weber').id;
      final hLehmann = s.addHousehold('Familie Lehmann').id;
      wir = [
        for (final n in ['Ich', 'Thomas', 'Lena', 'Paul']) s.addPerson(n, hWir).id,
      ];
      weber = [
        for (final n in ['Frank', 'Mia', 'Ben']) s.addPerson(n, hWeber).id,
      ];
      lehmann = [
        for (final n in ['Sandra', 'Jens', 'Emma', 'Luis']) s.addPerson(n, hLehmann).id,
      ];
      ev = s.newSplit('Urlaub');
      for (final p in [...wir, ...weber, ...lehmann]) {
        s.toggleMember(ev, p);
      }
      final all = [...wir, ...weber, ...lehmann];
      s.addSplitExpense(ev, SplitExpense(id: 'x1', title: 'Hotel', amount: 1200, payer: hWir, present: all));
      s.addSplitExpense(ev, SplitExpense(id: 'x2', title: 'Kino', amount: 88, payer: hWeber, present: all));
      s.addSplitExpense(
        ev,
        SplitExpense(
          id: 'x3',
          title: 'Kletterpark',
          amount: 90,
          payer: hLehmann,
          present: [...wir, weber.first, ...lehmann],
        ),
      );
    });

    test('rechnet nach Köpfen je Haushalt', () {
      expect(s.ratioText(ev, ev.expenses[2].present), '4 : 1 : 4');
      final r = s.calcSplit(ev);
      final ids = r.households.map((h) => h.id).toList();
      expect(r.balance[ids[0]], closeTo(691.64, 0.01));
      expect(r.balance[ids[1]], closeTo(-273.27, 0.01));
      expect(r.balance[ids[2]], closeTo(-418.36, 0.01));
      expect(r.transfers.length, 2);
      expect(r.transfers.every((t) => t.to == ids[0]), isTrue);
      final sum = r.transfers.fold(0.0, (a, t) => a + t.amount);
      expect(sum, closeTo(691.63, 0.02));
    });

    test('Übernahme in Auslagen und Erledigt-Status', () {
      s.bookSplit(ev);
      expect(s.debts.length, 2);
      expect(s.owedToMeOpen(), closeTo(691.63, 0.02));
      final lehmannDebt = s.debts.firstWhere((d) => d.person == 'Familie Lehmann');
      s.toggleDebt(lehmannDebt);
      final t = s.calcSplit(ev).transfers.firstWhere((t) => s.householdName(t.from) == 'Familie Lehmann');
      expect(s.transferSettled(ev, t), isTrue);
      // Erneute Übernahme legt Erledigtes nicht doppelt an.
      ev.booked = false;
      s.bookSplit(ev);
      expect(s.debts.length, 2);
      expect(s.debts.where((d) => d.settled).length, 1);
    });

    test('Löschen entfernt offene Ausgleiche', () {
      s.bookSplit(ev);
      s.deleteSplit(ev);
      expect(s.debts, isEmpty);
      expect(s.splits, isEmpty);
    });
  });

  test('Versionsvergleich', () {
    expect(compareVersions('v1.2.0', '1.1.9'), greaterThan(0));
    expect(compareVersions('1.0.0', '1.0.0+5'), 0);
    expect(compareVersions('v1.0.0', '1.0.1'), lessThan(0));
  });

  test('Erledigt speichert Zeitpunkt, Entfernen erst wenn alles erledigt', () {
    final s = AppStore();
    s.addEntry(
      Entry(
        id: 'e',
        date: DateTime(2026, 11, 3),
        shop: 'Aldi',
        category: s.categories.first.id,
        amount: 20,
        person: 'Frau K',
      ),
    );
    var item = s.lentItems().single;
    expect(item.remove, isNull);
    item.toggle();
    item = s.lentItems().single;
    expect(item.settled, isTrue);
    expect(item.settledAt, isNotNull);
    item.remove!();
    expect(s.lentItems(), isEmpty);
    expect(s.entries.length, 1, reason: 'Kassenzettel bleibt erhalten');

    final h = s.addHousehold('Familie W');
    final a = s.addPerson('A', s.myHousehold.id), b = s.addPerson('B', h.id), c = s.addPerson('C', h.id);
    final ev = s.newSplit('Ausflug');
    for (final p in [a, b, c]) {
      s.toggleMember(ev, p.id);
    }
    s.addSplitExpense(
      ev,
      SplitExpense(id: 'x', title: 'Zoo', amount: 30, payer: s.myHousehold.id, present: [a.id, b.id, c.id]),
    );
    final h2 = s.addHousehold('Familie Z');
    final d = s.addPerson('D', h2.id);
    s.toggleMember(ev, d.id);
    s.addSplitExpense(
      ev,
      SplitExpense(id: 'y', title: 'Eis', amount: 40, payer: s.myHousehold.id, present: [a.id, b.id, c.id, d.id]),
    );
    s.bookSplit(ev);
    expect(s.debts.length, 2);
    s.toggleDebt(s.debts.first);
    expect(s.lentItems().every((i) => i.remove == null), isTrue, reason: 'noch ein Posten offen');
    s.toggleDebt(s.debts.last);
    final removable = s.lentItems().where((i) => i.remove != null).toList();
    expect(removable.length, 2);
    removable.first.remove!();
    expect(s.debts, isEmpty);
  });

  test('Farbschema wird gesichert', () {
    final a = AppStore()..setTheme(seed: 0xFF1D4ED8, mode: 'dark');
    final b = AppStore()..importJson(a.exportJson());
    expect(b.themeSeed, 0xFF1D4ED8);
    expect(b.themeMode, 'dark');
  });

  test('Verrechnen: Schuld und Auslage bei derselben Person', () {
    final s = AppStore();
    s.debts.add(Debt(id: 'd', person: 'Familie Weber', amount: 50, owedToMe: false, date: DateTime(2026, 11, 1)));
    s.addEntry(
      Entry(
        id: 'e',
        date: DateTime(2026, 11, 5),
        shop: 'Kino',
        category: s.categories.first.id,
        amount: 20,
        person: 'familie weber',
      ),
    );
    expect(s.nettablePeople().length, 1);
    final (inn, out) = s.openWith('Familie Weber');
    expect(inn, 20);
    expect(out, 50);
    s.netWith('Familie Weber');
    expect(s.nettablePeople(), isEmpty);
    expect(s.entries.single.settled, isTrue);
    expect(s.entries.single.netted, isTrue);
    final rest = s.debts.where((d) => !d.settled).single;
    expect(rest.owedToMe, isFalse);
    expect(rest.amount, 30);
    expect(s.iOweOpen(), 30);
    expect(s.owedToMeOpen(), 0);
  });
}
