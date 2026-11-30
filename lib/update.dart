import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'widgets.dart';

/// GitHub-Repo, in dem neue Versionen als Release mit APK veröffentlicht werden.
const updateRepo = 'nobbie2009/haushaltsbuch';

/// Vergleicht Versionen wie "1.2.3". Positiv, wenn a neuer ist.
int compareVersions(String a, String b) {
  List<int> parse(String v) =>
      v.replaceFirst(RegExp(r'^v'), '').split('+').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final x = parse(a), y = parse(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

class ReleaseInfo {
  ReleaseInfo(this.version, this.apkUrl, this.notes);

  final String version;
  final String? apkUrl;
  final String notes;
}

Future<String> installedVersion() async => (await PackageInfo.fromPlatform()).version;

/// Neueste veröffentlichte Version von GitHub. Wirft bei Netzwerkfehlern.
Future<ReleaseInfo> fetchLatestRelease() async {
  final res = await http
      .get(
        Uri.parse('https://api.github.com/repos/$updateRepo/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'},
      )
      .timeout(const Duration(seconds: 10));
  if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
  final j = jsonDecode(res.body) as Map<String, dynamic>;
  final assets = (j['assets'] as List?) ?? const [];
  final apk = assets
      .cast<Map<String, dynamic>>()
      .map((a) => a['browser_download_url'] as String?)
      .firstWhere((u) => u != null && u.endsWith('.apk'), orElse: () => null);
  return ReleaseInfo(
    ((j['tag_name'] as String?) ?? '').replaceFirst(RegExp(r'^v'), ''),
    apk,
    (j['body'] as String?)?.trim() ?? '',
  );
}

/// Fragt nach und lädt die neue APK im Browser herunter.
Future<void> offerUpdate(BuildContext context, ReleaseInfo r) async {
  final ok = await confirm(
    context,
    'Neue Version ${r.version}',
    '${r.notes.isEmpty ? '' : '${r.notes}\n\n'}Die neue Version wird heruntergeladen. Tippe danach auf die Datei und auf „Installieren“. Deine Daten bleiben erhalten.',
    yes: 'Herunterladen',
  );
  if (ok && r.apkUrl != null) await launchUrl(Uri.parse(r.apkUrl!), mode: LaunchMode.externalApplication);
}

/// Prüft, ob es eine neuere Version gibt, und bietet den Download an.
/// Bei [silent] erscheint nur dann etwas, wenn es ein Update gibt.
Future<void> checkForUpdate(BuildContext context, {required bool silent}) async {
  try {
    final current = await installedVersion();
    final r = await fetchLatestRelease();
    if (!context.mounted) return;
    if (r.apkUrl == null || compareVersions(r.version, current) <= 0) {
      if (!silent) toast(context, 'Du hast schon die neueste Version ($current).');
      return;
    }
    await offerUpdate(context, r);
  } catch (_) {
    if (!silent && context.mounted) {
      toast(context, 'Updates konnten nicht geprüft werden. Bitte später nochmal versuchen.');
    }
  }
}
