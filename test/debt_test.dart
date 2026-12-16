import 'package:flutter/material.dart';
import 'package:openbudget/plans.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/debt.dart';
import 'package:openbudget/ledger.dart';

void main() {
  testWidgets(
    'Loan schedule records a partial repayment without changing cash',
    (t) async {
      sqfliteFfiInit();
      final db = await Ledger.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(db.db.close);
      await db.db.insert('plans', {
        'kind': 'debt',
        'name': 'School fees',
        'principal': 120000,
        'target': 120000,
        'direction': 'I owe',
        'currency': 'TZS',
        'months': 3,
        'rate': 0,
        'created': '2025-01-01',
        'deadline': '2025-01-31',
      });
      await t.pumpWidget(
        MaterialApp(home: PlanBook(db, 'TZS', false, debt: true)),
      );
      await t.pumpAndSettle();
      expect(find.text('School fees'), findsOneWidget);
      final button = find.text('Record repayment');
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), '400');
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final loan = (await db.plans('debt')).single;
      expect(loan.remaining, 80000);
      expect(day(loan.next!.due), '2025-02-28');
      expect(await db.read(), isEmpty);
    },
  );

  test('Fixed interest, partial payments and rounding preserve total', () {
    expect(repaymentTotal(100000, 1200, 6), 106000);
    expect(repaymentTotal(100000, 0, 6), 100000);
    final rows = schedule(DateTime(2026, 1, 31), 3, 10001, 3500);
    expect(rows.first.remaining, 0);
    expect(rows[1].remaining, 3168);
    expect(day(rows[1].due), '2026-02-28');
    expect(day(rows.last.due), '2026-03-31');
    expect(rows.fold<int>(0, (n, i) => n + i.remaining), 6501);
  });
}
