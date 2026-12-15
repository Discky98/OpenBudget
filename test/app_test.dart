import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/ledger.dart';
import 'package:openbudget/csv.dart';
import 'package:openbudget/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('money precision and invalid inputs', () {
    expect(cents('10.05'), 1005);
    expect(cents('0.1'), 10);
    for (final input in ['0', '-2', '1.003', 'NaN', '']) {
      expect(cents(input), isNull);
    }
  });
  test('month boundaries and alert thresholds', () {
    for (final pair in [
      (79, null),
      (80, 'Near limit'),
      (100, 'Limit reached'),
      (101, 'Over budget'),
    ]) {
      final m = Month([
        Entry(-pair.$1, 'Food', '2026-12-01', ''),
        const Entry(300, 'Salary', '2026-12-02', ''),
        const Entry(-90, 'Food', '2027-01-01', ''),
      ], '2026-12');
      expect(m.warning('Food', 100), pair.$2);
      expect(m.net, 300 - pair.$1);
    }
  });
  test('export escapes quotes and formulas', () {
    final csv = csvFor(
      Month([const Entry(-105, 'Food', '2026-01-02', '=a,"b"')], '2026-01'),
      'KES',
    );
    expect(csv, contains("\"'=a,\"\"b\"\"\",-1.05,KES"));
  });
  test('SQLite persists offline, edits and deletes', () async {
    final dir = await Directory.systemTemp.createTemp();
    final path = '${dir.path}/ledger.db';
    var db = await Ledger.open(databaseFactoryFfi, path);
    await db.save(const Entry(-200, 'Food', '2026-02-01', 'Tea'));
    await db.limit('2026-02', 'Food', 250);
    await db.set('currency', 'EUR');
    await db.db.close();
    db = await Ledger.open(databaseFactoryFfi, path);
    expect((await db.prefs())['currency'], 'EUR');
    expect((await db.limits('2026-02'))['Food'], 250);
    expect(await db.limits('2026-03'), isEmpty);
    final id = (await db.read()).single.id!;
    await db.save(Entry(500, 'Salary', '2026-02-01', '', id));
    expect((await db.read()).single.amount, 500);
    await db.remove(id);
    expect(await db.read(), isEmpty);
    await db.db.close();
    await dir.delete(recursive: true);
  });
  testWidgets('mobile navigation, expense and report', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await Ledger.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    await tester.pumpWidget(BudgetApp(db));
    Future<void> settle() async {
      await tester.pump();
      await tester.pumpAndSettle();
    }

    await settle();
    await tester.tap(find.text('Expense'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '25.50');
    await tester.ensureVisible(find.text('Save transaction'));
    await tester.tap(find.text('Save transaction'));
    await tester.pumpAndSettle();
    await settle();
    expect(find.text('Food'), findsOneWidget);
    for (final tab in ['Activity', 'Budgets', 'Reports', 'Settings', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      if (tab == 'Reports') {
        expect(find.text('Export month as CSV'), findsOneWidget);
      }
    }
    await db.db.close();
  });
}
