import 'unusual.dart';
import 'receipt.dart';
import 'bills.dart';
import 'plans.dart';
import 'skeleton.dart';
import 'rates.dart';
import 'style.dart';
import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import 'csv.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'ledger.dart';
import 'editor.dart';

void main() => runApp(const Launch());

class Launch extends StatefulWidget {
  const Launch({super.key});
  @override
  State<Launch> createState() => _LaunchState();
}

class _LaunchState extends State<Launch> {
  late Future<Ledger> storage = open();
  Future<Ledger> open() => Ledger.open(databaseFactory, 'openbudget.db');
  @override
  Widget build(BuildContext context) => FutureBuilder<Ledger>(
    future: storage,
    builder: (_, snapshot) {
      if (snapshot.hasData) return BudgetApp(snapshot.requireData);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: budgetTheme,
        home: Scaffold(
          backgroundColor: const Color(0xff261b68),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: Image.asset(
                      'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
                      width: 96,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'OpenBudget',
                    style: display.copyWith(color: Colors.white, fontSize: 32),
                  ),
                  const SizedBox(height: 24),
                  if (snapshot.connectionState == ConnectionState.done) ...[
                    const Text(
                      'Unable to open local storage.',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: () => setState(() => storage = open()),
                      child: const Text('Retry'),
                    ),
                  ] else
                    const SizedBox(
                      width: 84,
                      child: LinearProgressIndicator(
                        color: gold,
                        backgroundColor: Colors.white24,
                        semanticsLabel: 'Opening local storage',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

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

  final scrolls = List.generate(5, (_) => ScrollController());
  int activityVisit = 0;
  final search = TextEditingController();
  final searchFocus = FocusNode();
  String get query => search.text.trim().toLowerCase();
  String filter = 'All', sort = 'Newest', category = 'All categories';
  bool get filtering =>
      page == 1 &&
      (query.isNotEmpty || filter != 'All' || category != 'All categories');
  void resetFilters() {
    activityVisit++;
    search.clear();
    filter = 'All';
    category = 'All categories';
    sort = 'Newest';
  }

  @override
  void dispose() {
    for (final scroll in scrolls) {
      scroll.dispose();
    }
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  List<Widget> activity(BuildContext c) {
    final rows = data.rows
        .where(
          (e) =>
              (filter == 'All' || (filter == 'Income') == (e.amount > 0)) &&
              (category == 'All categories' || category == e.category) &&
              '${e.note} ${e.category}'.toLowerCase().contains(query),
        )
        .toList();
    if (sort == 'Oldest') return activityList(c, rows.reversed.toList());
    if (sort == 'Largest' || sort == 'Smallest') {
      rows.sort((a, b) {
        final byAmount = a.amount.abs().compareTo(b.amount.abs());
        return byAmount == 0
            ? b.id!.compareTo(a.id!)
            : sort == 'Largest'
            ? -byAmount
            : byAmount;
      });
    }
    return activityList(c, rows);
  }

  List<Widget> activityList(BuildContext c, List<Entry> rows) => [
    TextField(
      controller: search,
      focusNode: searchFocus,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: 'Search notes or categories',
        suffixIcon: search.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () => setState(search.clear),
              ),
      ),
      onChanged: (_) => setState(() {}),
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 6,
      children: [
        for (final f in ['All', 'Income', 'Expenses'])
          ChoiceChip(
            label: Text(f),
            selected: filter == f,
            onSelected: (_) => setState(() {
              filter = f;
              category = 'All categories';
            }),
          ),
      ],
    ),
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        PopupMenuButton<String>(
          tooltip: 'Choose category',
          initialValue: category,
          onSelected: (v) => setState(() => category = v),
          itemBuilder: (_) => [
            for (final v in {
              'All categories',
              if (filter != 'Income') ...expenses,
              if (filter != 'Expenses') ...incomes,
            })
              PopupMenuItem(value: v, child: Text(v)),
          ],
          child: menuLabel(Icons.tune, category),
        ),
        PopupMenuButton<String>(
          tooltip: 'Sort activity',
          initialValue: sort,
          onSelected: (v) => setState(() => sort = v),
          itemBuilder: (_) => [
            for (final v in ['Newest', 'Oldest', 'Largest', 'Smallest'])
              PopupMenuItem(value: v, child: Text(v)),
          ],
          child: menuLabel(Icons.sort, sort),
        ),
      ],
    ),
    Row(
      children: [
        Expanded(
          child: Text(
            '${rows.length} ${rows.length == 1 ? "entry" : "entries"} · Net ${money(rows.fold<int>(0, (n, e) => n + e.amount))}',
            style: const TextStyle(color: muted, fontWeight: FontWeight.w600),
          ),
        ),
        if (filtering || sort != 'Newest')
          TextButton(
            onPressed: () => setState(resetFilters),
            child: const Text('Reset'),
          ),
      ],
    ),
    const SizedBox(height: 10),
    ...transactions(c, rows),
  ];
  Widget menuLabel(IconData icon, String title) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: purple, size: 19),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(color: purple, fontWeight: FontWeight.bold),
        ),
        const Icon(Icons.expand_more, size: 18, color: purple),
      ],
    ),
  );
  Map<int, Entry> originals = {};
  Map<String, (int, String)> caps = {};
  Rates rates = initialRates;
  bool updating = false;
  bool failed = false;
  bool ready = false;
  bool get hidden => prefs['hidden'] == 'true';
  Future<void> hideAmounts(bool value) =>
      reload(() => widget.db.set('hidden', value.toString()));
  String get code => prefs['currency'] ?? 'KES';
  String money(int n) => hidden
      ? '••••'
      : NumberFormat.currency(
          locale: 'en_US',
          symbol: '$code ',
          decimalDigits: n != 0 && n.abs() < 10000 ? 6 : 2,
        ).format(n / 1000000);
  String get month => period(date);
  Month get data => Month(all, month);
  void message(String s) => messenger.currentState
    ?..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(s)));
  @override
  void initState() {
    super.initState();
    reload().then((_) {
      if (mounted && widget.db.db.path != inMemoryDatabasePath) {
        refresh();
      }
    });
  }

  Future<void> refresh({bool manual = false}) async {
    if (updating) return;
    setState(() => updating = true);
    try {
      final next = await Rates.fetch();
      if (next.date.compareTo(rates.date) >= 0 && mounted) {
        await reload(() => widget.db.set('rates', next.encode()));
      }
      if (manual && mounted) message('Using rates from ${rates.date}');
    } catch (_) {
      if (manual && mounted) message('Offline. Using rates from ${rates.date}');
    } finally {
      if (mounted) setState(() => updating = false);
    }
  }

  Future<void> selectCurrency(BuildContext context) async {
    final chosen = await showSearch<String?>(
      context: context,
      delegate: CurrencySearch(code),
    );
    if (chosen == null || chosen == code || !mounted) return;
    await reload(() => widget.db.set('currency', chosen));
  }

  int dueCount = 0;
  Future<void> openBills(BuildContext c) async {
    await Navigator.push(
      c,
      MaterialPageRoute(builder: (_) => Bills(widget.db, code, hidden)),
    );
    if (mounted) await reload();
  }

  int generation = 0;
  Future<void> reload([Future<void> Function()? change]) async {
    try {
      await change?.call();
      final token = ++generation;
      final a = await widget.db.read(),
          l = await widget.db.originalLimits(month),
          p = await widget.db.prefs(),
          schedules = await widget.db.bills();
      final fx = Rates.cached(p['rates']);
      final target = p['currency'] ?? 'KES';
      if (!mounted || token != generation) return;
      setState(() {
        rates = fx;
        originals = {for (final e in a) e.id!: e};
        caps = l;
        all = [
          for (final e in a)
            Entry(
              fx.project(e.amount, e.currency, target),
              e.category,
              e.date,
              e.note,
              e.id,
              target,
            ),
        ];
        limits = {
          for (final item in l.entries)
            item.key: fx.project(item.value.$1, item.value.$2, target),
        };
        prefs = p;
        dueCount = schedules.where((b) => b.upcoming).length;
        ready = true;
      });
    } catch (_) {
      if (!mounted) return;
      if (!ready) {
        setState(() => failed = true);
        return;
      }
      message('Storage error. Check available space and try again.');
    }
  }

  void go(int i) => setState(() {
    if (page == i && scrolls[i].hasClients) {
      scrolls[i].jumpTo(0);
    }
    page = i;
    searchFocus.unfocus();
  });
  bool scanning = false;
  Future<void> scan(BuildContext c) async {
    if (scanning) return;
    setState(() => scanning = true);
    Receipt? receipt;
    try {
      receipt = await captureReceipt(c);
    } catch (_) {
      message(
        'Unable to read receipt. Check permissions or try a clearer photo.',
      );
    } finally {
      if (mounted) setState(() => scanning = false);
    }
    if (receipt != null && c.mounted) await edit(c, receipt: receipt);
  }

  Future<void> edit(
    BuildContext c, {
    Entry? entry,
    bool income = false,
    Receipt? receipt,
  }) async {
    final result = await Navigator.push<Entry>(
      c,
      MaterialPageRoute(
        builder: (_) => Editor(
          originals[entry?.id],
          income,
          date,
          originals[entry?.id]?.currency ?? code,
          receipt: receipt,
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (result.amount == 0) {
      final original = originals[result.id]!;
      await reload(() async {
        await widget.db.remove(result.id!);
        if (!mounted) return;
        messenger.currentState
          ?..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: const Text('Transaction deleted'),
              duration: const Duration(seconds: 7),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () {
                  reload(
                    () => widget.db.save(
                      Entry(
                        original.amount,
                        original.category,
                        original.date,
                        original.note,
                        null,
                        original.currency,
                        original.items,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
      });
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
    theme: budgetTheme,
    home: Builder(
      builder: (c) => PopScope(
        canPop: page == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) go(0);
        },
        child: Scaffold(
          body: !ready
              ? failed
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Could not load your budget.'),
                            FilledButton(
                              onPressed: () {
                                setState(() => failed = false);
                                reload();
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : const BudgetSkeleton()
              : SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: ListView(
                        key: PageStorageKey(
                          '$page/$month/${page == 1 ? activityVisit : 0}',
                        ),
                        controller: scrolls[page],
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.zero,
                        children: [
                          if (page == 0)
                            hero(c)
                          else
                            SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  24,
                                  20,
                                  0,
                                ),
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
                                Flexible(
                                  child: TextButton.icon(
                                    onPressed: () => pickMonth(c),
                                    icon: const Icon(
                                      Icons.expand_more,
                                      size: 18,
                                    ),
                                    iconAlignment: IconAlignment.end,
                                    label: Text(
                                      DateFormat.yMMMM().format(date),
                                    ),
                                  ),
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
                                  Card(
                                    child: ListTile(
                                      onTap: () => selectCurrency(c),
                                      leading: const Icon(
                                        Icons.currency_exchange,
                                      ),
                                      title: Text(
                                        '$code · ${currencies[code]}',
                                      ),
                                      subtitle: const Text(
                                        'Display and new entries',
                                      ),
                                      trailing: const Icon(Icons.chevron_right),
                                    ),
                                  ),
                                  ListTile(
                                    title: Text('Rates · ${rates.date}'),
                                    subtitle: const Text(
                                      'Estimates from Currency API. All months use the same rates. Edit records in their original currency.',
                                    ),
                                    trailing: updating
                                        ? const CircularProgressIndicator()
                                        : IconButton(
                                            tooltip: 'Refresh rates',
                                            onPressed: () =>
                                                refresh(manual: true),
                                            icon: const Icon(Icons.refresh),
                                          ),
                                  ),
                                  SwitchListTile(
                                    title: const Text('Hide amounts'),
                                    value: hidden,
                                    onChanged: (v) => hideAmounts(v),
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
                                  if (month != '1900-01')
                                    TextButton.icon(
                                      onPressed: () => copyLimits(c),
                                      icon: const Icon(
                                        Icons.content_copy_rounded,
                                      ),
                                      label: const Text(
                                        'Copy last month’s limits',
                                      ),
                                    ),
                                  for (final cat in expenses) budget(c, cat),
                                ],
                                if (page == 0) ...[
                                  if (month == period(DateTime.now()))
                                    for (final alert in unusualSpending(
                                      all,
                                      DateTime.now(),
                                    ))
                                      Card(
                                        child: ListTile(
                                          leading: const Icon(
                                            Icons.trending_up,
                                            color: purple,
                                          ),
                                          title: Text(
                                            '${alert.category} is up this week',
                                          ),
                                          subtitle: Text(
                                            '${money(alert.current)} so far vs ${money(alert.usual)} per active week over the last four weeks (includes ${alert.weeks} active weeks). Tap to review.',
                                          ),
                                          trailing: const Icon(
                                            Icons.chevron_right,
                                          ),
                                          onTap: () => showModalBottomSheet<void>(
                                            context: c,
                                            useSafeArea: true,
                                            showDragHandle: true,
                                            builder: (sheet) => SafeArea(
                                              child: ListView(
                                                shrinkWrap: true,
                                                padding: const EdgeInsets.all(
                                                  16,
                                                ),
                                                children: [
                                                  heading(
                                                    'Review ${alert.category}',
                                                  ),
                                                  const Text(
                                                    'This week since Monday · Tap a transaction to check or edit it.',
                                                  ),
                                                  for (final e in alert.entries)
                                                    tile(
                                                      c,
                                                      e,
                                                      closeSheet: true,
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: shortcut(
                                          Icons.document_scanner_outlined,
                                          scanning ? 'Reading...' : 'Scan',
                                          () => scan(c),
                                        ),
                                      ),
                                      Expanded(
                                        child: shortcut(
                                          Icons.event_repeat_outlined,
                                          dueCount == 0
                                              ? 'Bills'
                                              : 'Bills ($dueCount)',
                                          () => openBills(c),
                                        ),
                                      ),
                                      Expanded(
                                        child: shortcut(
                                          Icons.handshake_outlined,
                                          'Loans',
                                          () => Navigator.push(
                                            c,
                                            MaterialPageRoute(
                                              builder: (_) => PlanBook(
                                                widget.db,
                                                code,
                                                hidden,
                                                debt: true,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: shortcut(
                                          Icons.savings_outlined,
                                          'Goals',
                                          () => Navigator.push(
                                            c,
                                            MaterialPageRoute(
                                              builder: (_) => PlanBook(
                                                widget.db,
                                                code,
                                                hidden,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: heading('Recent activity'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          resetFilters();
                                          go(1);
                                        },
                                        child: const Text('View all'),
                                      ),
                                    ],
                                  ),
                                  ...transactions(c, data.rows.take(5)),
                                ],
                                if (page == 1) ...activity(c),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          floatingActionButton: ready && page == 1
              ? FloatingActionButton(
                  onPressed: () => edit(c),
                  backgroundColor: gold,
                  child: const Icon(Icons.add),
                )
              : null,
          bottomNavigationBar: !ready
              ? null
              : NavigationBar(
                  selectedIndex: page,
                  onDestinationSelected: go,
                  indicatorColor: gold,
                  backgroundColor: Colors.white,
                  destinations: const [
                    NavigationDestination(
                      selectedIcon: Icon(Icons.home_rounded),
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
                      icon: Icon(Icons.bar_chart_rounded),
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
    ),
  );
  List<Widget> report(BuildContext c) {
    final m = data, total = m.spent();
    final last = Month(all, period(DateTime(date.year, date.month - 1)));
    final ranked = expenses.where((cat) => m.spent(cat) > 0).toList()
      ..sort((a, b) => m.spent(b).compareTo(m.spent(a)));
    return [
      Velvet(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: DefaultTextStyle(
            style: const TextStyle(
              fontFamily: "DM Sans",
              color: Colors.white,
              fontSize: 15,
            ),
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
              if (hidden) {
                final proceed = await showDialog<bool>(
                  context: ctx,
                  builder: (dialog) => AlertDialog(
                    title: const Text('Export visible amounts?'),
                    content: const Text(
                      'The CSV includes amounts and notes even while amounts are hidden in OpenBudget.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialog),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialog, true),
                        child: const Text('Continue'),
                      ),
                    ],
                  ),
                );
                if (proceed != true || !ctx.mounted) return;
              }
              final box = ctx.findRenderObject() as RenderBox;
              try {
                await SharePlus.instance.share(
                  ShareParams(
                    files: [
                      XFile.fromData(
                        utf8.encode(csvFor(m, code, projected: true)),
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
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            resetFilters();
            filter = 'Expenses';
            category = cat;
            go(1);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(cat),
                    const Icon(Icons.chevron_right, size: 18, color: muted),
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
        ),
    ];
  }

  Future<void> copyLimits(BuildContext c) async {
    final from = DateTime(date.year, date.month - 1), target = month;
    final confirmed = await showDialog<bool>(
      context: c,
      builder: (dialog) => AlertDialog(
        title: Text('Copy limits from ${DateFormat.yMMMM().format(from)}?'),
        content: Text(
          'Fill missing limits for ${DateFormat.yMMMM().format(date)}. Existing limits stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Copy limits'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await reload(() async {
      final count = await widget.db.copyMissingLimits(period(from), target);
      if (mounted) {
        message(
          count == 0
              ? 'No new limits to copy.'
              : 'Copied $count ${count == 1 ? "limit" : "limits"}.',
        );
      }
    });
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
          final original = caps[cat];
          final unit = original?.$2 ?? code;
          String value = original == null ? '' : decimal(original.$1);
          final target = month;
          final n = await showDialog<int>(
            context: c,
            builder: (ctx) => AlertDialog(
              title: Text('$cat limit'),
              content: Form(
                key: key,
                child: TextFormField(
                  initialValue: value,
                  decoration: InputDecoration(labelText: unit),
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
            await reload(
              () => widget.db.limit(target, cat, n == 0 ? null : n, unit),
            );
          }
        },
      ),
    );
  }

  Future<void> pickMonth(BuildContext c) async {
    var year = date.year;
    final selected = await showModalBottomSheet<DateTime>(
      context: c,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Previous year',
                      onPressed: year > 1900
                          ? () => update(() => year--)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    DropdownButton<int>(
                      value: year,
                      menuMaxHeight: 320,
                      style: display.copyWith(fontSize: 22),
                      items: [
                        for (var y = 1900; y <= 2200; y++)
                          DropdownMenuItem(value: y, child: Text('$y')),
                      ],
                      onChanged: (y) => update(() => year = y!),
                    ),
                    IconButton(
                      tooltip: 'Next year',
                      onPressed: year < 2200
                          ? () => update(() => year++)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                for (var r = 0; r < 4; r++)
                  Row(
                    children: [
                      for (var i = r * 3 + 1; i <= r * 3 + 3; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    date.year == year && date.month == i
                                    ? gold
                                    : null,
                                foregroundColor: ink,
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () =>
                                  Navigator.pop(sheet, DateTime(year, i)),
                              child: Text(
                                DateFormat.MMM().format(DateTime(year, i)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                TextButton.icon(
                  onPressed: () => Navigator.pop(sheet, DateTime.now()),
                  icon: const Icon(Icons.today),
                  label: const Text('This month'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && selected != null) changeMonth(selected);
  }

  void changeMonth(DateTime next) {
    if (period(next) == month) return;
    setState(() {
      date = next;
      ready = false;
    });
    reload();
  }

  void move(int by) {
    final next = DateTime(date.year, date.month + by);
    if (next.year < 1900 || next.year > 2200) return;
    changeMonth(next);
  }

  Widget shortcut(IconData icon, String label, VoidCallback open) => TextButton(
    onPressed: open,
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
    ),
    child: Column(
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xffeae6ff),
          foregroundColor: purple,
          child: Icon(icon, size: 21),
        ),
        const SizedBox(height: 4),
        Text(label),
      ],
    ),
  );
  Widget heading(String title) => Text(
    title,
    style: display.copyWith(
      fontSize: page == 0 || title == 'Spending by category' ? 21 : 30,
    ),
  );
  Widget fit(String s, double size) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      s,
      style: TextStyle(
        fontFamily: 'Manrope',
        fontSize: size,
        fontWeight: FontWeight.w700,
        letterSpacing: -size * .035,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
  Widget hero(BuildContext c) => Velvet(
    header: true,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: gold,
                  radius: 18,
                  child: Icon(
                    Icons.account_balance_wallet_rounded,
                    color: ink,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'OpenBudget',
                      style: display.copyWith(
                        color: Colors.white,
                        fontSize: 20,
                      ),
                    ),
                  ),
                ),
                for (final privacy in [true, false])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withAlpha(23),
                        foregroundColor: Colors.white,
                      ),
                      tooltip: privacy ? 'Toggle amounts' : 'Search',
                      onPressed: privacy
                          ? () => hideAmounts(!hidden)
                          : () {
                              resetFilters();
                              go(1);
                              searchFocus.requestFocus();
                            },
                      icon: Icon(
                        privacy
                            ? (hidden
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined)
                            : Icons.search_rounded,
                        size: 21,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 29),
            const Text(
              'Total balance',
              style: TextStyle(
                color: Color(0xffdad5fd),
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            fit(money(all.fold<int>(0, (s, e) => s + e.amount)), 46),
            const SizedBox(height: 26),
            Row(
              children: [
                for (final income in [false, true]) ...[
                  if (income) const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: income
                            ? Colors.white.withAlpha(31)
                            : gold,
                        foregroundColor: income ? Colors.white : ink,
                      ),
                      onPressed: () => edit(c, income: income),
                      icon: Icon(
                        income
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                      ),
                      label: Text(income ? 'Income' : 'Expense'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(21),
                border: Border.all(color: Colors.white.withAlpha(33)),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  for (final incoming in [true, false]) ...[
                    if (!incoming)
                      Container(
                        width: 1,
                        height: 40,
                        color: Colors.white24,
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                incoming ? Icons.south_west : Icons.north_east,
                                size: 15,
                                color: incoming
                                    ? const Color(0xff82f2d2)
                                    : gold,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  '${DateFormat.MMM().format(date)} · ${incoming ? "Income" : "Spent"}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xffe4e0ff),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          fit(money(incoming ? data.income : data.spent()), 18),
                        ],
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
  );
  List<Widget> transactions(BuildContext c, Iterable<Entry> rows) => [
    if (rows.isEmpty)
      Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const CircleAvatar(
                radius: 25,
                backgroundColor: Color(0xfff0edff),
                child: Icon(Icons.receipt_long_rounded, color: purple),
              ),
              const SizedBox(height: 12),
              Text(
                !filtering ? 'No transactions yet' : 'No matches',
                style: display.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 5),
              Text(
                !filtering
                    ? 'Add an income or expense to get started.'
                    : 'Try another search or reset the filters.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: muted),
              ),
              if (!filtering)
                TextButton.icon(
                  onPressed: () => edit(c),
                  icon: const Icon(Icons.add),
                  label: const Text('Add transaction'),
                ),
            ],
          ),
        ),
      ),
    for (final e in rows) tile(c, e),
  ];
  Widget tile(BuildContext c, Entry e, {bool closeSheet = false}) {
    final i = expenses.indexOf(e.category);
    final color = e.amount > 0 ? const Color(0xff007856) : colors[i];
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        visualDensity: VisualDensity.comfortable,
        onTap: () {
          final navigator = Navigator.of(c);
          if (closeSheet) navigator.pop();
          edit(c, entry: e);
        },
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
        subtitle: Text(
          '${e.note.isEmpty ? "" : "${e.category} · "}${DateFormat.MMMd().format(DateTime.parse(e.date))}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(c).width * .36,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(e.amount),
              style: TextStyle(
                fontFamily: "Manrope",
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: e.amount > 0 ? color : ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CurrencySearch extends SearchDelegate<String?> {
  final String selected;
  CurrencySearch(this.selected) : super(searchFieldLabel: 'Currency or code');
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear)),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      BackButton(onPressed: () => close(context, null));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) => ListView(
    children: [
      for (final item in currencies.entries)
        if ('${item.key} ${item.value}'.toLowerCase().contains(
          query.trim().toLowerCase(),
        ))
          ListTile(
            title: Text(item.value),
            leading: Text(item.key),
            trailing: selected == item.key
                ? const Icon(Icons.check_circle, color: purple)
                : null,
            onTap: () => close(context, item.key),
          ),
    ],
  );
}
