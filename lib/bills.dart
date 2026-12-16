import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'editor.dart';
import 'ledger.dart';
import 'reminders.dart';
import 'style.dart';

class Bill {
  final Map<String, Object?> row;
  Bill(this.row);
  int get id => row['id'] as int;
  int get occurrence => row['occurrence'] as int;
  int get lead => row['lead'] as int;
  String get cadence => row['cadence'] as String;
  DateTime get due {
    final first = DateTime.parse(row['anchor'] as String);
    if (cadence == 'Weekly') {
      return DateTime(first.year, first.month, first.day + 7 * occurrence);
    }
    return nextMonth(
      first,
      occurrence *
          (cadence == 'Yearly'
              ? 12
              : cadence == 'Quarterly'
              ? 3
              : 1),
    );
  }

  Entry get draft => Entry(
    row['amount'] as int,
    row['category'] as String,
    day(due),
    row['name'] as String,
    null,
    row['currency'] as String,
  );
  bool get upcoming {
    final now = DateTime.now();
    return !due.isAfter(DateTime(now.year, now.month, now.day + lead));
  }
}

extension Billing on Ledger {
  Future<List<Bill>> bills() async =>
      (await db.query('bills')).map(Bill.new).toList()
        ..sort((a, b) => a.due.compareTo(b.due));
  Future<void> advance(Bill bill, Entry? confirmed) =>
      db.transaction((tx) async {
        final changed = await tx.update(
          'bills',
          {'occurrence': bill.occurrence + 1},
          where: 'id=? AND occurrence=?',
          whereArgs: [bill.id, bill.occurrence],
        );
        if (changed != 1) throw StateError('Already handled');
        if (confirmed != null) await tx.insert('entries', confirmed.row);
      });
}

class Bills extends StatefulWidget {
  final Ledger ledger;
  final String currency;
  final bool hidden;
  const Bills(this.ledger, this.currency, this.hidden, {super.key});
  @override
  State<Bills> createState() => _BillsState();
}

class _BillsState extends State<Bills> {
  List<Bill>? bills;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh([Future<int> Function()? change]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final id = await change?.call();
      final list = await widget.ledger.bills();
      if (mounted) setState(() => bills = list);
      if (id != null) {
        final bill = list.where((b) => b.id == id).firstOrNull;
        final ok = await Reminders.schedule(
          id * 2,
          bill?.due,
          lead: bill?.lead ?? 2,
        );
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
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update bills. Refresh and try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> add() async {
    final form = GlobalKey<FormState>();
    String name = '', amount = '', cadence = 'Monthly', cat = expenses.first;
    var due = DateTime.now(), lead = 2, income = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('New schedule'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Name, e.g. rent',
                    ),
                    maxLength: 80,
                    onChanged: (v) => name = v.trim(),
                    validator: (_) => name.isEmpty ? 'Enter a name' : null,
                  ),
                  TextFormField(
                    decoration: InputDecoration(
                      labelText: 'Amount · ${widget.currency}',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => amount = v,
                    validator: (_) => cents(amount) == null
                        ? 'Enter a positive amount'
                        : null,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Income'),
                    value: income,
                    onChanged: (v) => update(() {
                      income = v;
                      cat = (v ? incomes : expenses).first;
                    }),
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey(income),
                    initialValue: cat,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final v in income ? incomes : expenses)
                        DropdownMenuItem(value: v, child: Text(v)),
                    ],
                    onChanged: (v) => cat = v!,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: cadence,
                    decoration: const InputDecoration(labelText: 'Repeat'),
                    items: [
                      for (final v in [
                        'Weekly',
                        'Monthly',
                        'Quarterly',
                        'Yearly',
                      ])
                        DropdownMenuItem(value: v, child: Text(v)),
                    ],
                    onChanged: (v) => cadence = v!,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('First due date'),
                    subtitle: Text(DateFormat.yMMMd().format(due)),
                    trailing: const Icon(Icons.calendar_month),
                    onTap: () async {
                      final v = await showDatePicker(
                        context: c,
                        initialDate: due,
                        firstDate: DateTime.now(),
                        lastDate: DateTime(2199, 12, 31),
                      );
                      if (v != null && c.mounted) update(() => due = v);
                    },
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: lead,
                    decoration: const InputDecoration(labelText: 'Remind me'),
                    items: [
                      for (final v in [1, 2, 3, 7])
                        DropdownMenuItem(
                          value: v,
                          child: Text(
                            v == 1 ? '1 day before' : '$v days before',
                          ),
                        ),
                    ],
                    onChanged: (v) => lead = v!,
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
                if (form.currentState!.validate()) Navigator.pop(c, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await refresh(
        () => widget.ledger.db.insert('bills', {
          'name': name,
          'amount': cents(amount)! * (income ? 1 : -1),
          'category': cat,
          'currency': widget.currency,
          'anchor': day(due),
          'cadence': cadence,
          'lead': lead,
        }),
      );
    }
  }

  Future<void> act(Bill b, String action) async {
    Entry? entry;
    if (action == 'Review') {
      final e = b.draft;
      entry = await Navigator.push<Entry>(
        context,
        MaterialPageRoute(
          builder: (_) => Editor(e, e.amount > 0, b.due, e.currency),
        ),
      );
      if (entry == null || !mounted) return;
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            action == 'Skip' ? 'Skip this occurrence?' : 'Stop this schedule?',
          ),
          content: const Text('Saved transactions stay unchanged.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await refresh(() async {
      if (action == 'Stop') {
        await widget.ledger.db.delete(
          'bills',
          where: 'id=?',
          whereArgs: [b.id],
        );
      } else {
        await widget.ledger.advance(b, entry);
      }
      return b.id;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Recurring bills'),
      actions: [
        IconButton(
          onPressed: () => refresh(),
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh bills',
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 100),
        children: [
          const Velvet(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Review the next entry before saving it. Posting or skipping prepares the next date. Allow notifications for advance reminders.',
              ),
            ),
          ),
          if (busy) const LinearProgressIndicator(),
          for (final b in bills ?? <Bill>[])
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.draft.note, style: display.copyWith(fontSize: 20)),
                    Text(
                      '${b.cadence} · ${b.draft.category} · ${widget.hidden ? "••••" : "${b.draft.currency} ${decimal(b.draft.amount)}"}',
                    ),
                    Text(
                      '${dueLabel(b.due)} · ${DateFormat.yMMMd().format(b.due)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: b.upcoming ? Colors.deepOrange : purple,
                      ),
                    ),
                    Text(
                      'Reminder · ${b.lead} day${b.lead == 1 ? "" : "s"} before',
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        FilledButton.tonal(
                          onPressed: busy ? null : () => act(b, 'Review'),
                          child: const Text('Review'),
                        ),
                        for (final a in ['Skip', 'Stop'])
                          TextButton(
                            onPressed: busy ? null : () => act(b, a),
                            child: Text(a),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: busy ? null : add,
      icon: const Icon(Icons.add),
      label: const Text('New schedule'),
    ),
  );
}
