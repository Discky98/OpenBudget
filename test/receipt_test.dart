import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/receipt.dart';
import 'package:openbudget/ledger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('Extract receipt fields and keep items after saving', () async {
    final r = Receipt.parse(
      'Kariakoo Market\nDate 16/12/2026\nMilk 5,000\nBread 2,500\nSubtotal 7,500\nTOTAL TZS 7,500.00\nChange 2,500',
    );
    expect(r.merchant, 'Kariakoo Market');
    expect(r.total, 750000);
    expect(day(r.date!), '2026-12-16');
    expect(r.items, 'Milk 5,000\nBread 2,500');
    sqfliteFfiInit();
    final db = await Ledger.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(db.db.close);
    await db.save(
      Entry(-r.total!, 'Food', day(r.date!), r.merchant, null, 'TZS', r.items),
    );
    expect((await db.read()).single.items, r.items);
  });
  test('Reject invalid dates, ignore cash and handle split totals', () {
    expect(Receipt.parse('Store\n31/02/2026\nCash 1000').date, isNull);
    expect(Receipt.parse('Store\nCash 1000').total, isNull);
    expect(Receipt.parse('Store\nJumla\n1.500.000,50').total, 150000050);
  });
}
