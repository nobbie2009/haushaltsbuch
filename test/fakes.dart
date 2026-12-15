import 'package:haushaltsbuch/sync/drive.dart';
import 'package:haushaltsbuch/sync/google_auth.dart';
import 'package:haushaltsbuch/sync/sync_service.dart';

/// Gemeinsame Datei im Arbeitsspeicher, wie Drive sie hätte.
class FakeRemote implements BookRemote {
  String content = '';
  int version = 0;

  DriveFile get _f => DriveFile(id: 'f1', name: sharedBookName, version: '$version');

  @override
  Future<DriveFile> create(String name, String c) async {
    content = c;
    version++;
    return _f;
  }

  @override
  Future<String> download(String id) async => content;

  @override
  Future<DriveFile> info(String id) async => _f;

  @override
  Future<List<DriveFile>> listBooks() async => [_f];

  @override
  Future<void> share(String id, String email) async {}

  @override
  Future<DriveFile> upload(String id, String c) async {
    content = c;
    version++;
    return _f;
  }
}

class FakeAuth implements SyncAuth {
  @override
  bool get configured => true;
  @override
  String? get email => 'test@example.org';
  @override
  Future<bool> restore() async => true;
  @override
  Future<void> signIn() async {}
  @override
  Future<String> token() async => 't';
  @override
  Future<String> refresh() async => 't';
  @override
  Future<void> signOut() async {}
}
