import 'package:flutter_test/flutter_test.dart';
import 'package:openbudget/unusual.dart';
import 'package:openbudget/ledger.dart';

void main() {
  test(
    'Compare Monday weeks across years without future or income leakage',
    () {
      final now = DateTime(2026, 1, 1);
      final list = [
        for (final d in ['2025-12-08', '2025-12-15', '2025-12-22'])
          Entry(-20000, 'Transport', d, ''),
        const Entry(-50000, 'Transport', '2025-12-29', ''),
        const Entry(-25000, 'Transport', '2026-01-01', ''),
        const Entry(-80000, 'Transport', '2026-01-02', ''),
        const Entry(35000, 'Transport', '2026-01-01', ''),
      ];
      final a = unusualSpending(list, now).single;
      expect(a.usual, 20000);
      expect(a.current, 75000);
      expect(a.entries.length, 2);
      expect(unusualSpending(list.skip(2).toList(), now), isEmpty);
      expect(
        unusualSpending([
          ...list.take(3),
          const Entry(-29999, 'Transport', '2026-01-01', ''),
        ], now),
        isEmpty,
      );
    },
  );
}
