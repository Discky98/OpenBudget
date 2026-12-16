import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/ledger.dart';
import 'package:openbudget/main.dart';
import 'package:openbudget/rates.dart';
import 'package:openbudget/csv.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  test('Offline rates cover all currencies and survive caching', () {
    final rates = Rates.parse(initialRates.encode());
    expect(currencies.length, 49);
    for (final key in currencies.keys) {
      expect(rates.project(100, key, key), 1000000);
      expect(rates.project(-1, key, 'GBP'), isNegative);
    }
    expect(Rates.cached('{}'), initialRates);
    expect(rates.project(100, 'USD', 'KES'), 130185223);
    final month = Month([
      Entry(rates.project(-100, 'USD', 'EUR'), 'Food', '2026-12-01', ''),
    ], '2026-12');
    expect(csvFor(month, 'EUR', projected: true), contains('-0.929690,EUR'));
  });
  test('v1 upgrade keeps original amounts and saved currency', () async {
    final dir = await Directory.systemTemp.createTemp();
    final path = '${dir.path}/upgrade.db';
    final legacy = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE preferences(key TEXT PRIMARY KEY,value TEXT)',
          );
          await db.execute("INSERT INTO preferences VALUES ('currency','UGX')");
          await db.execute(
            'CREATE TABLE entries(id INTEGER PRIMARY KEY,amount INTEGER,category TEXT,date TEXT,note TEXT)',
          );
          await db.execute(
            "INSERT INTO entries VALUES(1,-50000,'Food','2026-12-01','')",
          );
          await db.execute(
            'CREATE TABLE limits(month TEXT,category TEXT,cap INTEGER)',
          );
          await db.execute("INSERT INTO limits VALUES('2026-12','Food',60000)");
        },
      ),
    );
    await legacy.close();
    final db = await Ledger.open(databaseFactoryFfi, path);
    expect((await db.read()).single.currency, 'UGX');
    expect((await db.originalLimits('2026-12'))['Food'], (60000, 'UGX'));
    await db.set('currency', 'USD');
    expect((await db.read()).single.amount, -50000);
    await db.db.close();
    await dir.delete(recursive: true);
  });
  testWidgets('Switch currencies with a populated ledger and budget', (
    t,
  ) async {
    final db = await Ledger.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    final today = DateTime.now();
    await db.save(Entry(-13019, 'Food', day(today), 'Lunch'));
    await db.limit(period(today), 'Food', 26037);
    await t.pumpWidget(BudgetApp(db));
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await t.pumpAndSettle();
    }

    await tap('Settings');
    await tap('KES · Kenyan shilling');
    await t.enterText(find.byType(TextField), 'USD');
    await t.pumpAndSettle();
    await tap('US dollar');
    await tap('Budgets');
    expect(find.text('USD 1.00 / USD 2.00'), findsOneWidget);
    await tap('Home');
    expect(find.text('-USD 1.00'), findsWidgets);
    expect((await db.read()).single.amount, -13019);
    await db.db.close();
  });
}
