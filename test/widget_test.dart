import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haushaltsbuch/main.dart';
import 'package:haushaltsbuch/store.dart';
import 'package:haushaltsbuch/sync/sync_service.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  testWidgets('Kassenzettel erfassen erscheint in der Übersicht', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = AppStore();
    await tester.pumpWidget(HaushaltsbuchApp(store: store, checkUpdates: false));
    expect(find.text('In diesem Monat ist noch nichts eingetragen.\nTippe unten auf „Kassenzettel“.'), findsOneWidget);

    await tester.tap(find.text('Kassenzettel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Betrag'), '12,50');
    await tester.enterText(find.widgetWithText(TextField, 'Geschäft'), 'Bäckerei');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();

    expect(store.entries.single.amount, 12.5);
    expect(find.text('Bäckerei'), findsOneWidget);
  });

  testWidgets('Alle Reiter lassen sich öffnen', (tester) async {
    await tester.pumpWidget(HaushaltsbuchApp(store: AppStore(), checkUpdates: false));
    for (final tab in ['Statistik', 'Auslagen', 'Kategorien', 'Übersicht']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Statistik').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jahr'));
    await tester.pumpAndSettle();
    expect(find.text('Ausgaben pro Monat'), findsOneWidget);
  });

  testWidgets('Dunkles Design und Einstellungen öffnen', (tester) async {
    final store = AppStore()..setTheme(mode: 'dark');
    await tester.pumpWidget(HaushaltsbuchApp(store: store, checkUpdates: false));
    await tester.tap(find.byTooltip('Einstellungen'));
    await tester.pumpAndSettle();
    expect(find.text('Farbschema'), findsOneWidget);
    await tester.tap(find.text('Hell'));
    await tester.pumpAndSettle();
    expect(store.themeMode, 'light');
  });

  testWidgets('Gemeinsames Buch lässt sich aus den Einstellungen öffnen', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final store = AppStore();
    final sync = SyncService(store: store, dir: Directory.systemTemp, auth: FakeAuth(), remote: FakeRemote());
    await tester.pumpWidget(HaushaltsbuchApp(store: store, sync: sync, checkUpdates: false));
    await tester.tap(find.byTooltip('Einstellungen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gemeinsames Buch einrichten'));
    await tester.pumpAndSettle();
    expect(find.text('Neues gemeinsames Buch anlegen'), findsOneWidget);
    expect(find.text('Einem gemeinsamen Buch beitreten'), findsOneWidget);
  });
}
