import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/ledger.dart';
import 'package:openbudget/bills.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'Review once, skip, and preserve the anchor after leap February',
    () async {
      sqfliteFfiInit();
      final db = await Ledger.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(db.db.close);
      await db.db.insert('bills', {
        'name': 'Rent',
        'amount': -500,
        'category': 'Home',
        'currency': 'TZS',
        'anchor': '2028-01-31',
        'cadence': 'Monthly',
        'lead': 2,
      });
      final b = (await db.bills()).single;
      expect(await db.read(), isEmpty);
      await db.advance(b, b.draft);
      await expectLater(db.advance(b, b.draft), throwsStateError);
      final next = (await db.bills()).single;
      expect(next.draft.date, '2028-02-29');
      await db.advance(next, null);
      expect((await db.bills()).single.draft.date, '2028-03-31');
      expect((await db.read()).single.currency, 'TZS');
    },
  );
}
