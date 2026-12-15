import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';

/// OAuth-Client-IDs aus der Google Cloud Console. Sie werden beim Bauen per
/// `--dart-define` übergeben (GitHub-Variablen HB_GOOGLE_WEB_CLIENT_ID und HB_GOOGLE_IOS_CLIENT_ID).
const _webClientId = String.fromEnvironment('HB_GOOGLE_WEB_CLIENT_ID');
const _iosClientId = String.fromEnvironment('HB_GOOGLE_IOS_CLIENT_ID');

/// Voller Drive-Zugriff ist nötig, damit beide Konten dieselbe geteilte Datei finden und bearbeiten können.
const driveScopes = ['https://www.googleapis.com/auth/drive'];

/// Anmeldung, die der Abgleich braucht. Eigene Schnittstelle, damit Tests ohne Google auskommen.
abstract class SyncAuth {
  /// Ist die Anmeldung in dieser Version überhaupt eingerichtet?
  bool get configured;

  /// E-Mail-Adresse des angemeldeten Kontos, sonst null.
  String? get email;

  /// Stille Anmeldung beim App-Start. Liefert true, wenn das klappt.
  Future<bool> restore();

  /// Anmeldung mit Kontoauswahl und Zustimmung zu Google Drive.
  Future<void> signIn();

  Future<String> token();

  Future<String> refresh();

  Future<void> signOut();
}

/// Wird geworfen, wenn sich die Person erst (wieder) anmelden muss.
class NeedsSignIn implements Exception {
  @override
  String toString() => 'Bitte melde dich bei Google an.';
}

class GoogleAuth implements SyncAuth {
  GoogleSignInAccount? _account;
  String? _token;
  Future<void>? _init;

  @override
  bool get configured => Platform.isIOS ? _iosClientId.isNotEmpty : _webClientId.isNotEmpty;

  @override
  String? get email => _account?.email;

  Future<void> _ensureInit() => _init ??= GoogleSignIn.instance.initialize(
    clientId: Platform.isIOS ? _iosClientId : null,
    serverClientId: Platform.isAndroid ? _webClientId : null,
  );

  @override
  Future<bool> restore() async {
    if (!configured) return false;
    await _ensureInit();
    try {
      _account = await GoogleSignIn.instance.attemptLightweightAuthentication();
    } catch (_) {
      _account = null;
    }
    return _account != null;
  }

  @override
  Future<void> signIn() async {
    await _ensureInit();
    _account = await GoogleSignIn.instance.authenticate(scopeHint: driveScopes);
    final a = await _account!.authorizationClient.authorizeScopes(driveScopes);
    _token = a.accessToken;
  }

  @override
  Future<String> token() async {
    if (_token != null) return _token!;
    final a = await _account?.authorizationClient.authorizationForScopes(driveScopes);
    if (a == null) throw NeedsSignIn();
    return _token = a.accessToken;
  }

  @override
  Future<String> refresh() async {
    final old = _token;
    _token = null;
    if (old != null) {
      try {
        await _account?.authorizationClient.clearAuthorizationToken(accessToken: old);
      } catch (_) {}
    }
    return token();
  }

  @override
  Future<void> signOut() async {
    _token = null;
    _account = null;
    try {
      await _ensureInit();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
