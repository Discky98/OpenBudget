import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/ledger.dart';
import 'package:openbudget/main.dart';
import 'package:openbudget/skeleton.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  Future<Ledger> ledger() async {
    final db = await Ledger.open(
      databaseFactoryFfiNoIsolate,
      inMemoryDatabasePath,
    );
    addTearDown(db.db.close);
    return db;
  }

  test(
    'Copy preserves existing limits and source currency across years',
    () async {
      final db = await ledger();
      await db.limit('2025-12', 'Food', 100, 'EUR');
      await db.limit('2025-12', 'Home', 500, 'USD');
      await db.limit('2026-01', 'Home', 150);
      expect(await db.copyMissingLimits('2025-12', '2026-01'), 1);
      expect(await db.copyMissingLimits('2025-12', '2026-01'), 0);
      expect(await db.originalLimits('2026-01'), {
        'Home': (150, 'KES'),
        'Food': (100, 'EUR'),
      });
    },
  );
  testWidgets('Reduced motion leaves the loading surface static', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: BudgetSkeleton()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.bySemanticsLabel('Loading budget'), findsOneWidget);
  });
  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<Ledger> start(WidgetTester t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final db = await ledger();
    final today = day(DateTime.now());
    await db.save(Entry(-350, 'Food', today, 'Lunch', null, 'USD'));
    await db.save(Entry(1500, 'Salary', today, 'Work'));
    await t.pumpWidget(BudgetApp(db));
    expect(find.byType(BudgetSkeleton), findsOneWidget);
    await t.pumpAndSettle();
    return db;
  }

  testWidgets('Search, reset, report filtering, back and month navigation', (
    t,
  ) async {
    await start(t);
    await tap(t, find.byTooltip('Search'));
    await t.enterText(find.byType(TextField), 'work');
    await t.pumpAndSettle();
    expect(find.text('Lunch'), findsNothing);
    await tap(t, find.text('Reset'));
    expect(find.text('Lunch'), findsOneWidget);
    await tap(t, find.text('Reports').last);
    await tap(t, find.text('Food'));
    expect(find.text('Work'), findsNothing);
    expect(find.text('Lunch'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Recent activity'), findsOneWidget);
    await tap(t, find.byTooltip('Previous month'));
    expect(find.text('No transactions yet'), findsOneWidget);
    await tap(t, find.byIcon(Icons.expand_more).first);
    await tap(t, find.text('This month'));
    expect(find.text('Lunch'), findsOneWidget);
  });
  testWidgets('Privacy persists and export requires confirmation', (t) async {
    final db = await start(t);
    await tap(t, find.byTooltip('Toggle amounts'));
    expect((await db.prefs())['hidden'], 'true');
    await tap(t, find.text('Reports').last);
    await tap(t, find.text('Export month as CSV'));
    expect(find.text('Export visible amounts?'), findsOneWidget);
    await tap(t, find.text('Cancel'));
  });
  testWidgets('Repeat and undo retain original money and currency', (t) async {
    final db = await start(t);
    await tap(t, find.text('Lunch'));
    await tap(t, find.byTooltip('Repeat transaction'));
    await tap(t, find.text('Save transaction'));
    expect((await db.read()).length, 3);
    await tap(t, find.text('Lunch').first);
    await tap(t, find.byTooltip('Delete'));
    await tap(t, find.text('Delete'));
    expect((await db.read()).length, 2);
    await tap(t, find.text('Undo'));
    expect(
      (await db.read())
          .where((e) => e.amount == -350 && e.currency == 'USD')
          .length,
      2,
    );
  });
}
