import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'ledger.dart';
import 'style.dart';

class Editor extends StatefulWidget {
  final Entry? entry;
  final bool income;
  final DateTime month;
  final String currency;
  const Editor(this.entry, this.income, this.month, this.currency, {super.key});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  bool copying = false;
  late final old = widget.entry;
  late bool income = old == null ? widget.income : old!.amount > 0;
  List<String> get categories => income ? incomes : expenses;
  late String category = old?.category ?? categories.first;
  late DateTime date = old != null
      ? DateTime.parse(old!.date)
      : period(widget.month) == period(DateTime.now())
      ? DateTime.now()
      : DateTime(widget.month.year, widget.month.month);
  late String amount = old == null ? '' : decimal(old!.amount.abs()),
      note = old?.note ?? '';
  final form = GlobalKey<FormState>();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        copying
            ? 'Repeat transaction'
            : old?.id == null
            ? 'New transaction'
            : 'Edit transaction',
      ),
      actions: [
        if (old?.id != null && !copying)
          IconButton(
            tooltip: 'Repeat transaction',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => setState(() {
              copying = true;
              date = DateTime.now();
            }),
          ),
        if (old?.id != null && !copying)
          IconButton(
            tooltip: 'Delete',
            onPressed: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Delete transaction?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (yes == true && context.mounted) {
                Navigator.pop(
                  context,
                  Entry(0, category, day(date), '', old!.id),
                );
              }
            },
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          if (copying)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                'Saving creates a new entry. The original stays unchanged.',
              ),
            ),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Expense')),
              ButtonSegment(value: true, label: Text('Income')),
            ],
            selected: {income},
            onSelectionChanged: (v) => setState(() {
              income = v.first;
              category = categories.first;
            }),
          ),
          const SizedBox(height: 24),
          TextFormField(
            initialValue: amount,
            style: display.copyWith(fontSize: 32),
            decoration: InputDecoration(
              labelText: 'Amount · ${widget.currency}',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (s) => amount = s,
            validator: (s) => cents(s ?? '') == null
                ? 'Enter a positive amount with up to two decimals'
                : null,
          ),
          const SizedBox(height: 20),
          Text('Category', style: display.copyWith(fontSize: 18)),
          Wrap(
            spacing: 8,
            children: [
              for (final cat in categories)
                ChoiceChip(
                  label: Text(cat),
                  selected: cat == category,
                  onSelected: (_) => setState(() => category = cat),
                ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today),
            title: Text(DateFormat.yMMMd().format(date)),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(1900),
                lastDate: DateTime(2200, 12, 31),
              );
              if (d != null && mounted) setState(() => date = d);
            },
          ),
          TextFormField(
            initialValue: note,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
            onChanged: (s) => note = s,
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(
                  context,
                  Entry(
                    cents(amount)! * (income ? 1 : -1),
                    category,
                    day(date),
                    note.trim(),
                    copying ? null : old?.id,
                    widget.currency,
                  ),
                );
              }
            },
            child: const Text('Save transaction'),
          ),
        ],
      ),
    ),
  );
}
