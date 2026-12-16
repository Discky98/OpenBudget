import 'ledger.dart';

class SpendingAlert {
  final String category;
  final int usual, current, weeks;
  final List<Entry> entries;
  SpendingAlert(
    this.category,
    this.usual,
    this.current,
    this.weeks,
    this.entries,
  );
}

// Week boundaries follow the device calendar. UTC date-only values avoid DST gaps.
List<SpendingAlert> unusualSpending(List<Entry> entries, DateTime now) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final buckets = <String, List<int>>{};
  final recent = <String, List<Entry>>{};
  for (final e in entries) {
    if (e.amount >= 0) continue;
    final d = DateTime.parse('${e.date}T00:00:00Z');
    if (d.isAfter(today)) continue;
    final index = (monday.difference(d).inDays + 6) ~/ 7;
    if (index > 4) continue;
    final totals = buckets.putIfAbsent(e.category, () => List.filled(5, 0));
    totals[index] -= e.amount;
    if (index == 0) recent.putIfAbsent(e.category, () => []).add(e);
  }
  final alerts = <SpendingAlert>[];
  for (final item in recent.entries) {
    final totals = buckets[item.key]!;
    final active = totals.skip(1).where((n) => n > 0);
    if (active.length < 2) continue;
    final average = (active.reduce((a, b) => a + b) / active.length).round();
    if (totals.first >= average * 1.5) {
      alerts.add(
        SpendingAlert(
          item.key,
          average,
          totals.first,
          active.length,
          item.value,
        ),
      );
    }
  }
  return alerts
    ..sort((a, b) => (b.current - b.usual).compareTo(a.current - a.usual));
}
