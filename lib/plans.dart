import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'ledger.dart';
import 'style.dart';

typedef RowData = Map<String, Object?>;
String shortDate(DateTime d) => DateFormat.yMMMd().format(d);
DateTime calendar(DateTime d) => DateTime.utc(d.year, d.month, d.day);

class Plan {
  final RowData row;
  final List<RowData> history;
  Plan(this.row, this.history);
  int get id => row['id'] as int;
  String get name => row['name'] as String;
  String get currency => row['currency'] as String;
  DateTime get deadline => DateTime.parse(row['deadline'] as String);
  int get target => row['target'] as int;
  int get paid => history.fold(0, (n, h) => n + (h['amount'] as int));
  int get remaining => target - paid;
  double get progress => paid / target;
  DateTime? estimate(DateTime now) {
    if (paid == 0) return null;
    if (remaining == 0) return DateTime.parse(history.first['date'] as String);
    final elapsed = calendar(
      now,
    ).difference(calendar(DateTime.parse(row['created'] as String))).inDays;
    if (elapsed < 1) return null;
    final days = (remaining * 1.0 / paid * elapsed).ceil();
    if (days > 365000) return null;
    return calendar(now).add(Duration(days: days));
  }
}

extension Plans on Ledger {
  Future<List<Plan>> plans(String kind) async {
    final rows = await db.query(
      'plans',
      where: 'kind=?',
      whereArgs: [kind],
      orderBy: 'id DESC',
    );
    final payments = await db.query('payments', orderBy: 'date DESC,id DESC');
    return [
      for (final r in rows)
        Plan(r, payments.where((p) => p['plan'] == r['id']).toList()),
    ];
  }

  Future<void> contribute(int id, int amount, String date) => db.transaction((
    tx,
  ) async {
    final result = await tx.rawQuery(
      'SELECT target-COALESCE((SELECT SUM(amount) FROM payments WHERE plan=?),0) AS leftToPay FROM plans WHERE id=?',
      [id, id],
    );
    if (result.isEmpty ||
        amount <= 0 ||
        amount > (result.single['leftToPay'] as int))
      throw StateError('Invalid contribution');
    await tx.insert('payments', {'plan': id, 'amount': amount, 'date': date});
  });
  Future<void> removePlan(int id) => db.transaction((tx) async {
    await tx.delete('payments', where: 'plan=?', whereArgs: [id]);
    await tx.delete('plans', where: 'id=?', whereArgs: [id]);
  });
}

class PlanBook extends StatefulWidget {
  final Ledger ledger;
  final String currency;
  final bool hidden;
  const PlanBook(this.ledger, this.currency, this.hidden, {super.key});
  @override
  State<PlanBook> createState() => _BookState();
}

