import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'main.dart';
import 'widgets.dart';

/// Speichert alle Daten als JSON-Datei und öffnet das Teilen-Menü (z. B. Google Drive, E-Mail).
Future<void> exportBackup(BuildContext context) async {
  final store = StoreScope.of(context);
  final now = DateTime.now();
  final stamp = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/haushaltsbuch-sicherung-$stamp.json');
  await file.writeAsString(store.exportJson());
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/json')],
      subject: 'Haushaltsbuch Sicherung $stamp',
    ),
  );
}

/// Lädt eine Sicherung und ersetzt nach Rückfrage alle Daten.
Future<void> importBackup(BuildContext context) async {
  final store = StoreScope.of(context);
  final files = await FilePicker.pickFiles(dialogTitle: 'Sicherung auswählen');
  if (files.isEmpty || !context.mounted) return;
  String text;
  try {
    text = utf8.decode(await files.first.readAsBytes());
  } catch (_) {
    if (context.mounted) toast(context, 'Die Datei konnte nicht gelesen werden.');
    return;
  }
  if (!context.mounted) return;
  final ok = await confirm(
    context,
    'Sicherung laden?',
    'Alle Daten auf diesem Handy werden durch die Sicherung ersetzt.',
    yes: 'Ersetzen',
    danger: true,
  );
  if (!ok || !context.mounted) return;
  try {
    store.importJson(text);
    toast(context, 'Sicherung geladen.');
  } on FormatException catch (e) {
    toast(context, e.message);
  } catch (_) {
    toast(context, 'Die Datei ist keine gültige Sicherung.');
  }
}
