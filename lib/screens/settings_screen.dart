import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../backup.dart';
import '../format.dart';
import '../main.dart';
import '../theme.dart';
import '../update.dart';
import '../widgets.dart';
import 'sync_screen.dart';

const copyrightHolder = 'Werkbank Südharz';
const copyrightWeb = 'www.werkbank-suedharz.de';
const copyrightUrl = 'https://www.werkbank-suedharz.de';

/// Einstellungen: Darstellung, Version und Updates, Datensicherung.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _installed;
  ReleaseInfo? _latest;
  bool _checking = false;
  String? _checkError;

  @override
  void initState() {
    super.initState();
    installedVersion()
        .then((v) {
          if (mounted) setState(() => _installed = v);
        })
        .catchError((_) {});
    // Auf dem iPhone kommen Updates über TestFlight, nicht über GitHub.
    if (!Platform.isIOS) _check();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _checkError = null;
    });
    try {
      final r = await fetchLatestRelease();
      if (mounted) setState(() => _latest = r);
    } catch (_) {
      if (mounted) setState(() => _checkError = 'Konnte nicht prüfen. Bist du online?');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final hasUpdate =
        _latest != null &&
        _installed != null &&
        _latest!.apkUrl != null &&
        compareVersions(_latest!.version, _installed!) > 0;
    final muted = TextStyle(color: AppColors.muted);
    final sync = SyncScope.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: 'Darstellung',
            children: [
              const Text('Hell oder dunkel', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'light', label: Text('Hell'), icon: Icon(Icons.light_mode_outlined)),
                  ButtonSegment(value: 'dark', label: Text('Dunkel'), icon: Icon(Icons.dark_mode_outlined)),
                  ButtonSegment(value: 'system', label: Text('System'), icon: Icon(Icons.brightness_auto_outlined)),
                ],
                selected: {store.themeMode},
                onSelectionChanged: (s) => store.setTheme(mode: s.first),
              ),
              const SizedBox(height: 16),
              const Text('Farbschema', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final t in themeSeeds)
                    Semantics(
                      button: true,
                      selected: store.themeSeed == t.$1,
                      label: t.$2,
                      child: InkWell(
                        onTap: () => store.setTheme(seed: t.$1),
                        customBorder: const CircleBorder(),
                        child: Column(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Color(t.$1),
                                shape: BoxShape.circle,
                                border: store.themeSeed == t.$1 ? Border.all(color: AppColors.text, width: 3) : null,
                              ),
                              child: store.themeSeed == t.$1 ? const Icon(Icons.check, color: Colors.white) : null,
                            ),
                            const SizedBox(height: 4),
                            Text(t.$2, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (sync != null) ...[
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: sync,
              builder: (context, _) => SectionCard(
                title: 'Gemeinsames Buch',
                children: [
                  Text(
                    sync.enabled
                        ? (sync.needsSignIn
                              ? 'Bitte melde dich wieder bei Google an.'
                              : sync.error ??
                                    (sync.lastSync == null
                                        ? 'Verbunden über Google Drive.'
                                        : 'Zuletzt abgeglichen: ${dateTimeLabel(sync.lastSync!)}'))
                        : 'Führt das Buch zu zweit, auch zwischen Android und iPhone.',
                    style: sync.enabled && (sync.needsSignIn || sync.error != null)
                        ? TextStyle(color: AppColors.error)
                        : muted,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SyncScreen(sync: sync))),
                    icon: Icon(sync.enabled ? Icons.cloud_done_outlined : Icons.group_outlined),
                    label: Text(sync.enabled ? 'Gemeinsames Buch verwalten' : 'Gemeinsames Buch einrichten'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SectionCard(
            title: 'Version und Updates',
            children: [
              if (Platform.isIOS) ...[
                Row(
                  children: [
                    Expanded(child: Text('Installiert', style: muted)),
                    Text(_installed ?? '…', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Neue Versionen kommen automatisch über die App „TestFlight“.', style: muted),
              ] else ...[
                Row(
                  children: [
                    Expanded(child: Text('Installiert', style: muted)),
                    Text(_installed ?? '…', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: Text('Verfügbar', style: muted)),
                    if (_checking)
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      Text(
                        _latest?.version ?? (_checkError == null ? '–' : 'unbekannt'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
                if (_checkError != null) ...[
                  const SizedBox(height: 6),
                  Text(_checkError!, style: TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: 12),
                if (hasUpdate)
                  FilledButton.icon(
                    onPressed: () => offerUpdate(context, _latest!),
                    icon: const Icon(Icons.system_update),
                    label: Text('Update auf ${_latest!.version} installieren'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  )
                else ...[
                  if (_latest != null && !_checking) Text('Du hast die neueste Version.', style: muted),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _checking ? null : _check,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Nach Updates suchen'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ],
              ],
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Datensicherung',
            children: [
              Text(
                'Speichere ab und zu eine Sicherung, zum Beispiel in Google Drive oder per E-Mail. '
                'So sind die Daten bei Handyverlust nicht weg.',
                style: muted,
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => exportBackup(context),
                icon: const Icon(Icons.save_alt),
                label: const Text('Sicherung speichern'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => importBackup(context),
                icon: const Icon(Icons.restore),
                label: const Text('Sicherung laden'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: TextButton(
              onPressed: () => launchUrl(Uri.parse(copyrightUrl), mode: LaunchMode.externalApplication),
              child: Text(
                '© ${DateTime.now().year} $copyrightHolder\n$copyrightWeb',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