class _BookState extends State<PlanBook> {
  List<Plan>? records;
  bool busy = false;
  String money(int n, String currency) => widget.hidden
      ? '••••'
      : '$currency ${NumberFormat('#,##0.00').format(n / 100)}';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load([Future<void> Function()? change]) async {
    if (busy) return;
    busy = true;
    try {
      await change?.call();
      final list = await widget.ledger.plans('goal');
      if (mounted) setState(() => records = list);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not update plans.'),
            action: SnackBarAction(label: 'Refresh', onPressed: () => load()),
          ),
        );
    } finally {
      busy = false;
    }
  }

  Future<void> form([Plan? plan]) async {
    final now = DateTime.now();
    var due = DateTime(now.year, now.month + 1, now.day);
    var name = '', amount = '';
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: Text(plan == null ? 'New goal' : 'Add contribution'),
          content: SingleChildScrollView(
            child: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (plan == null)
                    TextFormField(
                      decoration: const InputDecoration(labelText: 'Goal name'),
                      maxLength: 60,
                      onChanged: (v) => name = v.trim(),
                      validator: (_) => name.isEmpty ? 'Enter a name' : null,
                    ),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText:
                          '${plan == null ? "Target" : "Amount"} · ${plan?.currency ?? widget.currency}',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => amount = v,
                    validator: (_) {
                      final value = cents(amount);
                      if (value == null) return 'Enter a positive amount';
                      if (plan != null && value > plan.remaining)
                        return 'Exceeds remaining amount';
                      return null;
                    },
                  ),
                  if (plan == null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Deadline'),
                      subtitle: Text(shortDate(due)),
                      trailing: const Icon(Icons.calendar_month),
                      onTap: () async {
                        final result = await showDatePicker(
                          context: c,
                          initialDate: due,
                          firstDate: now,
                          lastDate: DateTime(2200, 12, 31),
                        );
                        if (result != null && c.mounted)
                          update(() => due = result);
                      },
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) Navigator.pop(c, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await load(() async {
      if (plan != null) {
        await widget.ledger.contribute(plan.id, cents(amount)!, day(now));
        return;
      }
      await widget.ledger.db.insert('plans', {
        'kind': 'goal',
        'name': name,
        'target': cents(amount),
        'currency': widget.currency,
        'deadline': day(due),
        'created': day(now),
      });
    });
  }

  Future<void> remove(Plan p, [RowData? payment]) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          payment == null
              ? 'Delete ${p.name} and its history?'
              : 'Remove this payment?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted)
      await load(() async {
        if (payment == null) {
          await widget.ledger.removePlan(p.id);
        } else {
          await widget.ledger.db.delete(
            'payments',
            where: 'id=?',
            whereArgs: [payment['id']],
          );
        }
      });
  }

  Widget card(Plan p) {
    final now = DateTime.now(), eta = p.estimate(DateTime.now());
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(p.name, style: display.copyWith(fontSize: 20)),
                ),
                IconButton(
                  tooltip: 'Delete plan',
                  onPressed: () => remove(p),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Text(
              '${money(p.paid, p.currency)} of ${money(p.target, p.currency)}',
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: p.progress,
              minHeight: 9,
              borderRadius: BorderRadius.circular(8),
              color: p.remaining == 0 ? Colors.teal : purple,
            ),
            const SizedBox(height: 10),
            Text(
              '${(100 * p.progress).floor()}% · ${money(p.remaining, p.currency)} left',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              'Deadline · ${shortDate(p.deadline)}',
              style: TextStyle(
                color:
                    p.remaining > 0 && day(now).compareTo(day(p.deadline)) > 0
                    ? Colors.deepOrange
                    : muted,
              ),
            ),
            Text(
              p.remaining == 0
                  ? 'Completed · ${shortDate(eta!)}'
                  : eta == null
                  ? 'Estimate pending a daily saving rate'
                  : 'Estimated finish · ${shortDate(eta)}',
            ),
            if (p.history.isNotEmpty)
              ExpansionTile(
                key: PageStorageKey(p.id),
                tilePadding: EdgeInsets.zero,
                title: Text('History (${p.history.length})'),
                children: [
                  for (final h in p.history)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(money(h['amount'] as int, p.currency)),
                      subtitle: Text(h['date'] as String),
                      trailing: IconButton(
                        tooltip: 'Remove payment',
                        onPressed: () => remove(p, h),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                    ),
                ],
              ),
            if (p.remaining > 0)
              FilledButton.tonalIcon(
                onPressed: () => form(p),
                icon: const Icon(Icons.add),
                label: const Text('Add contribution'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Savings goals')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Velvet(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.savings_outlined, color: gold, size: 32),
                  const SizedBox(height: 14),
                  Text(
                    'Plan your next milestone',
                    style: display.copyWith(color: Colors.white, fontSize: 21),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Track savings separately from your account balance. Estimates use your average daily savings since starting.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (records == null)
            const LinearProgressIndicator()
          else
            for (final p in records!) card(p),
        ],
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => form(),
      icon: const Icon(Icons.add),
      label: const Text('New goal'),
    ),
  );
}
