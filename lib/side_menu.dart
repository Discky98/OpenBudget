import 'package:flutter/material.dart';
import 'style.dart';

const mainTabs = [
  ('Home', Icons.home_outlined),
  ('Activity', Icons.receipt_long_outlined),
  ('Budgets', Icons.pie_chart_outline),
  ('Reports', Icons.bar_chart_rounded),
  ('Settings', Icons.settings_outlined),
];

enum BudgetTool {
  scan('Scan receipt', 'Scan', Icons.document_scanner_outlined),
  bills('Recurring bills', 'Bills', Icons.event_repeat_outlined),
  loans('Debts & loans', 'Loans', Icons.handshake_outlined),
  goals('Savings goals', 'Goals', Icons.savings_outlined);

  const BudgetTool(this.title, this.shortTitle, this.icon);
  final String title, shortTitle;
  final IconData icon;
}

class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.page,
    required this.dueCount,
    required this.selectTab,
    required this.openTool,
  });
  final int page, dueCount;
  final ValueChanged<int> selectTab;
  final ValueChanged<BudgetTool> openTool;

  @override
  Widget build(BuildContext context) {
    void close() => Scaffold.of(context).closeDrawer();
    Widget tab(int i) => ListTile(
      selected: i == page,
      selectedTileColor: const Color(0xffefecff),
      selectedColor: purple,
      shape: const StadiumBorder(),
      leading: Icon(mainTabs[i].$2),
      title: Text(mainTabs[i].$1),
      trailing: i == page ? const Icon(Icons.check_rounded, size: 20) : null,
      onTap: () {
        close();
        if (i != page) selectTab(i);
      },
    );
    return Drawer(
      backgroundColor: Colors.white,
      child: Column(
        children: [
          Velvet(
            header: true,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 12, 20),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: gold,
                      foregroundColor: ink,
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'OpenBudget',
                          style: display.copyWith(
                            color: Colors.white,
                            fontSize: 21,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close menu',
                      color: Colors.white,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: close,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                children: [
                  for (var i = 0; i < 4; i++) tab(i),
                  const Divider(indent: 16, endIndent: 16),
                  Semantics(
                    header: true,
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: Text(
                        'Planning & tools',
                        style: TextStyle(
                          color: muted,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  for (final tool in [
                    BudgetTool.goals,
                    BudgetTool.bills,
                    BudgetTool.loans,
                    BudgetTool.scan,
                  ])
                    ListTile(
                      leading: Icon(tool.icon, color: purple),
                      title: Text(tool.title),
                      trailing: tool == BudgetTool.bills && dueCount > 0
                          ? Semantics(
                              label: '$dueCount upcoming or overdue',
                              excludeSemantics: true,
                              child: Badge.count(
                                count: dueCount,
                                backgroundColor: gold,
                                textColor: ink,
                              ),
                            )
                          : const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: muted,
                            ),
                      onTap: () {
                        close();
                        openTool(tool);
                      },
                    ),
                  const Divider(indent: 16, endIndent: 16),
                  tab(4),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
