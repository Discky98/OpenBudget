import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/ledger.dart';
import 'package:openbudget/plans.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'TZS goal history, projection, completion and overpayment guard',
    () async {
      sqfliteFfiInit();
      final db = await Ledger.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(db.db.close);
      final id = await db.db.insert('plans', {
        'kind': 'goal',
        'name': 'Laptop',
        'target': 150000000,
        'created': '2026-01-01',
        'deadline': '2026-05-01',
        'currency': 'TZS',
      });
      await db.contribute(id, 75000000, '2026-01-11');
      final p = (await db.plans('goal')).single;
      expect(p.progress, .5);
      expect(day(p.estimate(DateTime(2026, 1, 11))!), '2026-01-21');
      await expectLater(
        db.contribute(id, 75000001, '2026-01-14'),
        throwsStateError,
      );
      await db.contribute(id, 75000000, '2026-01-15');
      final done = (await db.plans('goal')).single;
      expect(done.remaining, 0);
      expect(done.history.length, 2);
      expect(day(done.estimate(DateTime.now())!), '2026-01-15');
      expect(await db.read(), isEmpty);
      await db.removePlan(id);
      expect(await db.db.query('payments'), isEmpty);
    },
  );
}
