import 'package:sqflite/sqflite.dart';
import 'package:intl/intl.dart';

const expenses = [
  'Food',
  'Transport',
  'Home',
  'Shopping',
  'Health',
  'Leisure',
  'Other',
];
const incomes = ['Salary', 'Freelance', 'Gift', 'Other'];
String day(DateTime d) => DateFormat('yyyy-MM-dd', 'en').format(d);
String period(DateTime d) => day(d).substring(0, 7);
int? cents(String text) {
  final s = text.trim();
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(s)) return null;
  final parts = s.split('.');
  final n =
      int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  return n > 0 ? n : null;
}

String decimal(int n) =>
    "${n < 0 ? '-' : ''}${n.abs() ~/ 100}.${(n.abs() % 100).toString().padLeft(2, '0')}";

class Entry {
  final int? id;
  final int amount;
  final String category, date, note;
  const Entry(this.amount, this.category, this.date, this.note, [this.id]);
  Map<String, Object?> get row => {
    'amount': amount,
    'category': category,
    'date': date,
    'note': note,
  };
}

class Ledger {
  final Database db;
  Ledger(this.db);
  static Future<Ledger> open(
    DatabaseFactory factory,
    String path,
  ) async => Ledger(
    await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE entries(id INTEGER PRIMARY KEY, amount INTEGER NOT NULL CHECK(amount!=0), category TEXT NOT NULL,date TEXT NOT NULL,note TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE limits(month TEXT,category TEXT,cap INTEGER NOT NULL CHECK(cap>0),PRIMARY KEY(month,category))',
          );
          await db.execute(
            'CREATE TABLE preferences(key TEXT PRIMARY KEY,value TEXT NOT NULL)',
          );
        },
      ),
    ),
  );
  Future<List<Entry>> read() async => [
    for (final r in await db.query('entries', orderBy: 'date DESC,id DESC'))
      Entry(
        r['amount'] as int,
        r['category'] as String,
        r['date'] as String,
        r['note'] as String,
        r['id'] as int,
      ),
  ];
  Future<void> save(Entry e) async {
    if (e.id == null) {
      await db.insert('entries', e.row);
    } else {
      await db.update('entries', e.row, where: 'id=?', whereArgs: [e.id]);
    }
  }

  Future<void> remove(int id) async {
    await db.delete('entries', where: 'id=?', whereArgs: [id]);
  }

  Future<Map<String, int>> limits(String month) async => {
    for (final r in await db.query(
      'limits',
      where: 'month=?',
      whereArgs: [month],
    ))
      r['category'] as String: r['cap'] as int,
  };
  Future<void> limit(String month, String category, int? cap) async {
    if (cap == null) {
      await db.delete(
        'limits',
        where: 'month=? AND category=?',
        whereArgs: [month, category],
      );
    } else {
      await db.insert('limits', {
        'month': month,
        'category': category,
        'cap': cap,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<Map<String, String>> prefs() async => {
    for (final r in await db.query('preferences'))
      r['key'] as String: r['value'] as String,
  };
  Future<void> set(String key, String value) async {
    await db.insert('preferences', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

class Month {
  final List<Entry> rows;
  Month(List<Entry> all, String month)
    : rows = all.where((e) => e.date.startsWith(month)).toList();
  int get income => rows.fold(0, (s, e) => s + (e.amount > 0 ? e.amount : 0));
  int spent([String? category]) => rows.fold(
    0,
    (s, e) =>
        s -
        (e.amount < 0 && (category == null || category == e.category)
            ? e.amount
            : 0),
  );
  int get net => income - spent();
  String? warning(String category, int cap) {
    final n = spent(category);
    return n > cap
        ? 'Over budget'
        : n == cap
        ? 'Limit reached'
        : n * 5 >= cap * 4
        ? 'Near limit'
        : null;
  }
}
