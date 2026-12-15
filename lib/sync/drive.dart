import 'dart:convert';

import 'package:http/http.dart' as http;

/// Fehler beim Zugriff auf Google Drive.
class DriveException implements Exception {
  DriveException(this.status, this.message);

  final int status;
  final String message;

  bool get unauthorized => status == 401;

  @override
  String toString() => 'Google Drive: $status $message';
}

/// Die gemeinsame Datei in Google Drive.
class DriveFile {
  DriveFile({required this.id, required this.name, this.owner, this.version, this.modified});

  final String id;
  final String name;
  final String? owner;

  /// Steigt bei jeder Änderung der Datei.
  final String? version;
  final DateTime? modified;

  factory DriveFile.fromJson(Map<String, dynamic> j) {
    final owners = (j['owners'] as List?)?.cast<Map>() ?? const [];
    return DriveFile(
      id: j['id'] as String,
      name: (j['name'] as String?) ?? '',
      owner: owners.isEmpty ? null : (owners.first['displayName'] ?? owners.first['emailAddress']) as String?,
      version: j['version']?.toString(),
      modified: DateTime.tryParse('${j['modifiedTime'] ?? ''}'),
    );
  }
}

/// Ablage des gemeinsamen Buchs. In der App ist das Google Drive, in Tests ein Speicher im Arbeitsspeicher.
abstract class BookRemote {
  Future<List<DriveFile>> listBooks();
  Future<DriveFile> create(String name, String content);
  Future<DriveFile> info(String id);
  Future<String> download(String id);
  Future<DriveFile> upload(String id, String content);
  Future<void> share(String id, String email);
}

/// Kennzeichen, an dem die App ihre gemeinsamen Dateien in Drive wiederfindet.
const _marker = 'haushaltsbuch';

/// Schlanker Zugriff auf die Google-Drive-REST-Schnittstelle (v3).
/// [token] liefert ein gültiges Zugriffstoken; bei 401 wird einmal mit [refresh] ein neues geholt.
class DriveClient implements BookRemote {
  DriveClient({required this.token, required this.refresh, http.Client? client}) : _http = client ?? http.Client();

  final Future<String> Function() token;
  final Future<String> Function() refresh;
  final http.Client _http;

  static const _api = 'https://www.googleapis.com/drive/v3';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3';
  static const _fields = 'id,name,version,modifiedTime,owners(displayName,emailAddress)';

  Future<http.Response> _send(String method, Uri url, {Map<String, String>? headers, Object? body}) async {
    Future<http.Response> go(String t) async {
      final req = http.Request(method, url)..headers['Authorization'] = 'Bearer $t';
      if (headers != null) req.headers.addAll(headers);
      if (body is String) req.body = body;
      if (body is List<int>) req.bodyBytes = body;
      return http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    }

    var res = await go(await token());
    if (res.statusCode == 401) res = await go(await refresh());
    if (res.statusCode >= 300) {
      var msg = res.reasonPhrase ?? '';
      try {
        msg = ((jsonDecode(res.body) as Map)['error'] as Map)['message'] as String;
      } catch (_) {}
      throw DriveException(res.statusCode, msg);
    }
    return res;
  }

  /// Alle gemeinsamen Haushaltsbücher, die dieses Google-Konto sehen kann (eigene und geteilte).
  @override
  Future<List<DriveFile>> listBooks() async {
    final q = "properties has { key='$_marker' and value='1' } and trashed = false";
    final url = Uri.parse(
      '$_api/files',
    ).replace(queryParameters: {'q': q, 'fields': 'files($_fields)', 'orderBy': 'modifiedTime desc', 'pageSize': '50'});
    final res = await _send('GET', url);
    final files = ((jsonDecode(res.body) as Map)['files'] as List?) ?? const [];
    return files.map((f) => DriveFile.fromJson(Map<String, dynamic>.from(f as Map))).toList();
  }

  /// Legt eine neue gemeinsame Datei mit [content] an.
  @override
  Future<DriveFile> create(String name, String content) async {
    const boundary = 'haushaltsbuch-grenze';
    final meta = jsonEncode({
      'name': name,
      'mimeType': 'application/json',
      'properties': {_marker: '1'},
    });
    final body =
        '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n'
        '--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$content\r\n'
        '--$boundary--';
    final res = await _send(
      'POST',
      Uri.parse('$_upload/files?uploadType=multipart&fields=$_fields'),
      headers: {'Content-Type': 'multipart/related; boundary=$boundary'},
      body: utf8.encode(body),
    );
    return DriveFile.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Nur die Angaben zur Datei (schnell, um zu sehen, ob sich etwas geändert hat).
  @override
  Future<DriveFile> info(String id) async {
    final res = await _send('GET', Uri.parse('$_api/files/$id?fields=$_fields'));
    return DriveFile.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  @override
  Future<String> download(String id) async {
    final res = await _send('GET', Uri.parse('$_api/files/$id?alt=media'));
    return utf8.decode(res.bodyBytes);
  }

  @override
  Future<DriveFile> upload(String id, String content) async {
    final res = await _send(
      'PATCH',
      Uri.parse('$_upload/files/$id?uploadType=media&fields=$_fields'),
      headers: {'Content-Type': 'application/json; charset=UTF-8'},
      body: utf8.encode(content),
    );
    return DriveFile.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Gibt die Datei für ein weiteres Google-Konto zum Bearbeiten frei. Google schickt dabei eine E-Mail.
  @override
  Future<void> share(String id, String email) async {
    await _send(
      'POST',
      Uri.parse('$_api/files/$id/permissions?sendNotificationEmail=true'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'type': 'user', 'role': 'writer', 'emailAddress': email.trim()}),
    );
  }
}
