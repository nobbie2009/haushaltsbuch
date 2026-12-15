import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../store.dart';
import 'drive.dart';
import 'google_auth.dart';
import 'merge.dart';

/// Name der gemeinsamen Datei in Google Drive.
const sharedBookName = 'Haushaltsbuch (gemeinsam).json';

/// Gleicht das Haushaltsbuch über eine gemeinsame Datei in Google Drive ab.
///
/// Ablauf: Datei holen, mit dem eigenen Stand zusammenführen ([mergeData]), Ergebnis
/// hier übernehmen und, wenn sich etwas geändert hat, wieder hochladen.
class SyncService extends ChangeNotifier {
  SyncService({required this.store, required this.dir, required this.auth, BookRemote? remote}) {
    _remote = remote ?? DriveClient(token: auth.token, refresh: auth.refresh);
  }

  final AppStore store;

  /// Ordner für die Abgleich-Einstellungen und den zuletzt abgeglichenen Stand.
  final Directory dir;
  final SyncAuth auth;
  late final BookRemote _remote;

  String? fileId;
  String? fileName;
  String? owner;
  DateTime? lastSync;

  /// Fehlertext für die Anzeige, null wenn alles in Ordnung ist.
  String? error;

  /// Muss sich die Person neu bei Google anmelden?
  bool needsSignIn = false;
  bool busy = false;

  String? _remoteVersion;
  int _syncedRevision = -1;
  Map<String, dynamic>? _base;
  Timer? _debounce;
  Timer? _poll;
  bool _again = false;

  /// Wartezeit nach einer Änderung, bevor hochgeladen wird.
  Duration debounce = const Duration(seconds: 4);

  bool get enabled => fileId != null;
  String? get email => auth.email;

  File get _configFile => File('${dir.path}/abgleich.json');
  File get _baseFile => File('${dir.path}/abgleich-stand.json');

  /// Lädt die Einstellungen und startet den Abgleich, falls eingerichtet.
  Future<void> start() async {
    try {
      if (await _configFile.exists()) {
        final c = jsonDecode(await _configFile.readAsString()) as Map<String, dynamic>;
        fileId = c['fileId'] as String?;
        fileName = c['fileName'] as String?;
        owner = c['owner'] as String?;
        _remoteVersion = c['remoteVersion'] as String?;
        lastSync = DateTime.tryParse('${c['lastSync'] ?? ''}');
      }
      if (await _baseFile.exists()) {
        _base = jsonDecode(await _baseFile.readAsString()) as Map<String, dynamic>;
      }
    } catch (_) {
      // Kaputte Einstellungen: dann eben ohne Abgleich starten.
    }
    store.addListener(_onStoreChanged);
    if (!enabled) return;
    if (!await auth.restore()) {
      needsSignIn = true;
      notifyListeners();
      return;
    }
    _startPolling();
    unawaited(sync());
  }

