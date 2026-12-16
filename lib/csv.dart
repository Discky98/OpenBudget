import 'ledger.dart';

String csvFor(Month m, String code, {bool projected = false}) {
  String quote(String s) {
    final safe = RegExp(r'^[\s\uFEFF]*[=+@-]').hasMatch(s) ? "'$s" : s;
    return '"${safe.replaceAll('"', '""')}"';
  }

  return [
    'Date,Category,Note,Amount,Currency',
    for (final e in m.rows)
      '${e.date},${quote(e.category)},${quote(e.note)},${projected ? (e.amount / 1000000).toStringAsFixed(6) : decimal(e.amount)},$code',
    '',
  ].join('\r\n');
}
