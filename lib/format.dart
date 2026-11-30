import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'de_DE', symbol: '€', decimalDigits: 2);

/// 1234.5 -> "1.234,50 €"
String euro(double v) => _money.format(v);

/// Liest "12,50", "12.50", "1.234,50" oder "12 €". Gibt null bei ungültiger Eingabe.
double? parseMoney(String input) {
  var raw = input.replaceAll(RegExp(r'[\s€]'), '');
  if (raw.isEmpty) return null;
  if (raw.contains(',')) {
    raw = raw.replaceAll('.', '').replaceAll(',', '.');
  }
  final v = double.tryParse(raw);
  if (v == null || v.isNaN || v.isInfinite || v < 0) return null;
  return (v * 100).roundToDouble() / 100;
}

/// Betrag für ein Eingabefeld, z. B. 12.5 -> "12,50".
String moneyInput(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

const monthNames = [
  'Januar',
  'Februar',
  'März',
  'April',
  'Mai',
  'Juni',
  'Juli',
  'August',
  'September',
  'Oktober',
  'November',
  'Dezember',
];
const monthShort = ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'];
const _weekdays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

String monthLabel(DateTime m) => '${monthNames[m.month - 1]} ${m.year}';

String shortDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.';

String longDate(DateTime d) => '${shortDate(d)}${d.year}';

String dayLabel(DateTime d) => '${_weekdays[d.weekday - 1]}, ${shortDate(d)}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addMonths(DateTime m, int delta) => DateTime(m.year, m.month + delta);

/// "30.11.2026, 19:18 Uhr"
String dateTimeLabel(DateTime d) =>
    '${longDate(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} Uhr';
