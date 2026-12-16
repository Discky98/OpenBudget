import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'ledger.dart';
import 'debt.dart';
import 'reminders.dart';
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
  List<Installment> get installments =>
      schedule(deadline, row['months'] as int, target, paid);
  Installment? get next =>
      installments.where((i) => i.remaining > 0).firstOrNull;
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
        amount > (result.single['leftToPay'] as int)) {
      throw StateError('Invalid contribution');
    }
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
  final bool debt;
  const PlanBook(
    this.ledger,
    this.currency,
    this.hidden, {
    this.debt = false,
    super.key,
  });
  @override
  State<PlanBook> createState() => _BookState();
}

class _BookState extends State<PlanBook> {
  bool get debt => widget.debt;
  String get createLabel => debt ? 'New loan' : 'New goal';
  String get payLabel => debt ? 'Record repayment' : 'Add contribution';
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
      final list = await widget.ledger.plans(debt ? 'debt' : 'goal');
      if (mounted) setState(() => records = list);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not update plans.'),
            action: SnackBarAction(label: 'Refresh', onPressed: () => load()),
          ),
        );
      }
    } finally {
      busy = false;
    }
  }

  Future<void> remind(int id) async {
    if (!debt) return;
    final plan = records?.where((p) => p.id == id).firstOrNull;
    final ok = await Reminders.schedule(id * 2 + 1, plan?.next?.due);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Device reminder unavailable. Check notification permissions.',
          ),
        ),
      );
    }
  }

  Future<void> form([Plan? plan]) async {
    var direction = 'I owe', months = 12, rate = 0;
    int? changedId = plan?.id;
    final now = DateTime.now();
    var due = nextMonth(now, 1);
    var name = '', amount = '';
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: Text(plan == null ? createLabel : payLabel),
          content: SingleChildScrollView(
            child: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (plan == null)
                    TextFormField(
                      decoration: InputDecoration(
                        labelText: debt ? 'Person or lender' : 'Goal name',
                      ),
                      maxLength: 60,
                      onChanged: (v) => name = v.trim(),
                      validator: (_) => name.isEmpty ? 'Enter a name' : null,
                    ),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText:
                          '${plan == null ? (debt ? "Principal" : "Target") : "Amount"} · ${plan?.currency ?? widget.currency}',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => amount = v,
                    validator: (_) {
                      final value = cents(amount);
                      if (value == null) return 'Enter a positive amount';
                      if (plan != null && value > plan.remaining) {
                        return 'Exceeds remaining amount';
                      }
                      return null;
                    },
                  ),
                  if (debt && plan == null) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: direction,
                      items: [
                        for (final v in ['I owe', 'Owed to me'])
                          DropdownMenuItem(value: v, child: Text(v)),
                      ],
                      onChanged: (v) => direction = v!,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: '12',
                      decoration: const InputDecoration(
                        labelText: 'Monthly installments',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (v) => months = int.tryParse(v) ?? 0,
                      validator: (_) =>
                          months < 1 ||
                              months > 360 ||
                              months > (cents(amount) ?? 0)
                          ? 'Use 1–360 payments of at least 0.01'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: 'Annual interest % (optional)',
                        helperText: 'Fixed simple interest over the term',
                        helperMaxLines: 2,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (v) => rate =
                          v.trim().isEmpty ||
                              RegExp(r'^0(\.0{1,2})?$').hasMatch(v)
                          ? 0
                          : cents(v) ?? -1,
                      validator: (_) => rate < 0 || rate > 10000
                          ? 'Enter 0 to 100 percent'
                          : null,
                    ),
                  ],
                  if (plan == null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(debt ? 'First payment' : 'Deadline'),
                      subtitle: Text(shortDate(due)),
                      trailing: const Icon(Icons.calendar_month),
                      onTap: () async {
                        final result = await showDatePicker(
                          context: c,
                          initialDate: due,
                          firstDate: debt ? DateTime(1900) : now,
                          lastDate: DateTime(2200, 12, 31),
                        );
                        if (result != null && c.mounted) {
                          update(() => due = result);
                        }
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
      changedId = await widget.ledger.db.insert('plans', {
        'kind': debt ? 'debt' : 'goal',
        if (debt) ...{
          'direction': direction,
          'principal': cents(amount),
          'months': months,
          'rate': rate,
        },
        'name': name,
        'target': debt
            ? repaymentTotal(cents(amount)!, rate, months)
            : cents(amount),
        'currency': widget.currency,
        'deadline': day(due),
        'created': day(now),
      });
    });
    if (changedId != null) await remind(changedId!);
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
    if (ok == true && mounted) {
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
      await remind(p.id);
    }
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
            if (debt) ...[
              Text(
                '${p.row["direction"]} · Principal ${money(p.row["principal"] as int, p.currency)}',
              ),
              Text(
                '${decimal(p.row["rate"] as int)}% annual simple interest · ${p.row["months"]} months',
              ),
              if (p.next case final next?)
                Text(
                  '${dueLabel(next.due)} · ${shortDate(next.due)} · ${money(next.remaining, p.currency)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: purple,
                  ),
                )
              else
                const Text('Fully repaid'),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Repayment schedule'),
                children: [
                  for (final i in p.installments)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(shortDate(i.due)),
                      subtitle: Text(
                        i.remaining == 0
                            ? 'Paid'
                            : '${money(i.remaining, p.currency)} due of ${money(i.amount, p.currency)}',
                      ),
                    ),
                ],
              ),
            ] else ...[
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
            ],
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
                label: Text(payLabel),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(debt ? 'Debts & loans' : 'Savings goals')),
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
                  Icon(
                    debt ? Icons.handshake_outlined : Icons.savings_outlined,
                    color: gold,
                    size: 32,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    debt
                        ? 'Track what’s outstanding'
                        : 'Plan your next milestone',
                    style: display.copyWith(color: Colors.white, fontSize: 21),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    debt
                        ? 'Repayments apply to the earliest installment first. Reminders arrive two days before the next payment. This tracker is separate from your cash balance.'
                        : 'Track savings separately from your account balance. Estimates use your average daily savings since starting.',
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
      label: Text(createLabel),
    ),
  );
}