  @override
  void dispose() {
    store.removeListener(_onStoreChanged);
    _debounce?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(minutes: 2), (_) => sync());
  }

  void _onStoreChanged() {
    if (!enabled || store.revision == _syncedRevision) return;
    _debounce?.cancel();
    _debounce = Timer(debounce, sync);
  }

  /// Bei Google anmelden (nach Ablauf oder auf einem neuen Handy).
  Future<void> signIn() async {
    await auth.signIn();
    needsSignIn = false;
    error = null;
    notifyListeners();
  }

  /// Gemeinsame Bücher, die dieses Konto in Drive sehen kann.
  Future<List<DriveFile>> findBooks() => _remote.listBooks();

  /// Legt aus den Daten auf diesem Handy ein neues gemeinsames Buch in Drive an.
  Future<void> createBook() async {
    final data = _collections(store.toJson());
    final f = await _remote.create(sharedBookName, _encode(data));
    await _connect(f, base: data);
  }

  /// Verbindet dieses Handy mit einem vorhandenen gemeinsamen Buch.
  /// Was schon auf dem Handy ist, wird mit dem Buch zusammengeführt.
  Future<void> joinBook(DriveFile f) async {
    await _connect(f, base: null);
    await sync();
  }

  Future<void> _connect(DriveFile f, {required Map<String, dynamic>? base}) async {
    fileId = f.id;
    fileName = f.name;
    owner = f.owner;
    _remoteVersion = base == null ? null : f.version;
    _base = base;
    _syncedRevision = base == null ? -1 : store.revision;
    if (base != null) lastSync = DateTime.now();
    needsSignIn = false;
    error = null;
    await _save();
    _startPolling();
    notifyListeners();
  }

  /// Gibt das Buch für ein weiteres Google-Konto frei.
  Future<void> share(String email) async {
    if (fileId == null) return;
    await _remote.share(fileId!, email);
  }

  /// Trennt dieses Handy vom gemeinsamen Buch. Die Daten bleiben auf dem Handy.
  Future<void> disconnect() async {
    _poll?.cancel();
    _debounce?.cancel();
    fileId = null;
    fileName = null;
    owner = null;
    _remoteVersion = null;
    _base = null;
    lastSync = null;
    error = null;
    needsSignIn = false;
    for (final f in [_configFile, _baseFile]) {
      if (await f.exists()) await f.delete();
    }
    await auth.signOut();
    notifyListeners();
  }

  /// Gleicht jetzt ab. Läuft schon ein Abgleich, folgt direkt danach ein weiterer.
  Future<void> sync() async {
    if (!enabled || needsSignIn) return;
    if (busy) {
      _again = true;
      return;
    }
    busy = true;
    notifyListeners();
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
      error = null;
    } on NeedsSignIn {
      needsSignIn = true;
    } on DriveException catch (e) {
      error = switch (e.status) {
        404 => 'Die gemeinsame Datei wurde nicht gefunden. Wurde sie gelöscht oder die Freigabe entfernt?',
        403 => 'Kein Zugriff auf die gemeinsame Datei. Ist sie für dein Google-Konto freigegeben?',
        _ => 'Abgleich fehlgeschlagen (${e.status}). Es wird später nochmal versucht.',
      };
    } on SocketException {
      error = 'Kein Internet. Der Abgleich läuft, sobald du wieder online bist.';
    } on TimeoutException {
      error = 'Google Drive antwortet nicht. Es wird später nochmal versucht.';
    } catch (e) {
      error = 'Abgleich fehlgeschlagen: $e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _syncOnce() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final rev = store.revision;
      final info = await _remote.info(fileId!);
      if (info.version != null && info.version == _remoteVersion && rev == _syncedRevision) {
        lastSync = DateTime.now();
        await _save();
        return;
      }
      final remote = _decode(await _remote.download(fileId!));
      final local = _collections(store.toJson());
      final merged = mergeData(_base, local, remote);

      // Hat jemand hier während des Herunterladens etwas geändert? Dann gleich nochmal.
      if (store.revision != rev) continue;

      // Hat sich die Datei inzwischen auf dem anderen Handy geändert? Dann gleich nochmal.
      var version = info.version;
      if (!_sameData(merged, remote)) {
        final now = await _remote.info(fileId!);
        if (now.version != info.version) continue;
        version = (await _remote.upload(fileId!, _encode(merged))).version;
      }
      if (!_sameData(merged, local)) store.applySyncedData(merged);
      _base = merged;
      _remoteVersion = version;
      _syncedRevision = store.revision;
      lastSync = DateTime.now();
      await _save();
      return;
    }
    _again = true;
  }

  Future<void> _save() async {
    await dir.create(recursive: true);
    await _configFile.writeAsString(
      jsonEncode({
        'fileId': fileId,
        'fileName': fileName,
        'owner': owner,
        'remoteVersion': _remoteVersion,
        'lastSync': lastSync?.toIso8601String(),
      }),
    );
    if (_base != null) await _baseFile.writeAsString(jsonEncode(_base));
  }

  static Map<String, dynamic> _collections(Map<String, dynamic> all) => {
    for (final k in syncedCollections) k: all[k] ?? const [],
  };

  static String _encode(Map<String, dynamic> data) => const JsonEncoder.withIndent(' ').convert({
    'app': 'haushaltsbuch',
    'version': AppStore.dataVersion,
    'exported': DateTime.now().toIso8601String(),
    ...data,
  });

  static Map<String, dynamic> _decode(String text) {
    if (text.trim().isEmpty) return {};
    final j = jsonDecode(text);
    if (j is! Map || j['app'] != 'haushaltsbuch') {
      throw const FormatException('Die gemeinsame Datei ist kein Haushaltsbuch.');
    }
    return Map<String, dynamic>.from(j);
  }

  static bool _sameData(Map<String, dynamic> a, Map<String, dynamic> b) => sameCollections(a, b);
}
