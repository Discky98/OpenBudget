import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'csv.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'ledger.dart';
import 'editor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final ledger = await Ledger.open(databaseFactory, 'openbudget.db');
    runApp(BudgetApp(ledger));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Unable to open local storage. Restart to retry.'),
          ),
        ),
      ),
    );
  }
}

const purple = Color(0xff352982),
    gold = Color(0xffffcd46),
    ink = Color(0xff16123d);
const icons = [
  Icons.restaurant_rounded,
  Icons.directions_bus_rounded,
  Icons.home_rounded,
  Icons.shopping_bag_rounded,
  Icons.favorite_rounded,
  Icons.sports_esports_rounded,
  Icons.more_horiz,
];
const colors = [
  Color(0xffce580e),
  Color(0xff4862dc),
  Color(0xff9151be),
  Color(0xffbb4078),
  Color(0xff008467),
  Color(0xff536180),
  Color(0xff705c4f),
];

class BudgetApp extends StatefulWidget {
  final Ledger db;
  const BudgetApp(this.db, {super.key});
  @override
  State<BudgetApp> createState() => _BudgetState();
}

class _BudgetState extends State<BudgetApp> {
  final messenger = GlobalKey<ScaffoldMessengerState>();
  DateTime date = DateTime.now();
  int page = 0;
  List<Entry> all = [];
  Map<String, int> limits = {};
  Map<String, String> prefs = {};
  String query = '', filter = 'All';
  bool hasLimits = false, ready = false, hidden = false;
  String get code => prefs['currency'] ?? 'KES';
  String money(int n) => hidden
      ? '••••'
      : NumberFormat.currency(
          locale: 'en_US',
          symbol: '$code ',
          decimalDigits: 2,
        ).format(n / 100);
  String get month => period(date);
  Month get data => Month(all, month);
  void message(String s) => messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(s)));
  @override
  void initState() {
    super.initState();
    reload();
  }

  int generation = 0;
  Future<void> reload([Future<void> Function()? change]) async {
    try {
      await change?.call();
      final token = ++generation;
      final a = await widget.db.read(),
          l = await widget.db.limits(month),
          p = await widget.db.prefs();
      final anyLimits = (await widget.db.db.query(
        "limits",
        limit: 1,
      )).isNotEmpty;
      if (!mounted || token != generation) return;
      setState(() {
        hasLimits = anyLimits;
        all = a;
        limits = l;
        prefs = p;
        ready = true;
      });
    } catch (_) {
      message('Storage error. Check available space and try again.');
    }
  }

  void go(int i) => setState(() {
    page = i;
    query = '';
    filter = 'All';
  });
  Future<void> edit(BuildContext c, {Entry? entry, bool income = false}) async {
    final result = await Navigator.push<Entry>(
      c,
      MaterialPageRoute(builder: (_) => Editor(entry, income, date, code)),
    );
    if (result == null || !mounted) return;
    if (result.amount == 0) {
      await reload(() => widget.db.remove(result.id!));
      return;
    }
    date = DateTime.parse(result.date);
    await reload(() => widget.db.save(result));
    final cap = limits[result.category];
    if (cap != null && result.amount < 0) {
      final warning = data.warning(result.category, cap);
      if (warning != null) message('${result.category} · $warning');
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    scaffoldMessengerKey: messenger,
    debugShowCheckedModeBanner: false,
    title: 'OpenBudget',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: purple),
      scaffoldBackgroundColor: const Color(0xfff6f5f2),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
    ),
    home: Builder(
      builder: (c) => Scaffold(
        body: !ready
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: ListView(
                      key: ValueKey('$page$month'),
                      padding: EdgeInsets.zero,
                      children: [
                        if (page == 0)
                          hero(c)
                        else
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                              child: heading(
                                [
                                  'Overview',
                                  'Activity',
                                  'Budgets',
                                  'Reports',
                                  'Settings',
                                ][page],
                              ),
                            ),
                          ),
                        if (page != 4)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Previous month',
                                onPressed: () => move(-1),
                                icon: const Icon(Icons.chevron_left),
                              ),
                              TextButton(
                                onPressed: () {
                                  date = DateTime.now();
                                  reload();
                                },
                                child: Text(DateFormat.yMMMM().format(date)),
                              ),
                              IconButton(
                                tooltip: 'Next month',
                                onPressed: () => move(1),
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 90),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (page == 0)
                                for (final l in limits.entries)
                                  if (data.warning(l.key, l.value) != null)
                                    ListTile(
                                      onTap: () => go(2),
                                      leading: const Icon(
                                        Icons.notifications_active_outlined,
                                        color: Colors.deepOrange,
                                      ),
                                      title: Text(
                                        '${l.key} · ${data.warning(l.key, l.value)}',
                                      ),
                                    ),
                              if (page == 4) ...[
                                const SizedBox(height: 20),
                                DropdownButtonFormField<String>(
                                  initialValue: code,
                                  decoration: const InputDecoration(
                                    labelText: 'Currency',
                                  ),
                                  items: [
                                    for (final cur in [
                                      'KES',
                                      'USD',
                                      'EUR',
                                      'GBP',
                                      'UGX',
                                      'TZS',
                                      'ZAR',
                                      'INR',
                                      'CAD',
                                      'AUD',
                                    ])
                                      DropdownMenuItem(
                                        value: cur,
                                        child: Text(cur),
                                      ),
                                  ],
                                  onChanged: all.isEmpty && !hasLimits
                                      ? (v) => reload(
                                          () => widget.db.set('currency', v!),
                                        )
                                      : null,
                                ),
                                const Text(
                                  'Choose a currency before entering transactions or limits. No exchange conversion is performed.',
                                ),
                                SwitchListTile(
                                  title: const Text('Hide amounts'),
                                  value: hidden,
                                  onChanged: (v) => setState(() => hidden = v),
                                ),
                                const ListTile(
                                  leading: Icon(Icons.offline_pin_outlined),
                                  title: Text('Stored on this device'),
                                  subtitle: Text(
                                    'Works offline. No account or cloud sync. Exported CSV files include all amounts and notes, even when hidden.',
                                  ),
                                ),
                              ],
                              if (page == 3) ...report(c),
                              if (page == 2) ...[
                                const Text(
                                  'Tap a category to set its monthly limit. Alerts start at 80%.',
                                ),
                                for (final cat in expenses) budget(c, cat),
                              ],
                              if (page == 0) ...[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(child: heading('Recent activity')),
                                    TextButton(
                                      onPressed: () => go(1),
                                      child: const Text('View all'),
                                    ),
                                  ],
                                ),
                                ...transactions(c, data.rows.take(5)),
                              ],
                              if (page == 1) ...[
                                TextField(
                                  decoration: const InputDecoration(
                                    prefixIcon: Icon(Icons.search),
                                    hintText: 'Search notes or categories',
                                  ),
                                  onChanged: (v) => setState(
                                    () => query = v.toLowerCase().trim(),
                                  ),
                                ),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    for (final f in [
                                      'All',
                                      'Income',
                                      'Expenses',
                                    ])
                                      ChoiceChip(
                                        label: Text(f),
                                        selected: filter == f,
                                        onSelected: (_) =>
                                            setState(() => filter = f),
                                      ),
                                  ],
                                ),
                                ...transactions(
                                  c,
                                  data.rows.where(
                                    (e) =>
                                        (filter == 'All' ||
                                            (filter == 'Income') ==
                                                (e.amount > 0)) &&
                                        '${e.note} ${e.category}'
                                            .toLowerCase()
                                            .contains(query),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        floatingActionButton: page == 1
            ? FloatingActionButton(
                onPressed: () => edit(c),
                backgroundColor: gold,
                child: const Icon(Icons.add),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: go,
          indicatorColor: gold,
          backgroundColor: Colors.white,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              label: 'Activity',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              label: 'Budgets',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart),
              label: 'Reports',
            ),
            NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              label: 'Settings',
            ),
          ],
        ),
      ),
    ),
  );
  List<Widget> report(BuildContext c) {
    final m = data, total = m.spent();
    final last = Month(all, period(DateTime(date.year, date.month - 1)));
    final ranked = expenses.where((cat) => m.spent(cat) > 0).toList()
      ..sort((a, b) => m.spent(b).compareTo(m.spent(a)));
    return [
      Card(
        color: purple,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white),
            child: Column(
              children: [
                const Text('Net cash flow'),
                fit(money(m.net), 32),
                for (final item in [
                  ('Income', m.income),
                  ('Expenses', total),
                  ('Previous month spent', last.spent()),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        Text(item.$1),
                        const Spacer(),
                        Flexible(flex: 3, child: fit(money(item.$2), 16)),
                      ],
                    ),
                  ),
                if (!hidden && m.income > 0)
                  Text(
                    '\nSavings rate · ${(100 * m.net / m.income).toStringAsFixed(1)}%',
                  ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 20),
      heading('Spending by category'),
      if (m.rows.isNotEmpty)
        Builder(
          builder: (ctx) => OutlinedButton.icon(
            icon: const Icon(Icons.ios_share),
            label: const Text('Export month as CSV'),
            onPressed: () async {
              final box = ctx.findRenderObject() as RenderBox;
              try {
                await SharePlus.instance.share(
                  ShareParams(
                    files: [
                      XFile.fromData(
                        utf8.encode(csvFor(m, code)),
                        mimeType: 'text/csv',
                      ),
                    ],
                    fileNameOverrides: ['OpenBudget-$month.csv'],
                    sharePositionOrigin:
                        box.localToGlobal(Offset.zero) & box.size,
                  ),
                );
              } catch (_) {
                message('Could not open the share sheet.');
              }
            },
          ),
        ),
      if (total == 0) const Text('No expenses this month.'),
      for (final cat in ranked)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              Row(
                children: [
                  Text(cat),
                  const Spacer(),
                  Flexible(flex: 3, child: fit(money(m.spent(cat)), 16)),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: m.spent(cat) / total,
                color: colors[expenses.indexOf(cat)],
                minHeight: 10,
                borderRadius: BorderRadius.circular(12),
              ),
            ],
          ),
        ),
    ];
  }

  Widget budget(BuildContext c, String cat) {
    final cap = limits[cat], spent = data.spent(cat);
    final warning = cap == null ? null : data.warning(cat, cap);
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: Icon(
          icons[expenses.indexOf(cat)],
          color: colors[expenses.indexOf(cat)],
        ),
        title: Text(cat),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${money(spent)} / ${cap == null ? "No limit" : money(cap)}'),
            if (cap != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (spent / cap).clamp(0, 1),
                color: warning == null ? purple : Colors.deepOrange,
                minHeight: 7,
                borderRadius: BorderRadius.circular(8),
              ),
              Text(warning ?? '${money(cap - spent)} left'),
            ],
          ],
        ),
        trailing: const Icon(Icons.edit_outlined),
        onTap: () async {
          final key = GlobalKey<FormState>();
          String value = cap == null ? '' : decimal(cap);
          final target = month;
          final n = await showDialog<int>(
            context: c,
            builder: (ctx) => AlertDialog(
              title: Text('$cat limit'),
              content: Form(
                key: key,
                child: TextFormField(
                  initialValue: value,
                  decoration: InputDecoration(labelText: code),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (s) => value = s,
                  validator: (s) =>
                      cents(value) == null ? 'Enter a positive limit' : null,
                ),
              ),
              actions: [
                if (cap != null)
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, 0),
                    child: const Text('Remove'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (key.currentState!.validate()) {
                      Navigator.pop(ctx, cents(value));
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            ),
          );
          if (n != null) {
            await reload(() => widget.db.limit(target, cat, n == 0 ? null : n));
          }
        },
      ),
    );
  }

  void move(int by) {
    final next = DateTime(date.year, date.month + by);
    if (next.year < 1900 || next.year > 2200) return;
    date = next;
    reload();
  }

  Widget heading(String title) => Text(
    title,
    style: const TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 21,
      color: ink,
    ),
  );
  Widget fit(String s, double size) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      s,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w500),
    ),
  );
  Widget hero(BuildContext c) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff090723), Color(0xff211858), Color(0xff4939aa)],
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 22),
        child: IconTheme(
          data: const IconThemeData(color: Colors.white),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 14),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_rounded,
                      color: gold,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'OpenBudget',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Toggle amounts',
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Search',
                      onPressed: () => go(1),
                      icon: const Icon(Icons.search),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Total balance',
                  style: TextStyle(color: Colors.white70),
                ),
                fit(money(all.fold<int>(0, (s, e) => s + e.amount)), 44),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: gold,
                          foregroundColor: ink,
                        ),
                        onPressed: () => edit(c),
                        icon: const Icon(Icons.arrow_outward),
                        label: const Text('Expense'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withAlpha(35),
                        ),
                        onPressed: () => edit(c, income: true),
                        icon: const Icon(Icons.south_west),
                        label: const Text('Income'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(26),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      for (final item in [
                        ('Income', data.income),
                        ('Spent', data.spent()),
                      ])
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${DateFormat.MMM().format(date)} · ${item.$1}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                              fit(money(item.$2), 18),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  List<Widget> transactions(BuildContext c, Iterable<Entry> rows) => [
    if (rows.isEmpty)
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: Text('No matching transactions this month.')),
      ),
    for (final e in rows) tile(c, e),
  ];
  Widget tile(BuildContext c, Entry e) {
    final i = expenses.indexOf(e.category);
    final color = e.amount > 0 ? const Color(0xff007856) : colors[i];
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        onTap: () => edit(c, entry: e),
        leading: CircleAvatar(
          backgroundColor: color.withAlpha(26),
          foregroundColor: color,
          child: Icon(e.amount > 0 ? Icons.south_west : icons[i]),
        ),
        title: Text(
          e.note.isEmpty ? e.category : e.note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(DateFormat.MMMd().format(DateTime.parse(e.date))),
        trailing: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(c).width * .36,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(e.amount),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: e.amount > 0 ? color : ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
