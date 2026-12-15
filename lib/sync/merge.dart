import 'dart:convert';

/// Listen im Datenbestand, die zwischen den Handys abgeglichen werden.
/// Jeder Datensatz hat eine eindeutige `id`.
const syncedCollections = ['categories', 'entries', 'debts', 'households', 'people', 'splits'];

/// Führt drei Stände zusammen (Dreiwege-Abgleich):
///
/// * [base]: der Stand beim letzten erfolgreichen Abgleich (oder null beim ersten Mal),
/// * [local]: was auf diesem Handy jetzt gespeichert ist,
/// * [remote]: was jetzt in der gemeinsamen Datei steht.
///
/// Für jeden Datensatz (über seine `id`) gilt:
/// * nur hier geändert, neu oder gelöscht: die Änderung von hier zählt,
/// * nur auf dem anderen Handy geändert, neu oder gelöscht: die Änderung von dort zählt,
/// * auf beiden Seiten geändert: der Stand aus der gemeinsamen Datei gewinnt,
/// * auf einer Seite gelöscht und auf der anderen geändert: die Änderung bleibt erhalten.
///
/// Zurück kommt nur der abgeglichene Teil (die Listen aus [syncedCollections]).
Map<String, dynamic> mergeData(Map<String, dynamic>? base, Map<String, dynamic> local, Map<String, dynamic> remote) {
  final out = <String, dynamic>{};
  for (final key in syncedCollections) {
    out[key] = _mergeList(base == null ? null : _list(base[key]), _list(local[key]), _list(remote[key]));
  }
  return out;
}

List<Map<String, dynamic>> _list(Object? v) => v is List
    ? [
        for (final e in v)
          if (e is Map && e['id'] is String) Map<String, dynamic>.from(e),
      ]
    : const [];

List<Map<String, dynamic>> _mergeList(
  List<Map<String, dynamic>>? base,
  List<Map<String, dynamic>> local,
  List<Map<String, dynamic>> remote,
) {
  Map<String, Map<String, dynamic>> byId(List<Map<String, dynamic>> l) => {for (final e in l) e['id'] as String: e};
  final b = base == null ? <String, Map<String, dynamic>>{} : byId(base);
  final l = byId(local);
  final r = byId(remote);

  // Reihenfolge: wie in der gemeinsamen Datei, neue Datensätze von hier hinten dran
  // (bzw. an ihrer Stelle, wenn sie hier vorne stehen, wie neue Unternehmungen).
  final order = <String>[];
  final seen = <String>{};
  for (final id in [...r.keys, ...l.keys]) {
    if (seen.add(id)) order.add(id);
  }
  // Datensätze, die hier vor allen bekannten stehen (z. B. neu oben eingefügt), bleiben vorne.
  final leadingLocal = <String>[];
  for (final id in l.keys) {
    if (r.containsKey(id)) break;
    leadingLocal.add(id);
  }
  if (leadingLocal.isNotEmpty && r.isNotEmpty) {
    order
      ..removeWhere(leadingLocal.contains)
      ..insertAll(0, leadingLocal);
  }

  final result = <Map<String, dynamic>>[];
  for (final id in order) {
    final inBase = b[id], inLocal = l[id], inRemote = r[id];
    final localChanged = !_same(inBase, inLocal);
    final remoteChanged = !_same(inBase, inRemote);
    Map<String, dynamic>? pick;
    if (!localChanged) {
      pick = inRemote;
    } else if (!remoteChanged) {
      pick = inLocal;
    } else {
      // Beide Seiten haben etwas gemacht. Was noch existiert, bleibt; sonst zählt die gemeinsame Datei.
      pick = inRemote ?? inLocal;
    }
    if (pick != null) result.add(pick);
  }
  return result;
}

bool _same(Map<String, dynamic>? a, Map<String, dynamic>? b) {
  if (a == null || b == null) return a == b;
  return _canon(a) == _canon(b);
}

String _canon(Object? v) => jsonEncode(_sorted(v));

Object? _sorted(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => '$k').toList()..sort();
    return {for (final k in keys) k: _sorted(v[k])};
  }
  if (v is List) return v.map(_sorted).toList();
  if (v is double && v == v.roundToDouble() && v.abs() < 1e15) return v.toInt();
  return v;
}

/// Sind die abgeglichenen Listen in beiden Ständen inhaltlich gleich?
bool sameCollections(Map<String, dynamic> a, Map<String, dynamic> b) {
  for (final key in syncedCollections) {
    if (_canon(_list(a[key])) != _canon(_list(b[key]))) return false;
  }
  return true;
}
