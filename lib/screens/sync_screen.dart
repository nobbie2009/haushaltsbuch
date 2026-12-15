import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../sync/drive.dart';
import '../sync/sync_service.dart';
import '../theme.dart';
import '../widgets.dart';

/// Gemeinsames Buch: Abgleich über eine Datei in Google Drive einrichten und verwalten.
class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key, required this.sync});

  final SyncService sync;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  bool _working = false;

  SyncService get sync => widget.sync;

  /// Führt eine Aktion aus und zeigt Fehler verständlich an.
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _working = true);
    try {
      await action();
    } on GoogleSignInException catch (e) {
      if (mounted && e.code != GoogleSignInExceptionCode.canceled) {
        toast(context, 'Anmeldung bei Google hat nicht geklappt. (${e.description ?? e.code.name})');
      }
    } on DriveException catch (e) {
      if (mounted) toast(context, 'Google Drive meldet einen Fehler: ${e.message}');
    } catch (e) {
      if (mounted) toast(context, 'Das hat nicht geklappt: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _ensureSignedIn() async {
    if (sync.email == null || sync.needsSignIn) await sync.signIn();
  }

  Future<void> _create() => _run(() async {
    final ok = await confirm(
      context,
      'Neues gemeinsames Buch',
      'Deine Daten werden als Datei in deinem Google Drive gespeichert. '
          'Danach kannst du sie für dein Gegenüber freigeben.',
      yes: 'Anlegen',
    );
    if (!ok) return;
    await _ensureSignedIn();
    await sync.createBook();
    if (mounted) toast(context, 'Gemeinsames Buch angelegt.');
  });

  Future<void> _join() => _run(() async {
    await _ensureSignedIn();
    final books = await sync.findBooks();
    if (!mounted) return;
    if (books.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Kein Buch gefunden'),
          content: Text(
            'Für ${sync.email ?? 'dein Google-Konto'} ist noch kein gemeinsames Haushaltsbuch freigegeben.\n\n'
            'Bitte die andere Person, in ihrer App unter „Gemeinsames Buch“ auf „Einladen“ zu tippen '
            'und deine Google-Adresse einzutragen.',
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      return;
    }
    final picked = books.length == 1
        ? books.first
        : await showDialog<DriveFile>(
            context: context,
            builder: (c) => SimpleDialog(
              title: const Text('Welches Buch?'),
              children: [
                for (final b in books)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(c, b),
                    child: ListTile(
                      title: Text(b.owner ?? b.name),
                      subtitle: b.modified == null
                          ? null
                          : Text('Zuletzt geändert ${dateTimeLabel(b.modified!.toLocal())}'),
                    ),
                  ),
              ],
            ),
          );
    if (picked == null || !mounted) return;
    final ok = await confirm(
      context,
      'Gemeinsames Buch verbinden?',
      'Was schon auf diesem Handy eingetragen ist, wird mit dem gemeinsamen Buch zusammengeführt.',
      yes: 'Verbinden',
    );
    if (!ok) return;
    await sync.joinBook(picked);
    if (mounted) toast(context, sync.error ?? 'Verbunden. Ab jetzt wird automatisch abgeglichen.');
  });

  Future<void> _invite() async {
    final ctrl = TextEditingController();
    final email = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Einladen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Google-Adresse der Person, die mitschreiben soll (z. B. …@gmail.com):'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'E-Mail-Adresse', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Einladen')),
        ],
      ),
    );
    if (email == null || !email.contains('@') || !mounted) return;
    await _run(() async {
      await sync.share(email);
      if (mounted) {
        toast(context, '$email ist eingeladen. Dort in der App „Einem Buch beitreten“ tippen.');
      }
    });
  }

  Future<void> _disconnect() async {
    final ok = await confirm(
      context,
      'Abgleich beenden?',
      'Dieses Handy gleicht dann nicht mehr ab. Alle Einträge bleiben hier erhalten, '
          'die Datei in Google Drive bleibt ebenfalls bestehen.',
      yes: 'Beenden',
      danger: true,
    );
    if (ok) await _run(sync.disconnect);
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: AppColors.muted);
    return Scaffold(
      appBar: AppBar(title: const Text('Gemeinsames Buch')),
      body: ListenableBuilder(
        listenable: sync,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_working || sync.busy) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            if (!sync.auth.configured)
              SectionCard(
                title: 'Noch nicht eingerichtet',
                children: [
                  Text(
                    'Der Abgleich über Google Drive ist in dieser Version der App noch nicht freigeschaltet.',
                    style: muted,
                  ),
                ],
              )
            else if (!sync.enabled)
              ..._setup(muted)
            else
              ..._connected(muted),
          ],
        ),
      ),
    );
  }

  List<Widget> _setup(TextStyle muted) => [
    SectionCard(
      title: 'Zusammen ein Buch führen',
      children: [
        Text(
          'Ihr könnt das Haushaltsbuch zu zweit führen, auch zwischen Android und iPhone. '
          'Die Daten liegen dafür als Datei im Google Drive von einem von euch. '
          'Jede Änderung wird automatisch auf das andere Handy übertragen.',
          style: muted,
        ),
        const SizedBox(height: 8),
        Text(
          'Beim ersten Anmelden zeigt Google den Hinweis „Google hat diese App nicht überprüft“. '
          'Tippe dann auf „Erweitert“ und „Weiter zu Haushaltsbuch“.',
          style: muted,
        ),
      ],
    ),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: _working ? null : _create,
      icon: const Icon(Icons.add_to_drive),
      label: const Text('Neues gemeinsames Buch anlegen'),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
    ),
    const SizedBox(height: 4),
    Text('Für die Person, die das Buch bisher geführt hat.', style: muted, textAlign: TextAlign.center),
    const SizedBox(height: 16),
    OutlinedButton.icon(
      onPressed: _working ? null : _join,
      icon: const Icon(Icons.group_add_outlined),
      label: const Text('Einem gemeinsamen Buch beitreten'),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
    ),
    const SizedBox(height: 4),
    Text('Wenn du schon eingeladen wurdest.', style: muted, textAlign: TextAlign.center),
  ];

  List<Widget> _connected(TextStyle muted) {
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text(label, style: muted)),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    return [
      SectionCard(
        title: 'Verbunden',
        children: [
          if (sync.owner != null) row('Buch von', sync.owner!),
          row('Angemeldet als', sync.email ?? '–'),
          row('Zuletzt abgeglichen', sync.lastSync == null ? '–' : dateTimeLabel(sync.lastSync!)),
          if (sync.error != null) ...[
            const SizedBox(height: 6),
            Text(sync.error!, style: TextStyle(color: AppColors.error)),
          ],
          if (sync.needsSignIn) ...[
            const SizedBox(height: 6),
            Text(
              'Bitte melde dich wieder bei Google an, damit der Abgleich weiterläuft.',
              style: TextStyle(color: AppColors.error),
            ),
          ],
        ],
      ),
      const SizedBox(height: 16),
      if (sync.needsSignIn)
        FilledButton.icon(
          onPressed: _working
              ? null
              : () => _run(() async {
                  await sync.signIn();
                  await sync.sync();
                }),
          icon: const Icon(Icons.login),
          label: const Text('Bei Google anmelden'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        )
      else
        FilledButton.icon(
          onPressed: _working || sync.busy ? null : () => _run(sync.sync),
          icon: const Icon(Icons.sync),
          label: const Text('Jetzt abgleichen'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _working ? null : _invite,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Einladen'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
      const SizedBox(height: 4),
      Text('Gibt das Buch für eine weitere Google-Adresse frei.', style: muted, textAlign: TextAlign.center),
      const SizedBox(height: 24),
      TextButton.icon(
        onPressed: _working ? null : _disconnect,
        icon: Icon(Icons.link_off, color: AppColors.error),
        label: Text('Abgleich auf diesem Handy beenden', style: TextStyle(color: AppColors.error)),
      ),
    ];
  }
}
