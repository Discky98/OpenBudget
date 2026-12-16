import 'package:sqflite/sqflite.dart';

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
String day(DateTime d) => d.toIso8601String().substring(0, 10);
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
  final String category, date, note, currency, items;
  const Entry(
    this.amount,
    this.category,
    this.date,
    this.note, [
    this.id,
    this.currency = 'KES',
    this.items = '',
  ]);
  Map<String, Object?> get row => {
    'amount': amount,
    'category': category,
    'date': date,
    'note': note,
    'currency': currency,
    'items': items,
  };
}

Future<void> createPlans(Database db) async {
  await db.execute(
    'CREATE TABLE plans(id INTEGER PRIMARY KEY,kind TEXT NOT NULL,name TEXT NOT NULL,target INTEGER NOT NULL CHECK(target>0),currency TEXT NOT NULL,deadline TEXT NOT NULL,created TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE payments(id INTEGER PRIMARY KEY,plan INTEGER NOT NULL,amount INTEGER NOT NULL CHECK(amount>0),date TEXT NOT NULL)',
  );
}

Future<void> createBills(Database db) => db.execute(
  'CREATE TABLE bills(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL,amount INTEGER NOT NULL,category TEXT NOT NULL,currency TEXT NOT NULL,anchor TEXT NOT NULL,cadence TEXT NOT NULL,occurrence INTEGER NOT NULL DEFAULT 0,lead INTEGER NOT NULL)',
);

Future<void> addLoanFields(Database db) async {
  for (final column in [
    'principal INTEGER',
    'rate INTEGER',
    'months INTEGER',
    'direction TEXT',
  ]) {
    await db.execute('ALTER TABLE plans ADD COLUMN $column');
  }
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
        version: 6,
        onUpgrade: (db, old, _) async {
          if (old < 5) {
            await db.execute(
              "ALTER TABLE entries ADD COLUMN items TEXT NOT NULL DEFAULT ''",
            );
          }
          if (old < 4) await createBills(db);
          if (old < 3) await createPlans(db);
          if (old < 6) await addLoanFields(db);
          if (old < 2) {
            for (final table in ['entries', 'limits']) {
              await db.execute(
                "ALTER TABLE $table ADD COLUMN currency TEXT NOT NULL DEFAULT 'KES'",
              );
              await db.execute(
                "UPDATE $table SET currency=COALESCE((SELECT value FROM preferences WHERE key='currency'),'KES')",
              );
            }
          }
        },
        onCreate: (db, _) async {
          await createBills(db);
          await createPlans(db);
          await addLoanFields(db);
          await db.execute(
            'CREATE TABLE entries(id INTEGER PRIMARY KEY, amount INTEGER NOT NULL CHECK(amount!=0), category TEXT NOT NULL,date TEXT NOT NULL,note TEXT NOT NULL,currency TEXT NOT NULL,items TEXT NOT NULL DEFAULT \'\')',
          );
          await db.execute(
            'CREATE TABLE limits(month TEXT,category TEXT,cap INTEGER NOT NULL CHECK(cap>0),currency TEXT NOT NULL,PRIMARY KEY(month,category))',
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
        r['currency'] as String,
        r['items'] as String,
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
  Future<Map<String, (int, String)>> originalLimits(String month) async => {
    for (final row in await db.query(
      'limits',
      where: 'month=?',
      whereArgs: [month],
    ))
      row['category'] as String: (row['cap'] as int, row['currency'] as String),
  };
  Future<int> copyMissingLimits(
    String source,
    String target,
  ) => db.transaction((tx) async {
    await tx.execute(
      'INSERT OR IGNORE INTO limits(month,category,cap,currency) SELECT ?,category,cap,currency FROM limits WHERE month=?',
      [target, source],
    );
    return Sqflite.firstIntValue(await tx.rawQuery('SELECT changes()')) ?? 0;
  });

  Future<void> limit(
    String month,
    String category,
    int? cap, [
    String currency = 'KES',
  ]) async {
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
        'currency': currency,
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
