import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/main.dart';
import 'package:openbudget/ledger.dart';
import 'package:openbudget/side_menu.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  testWidgets(
    'Menu reaches every tab, closes on Back and opens tools from Activity',
    (t) async {
      t.view.physicalSize = const Size(360, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final db = await Ledger.open(
        databaseFactoryFfiNoIsolate,
        inMemoryDatabasePath,
      );
      addTearDown(db.db.close);
      await db.db.insert('bills', {
        'name': 'Rent',
        'amount': -100,
        'category': 'Home',
        'currency': 'KES',
        'anchor': day(DateTime.now()),
        'cadence': 'Monthly',
        'lead': 2,
      });
      await t.pumpWidget(BudgetApp(db));
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> back() async {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }

      Future<void> open() => tap(find.byType(DrawerButton));
      Finder link(String title) => find.descendant(
        of: find.byType(SideMenu),
        matching: find.text(title),
      );
      for (final i in [2, 3, 4, 0, 1]) {
        await open();
        await tap(link(mainTabs[i].$1));
        expect(
          t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
          i,
        );
      }
      await open();
      expect(find.byType(Badge), findsOneWidget);
      await back();
      expect(find.byType(SideMenu), findsNothing);
      expect(
        t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      for (final title in [
        'Savings goals',
        'Debts & loans',
        'Recurring bills',
        'Scan receipt',
      ]) {
        await open();
        await tap(link(title));
        expect(
          find.text(title == 'Scan receipt' ? 'Take receipt photo' : title),
          findsOneWidget,
        );
        await back();
        expect(
          t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
          1,
        );
      }
      await t.flingFrom(const Offset(1, 300), const Offset(310, 0), 1000);
      await t.pumpAndSettle();
      expect(link('Savings goals'), findsOneWidget);
      await tap(find.byTooltip('Close menu'));
      expect(find.byType(SideMenu), findsNothing);
    },
  );
}
