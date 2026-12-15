import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haushaltsbuch/models.dart';
import 'package:haushaltsbuch/store.dart';
import 'package:haushaltsbuch/sync/merge.dart';
import 'package:haushaltsbuch/sync/sync_service.dart';

import 'fakes.dart';

Map<String, dynamic> e(String id, double amount) => {'id': id, 'amount': amount};

Map<String, dynamic> data(List<Map<String, dynamic>> entries) => {'entries': entries};

List<String> ids(Map<String, dynamic> m) => [for (final x in m['entries'] as List) '${x['id']}:${x['amount']}'];

Entry entry(String id, double amount) =>
    Entry(id: id, date: DateTime(2026, 12, 1), shop: 'Laden', category: 'c-lebensmittel', amount: amount);

void main() {
  group('mergeData', () {
    test('neue Einträge von beiden Seiten landen im Ergebnis', () {
      final base = data([e('a', 1)]);
      final m = mergeData(base, data([e('a', 1), e('hier', 2)]), data([e('a', 1), e('dort', 3)]));
      expect(ids(m), unorderedEquals(['a:1.0', 'hier:2.0', 'dort:3.0']));
    });

    test('Änderung auf einer Seite gewinnt gegen unveränderten Stand', () {
      final base = data([e('a', 1), e('b', 1)]);
      final m = mergeData(base, data([e('a', 5), e('b', 1)]), data([e('a', 1), e('b', 7)]));
      expect(ids(m), ['a:5.0', 'b:7.0']);
    });

    test('Löschen auf einer Seite wird übernommen', () {
      final base = data([e('a', 1), e('b', 1)]);
      expect(ids(mergeData(base, data([e('b', 1)]), data([e('a', 1), e('b', 1)]))), ['b:1.0']);
      expect(ids(mergeData(base, data([e('a', 1), e('b', 1)]), data([e('a', 1)]))), ['a:1.0']);
    });

    test('gelöscht hier, geändert dort: die Änderung bleibt', () {
      final base = data([e('a', 1)]);
      expect(ids(mergeData(base, data([]), data([e('a', 9)]))), ['a:9.0']);
      expect(ids(mergeData(base, data([e('a', 9)]), data([]))), ['a:9.0']);
    });

    test('beide geändert: die gemeinsame Datei gewinnt', () {
      final base = data([e('a', 1)]);
      expect(ids(mergeData(base, data([e('a', 2)]), data([e('a', 3)]))), ['a:3.0']);
    });

    test('erster Abgleich ohne Grundstand vereinigt beide Seiten', () {
      final m = mergeData(null, data([e('a', 1), e('x', 2)]), data([e('a', 1), e('y', 3)]));
      expect(ids(m), unorderedEquals(['a:1.0', 'x:2.0', 'y:3.0']));
    });

    test('1 und 1.0 gelten als gleich', () {
      final base = data([e('a', 1)]);
      final local = data([
        {'id': 'a', 'amount': 1},
      ]);
      final m = mergeData(base, local, data([e('a', 4)]));
      expect(ids(m), ['a:4.0']);
    });

    test('neu oben eingefügte Datensätze bleiben vorne', () {
      final base = {
        'splits': [e('s1', 0)],
      };
      final m = mergeData(
        base,
        {
          'splits': [e('neu', 0), e('s1', 0)],
        },
        {
          'splits': [e('s1', 0)],
        },
      );
      expect([for (final s in m['splits'] as List) s['id']], ['neu', 's1']);
    });
  });

  group('SyncService', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('hb-sync'));
    tearDown(() async => tmp.delete(recursive: true));

    Future<SyncService> device(String name, AppStore store, FakeRemote remote) async {
      final s = SyncService(store: store, dir: Directory('${tmp.path}/$name'), auth: FakeAuth(), remote: remote)
        ..debounce = const Duration(hours: 1);
      await s.start();
      return s;
    }

    test('zwei Handys tauschen Einträge, Änderungen und Löschungen aus', () async {
      final remote = FakeRemote();
      final frau = AppStore()..addEntry(entry('e1', 10));
      final mann = AppStore()..addEntry(entry('m1', 5));

      final a = await device('frau', frau, remote);
      await a.createBook();
      final b = await device('mann', mann, remote);
      await b.joinBook((await b.findBooks()).first);

      // Der Mann hat jetzt beides, die Datei auch.
      expect(mann.entries.map((x) => x.id), unorderedEquals(['e1', 'm1']));
      await a.sync();
      expect(frau.entries.map((x) => x.id), unorderedEquals(['e1', 'm1']));

      // Sie ändert einen Betrag, er löscht seinen Eintrag.
      frau.replaceEntry(entry('e1', 12.5));
      mann.deleteEntry('m1');
      await a.sync();
      await b.sync();
      await a.sync();
      expect(frau.entries.map((x) => '${x.id}:${x.amount}'), ['e1:12.5']);
      expect(mann.entries.map((x) => '${x.id}:${x.amount}'), ['e1:12.5']);
      expect(a.error, isNull);
      expect(b.error, isNull);
    });

    test('ohne Änderungen wird nichts hochgeladen', () async {
      final remote = FakeRemote();
      final a = await device('a', AppStore()..addEntry(entry('e1', 1)), remote);
      await a.createBook();
      final v = remote.version;
      await a.sync();
      await a.sync();
      expect(remote.version, v);
    });

    test('Einstellungen wie das Farbschema bleiben je Handy', () async {
      final remote = FakeRemote();
      final frau = AppStore()..setTheme(mode: 'dark');
      final mann = AppStore()..setTheme(mode: 'light');
      final a = await device('frau', frau, remote);
      await a.createBook();
      final b = await device('mann', mann, remote);
      await b.joinBook((await b.findBooks()).first);
      expect(mann.themeMode, 'light');
      expect(jsonDecode(remote.content)['settings'], isNull);
    });

    test('Verbindung bleibt nach Neustart erhalten und lässt sich trennen', () async {
      final remote = FakeRemote();
      final store = AppStore();
      final a = await device('a', store, remote);
      await a.createBook();
      a.dispose();
      final again = await device('a', store, remote);
      expect(again.enabled, isTrue);
      expect(again.fileName, sharedBookName);
      await again.disconnect();
      expect(again.enabled, isFalse);
      final third = await device('a', store, remote);
      expect(third.enabled, isFalse);
    });
  });

  test('erledigte Auslagen behalten Zeitpunkt und Ausblendung', () {
    final s = AppStore();
    final x = entry('e1', 3)..person = 'Anna';
    s.addEntry(x);
    s.toggleEntrySettled(x);
    s.hideLentEntry(x);
    final copy = AppStore()..importJson(s.exportJson(), save: false);
    expect(copy.entries.single.settledAt, isNotNull);
    expect(copy.entries.single.lentHidden, isTrue);
  });
}
