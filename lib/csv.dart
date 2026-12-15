import 'ledger.dart';

String csvFor(Month m, String code) {
  String quote(String s) {
    final safe = RegExp(r'^[\s\uFEFF]*[=+@-]').hasMatch(s) ? "'$s" : s;
    return '"${safe.replaceAll('"', '""')}"';
  }

  return [
    'Date,Category,Note,Amount,Currency',
    for (final e in m.rows)
      '${e.date},${quote(e.category)},${quote(e.note)},${decimal(e.amount)},$code',
    '',
  ].join('\r\n');
}
