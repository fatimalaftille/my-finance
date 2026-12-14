import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/finance_repository.dart';
import '../firebase.dart';
import '../theme/appearance.dart';
import 'account_page.dart';
import 'analytics_page.dart';
import 'budgets_page.dart';
import 'dashboard_page.dart';
import 'transactions_page.dart';

class ExpenseAppShell extends StatefulWidget {
  const ExpenseAppShell({
    required this.user,
    required this.authService,
    required this.appearanceSettings,
    this.dataSource,
    super.key,
  });

  final User user;
  final AuthService authService;
  final AppearanceSettings appearanceSettings;
  final FinanceDataSource? dataSource;

  @override
  State<ExpenseAppShell> createState() => _ExpenseAppShellState();
}

class _ExpenseAppShellState extends State<ExpenseAppShell> {
  late final FinanceDataSource _repository =
      widget.dataSource ?? FinanceRepository();
  int _selectedIndex = 0;

  late final List<Widget> _pages = [
    DashboardPage(
      repository: _repository,
      onOpenTransactions: () => _selectPage(1),
      onOpenBudgets: () => _selectPage(2),
    ),
    TransactionsPage(repository: _repository),
    BudgetsPage(repository: _repository),
    AnalyticsPage(repository: _repository),
    AccountPage(
      user: widget.user,
      authService: widget.authService,
      appearanceSettings: widget.appearanceSettings,
    ),
  ];

  static const _destinations = <_Destination>[
    _Destination(
      'Dashboard',
      Icons.space_dashboard_outlined,
      Icons.space_dashboard,
    ),
    _Destination(
      'Transactions',
      Icons.receipt_long_outlined,
      Icons.receipt_long,
    ),
    _Destination('Budgets', Icons.track_changes_outlined, Icons.track_changes),
    _Destination('Analytics', Icons.query_stats_outlined, Icons.query_stats),
    _Destination('Profile', Icons.person_outline, Icons.person),
  ];

  void _selectPage(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isDesktop = constraints.maxWidth >= 900;
      if (isDesktop) {
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                _DesktopNavigation(
                  selectedIndex: _selectedIndex,
                  destinations: _destinations,
                  user: widget.user,
                  onSelect: _selectPage,
                  onSignOut: widget.authService.signOut,
                ),
                VerticalDivider(
                  width: 1,
                  color: context.financeColors.panelBorder,
                ),
                Expanded(
                  child: IndexedStack(index: _selectedIndex, children: _pages),
                ),
              ],
            ),
          ),
        );
      }

      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _selectedIndex, children: _pages),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _selectPage,
          destinations: _destinations
              .map(
                (destination) => NavigationDestination(
                  icon: Icon(destination.icon),
                  selectedIcon: Icon(
                    destination.selectedIcon,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  label: destination.label,
                ),
              )
              .toList(),
        ),
      );
    },
  );
}

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({
    required this.selectedIndex,
    required this.destinations,
    required this.user,
    required this.onSelect,
    required this.onSignOut,
  });

  final int selectedIndex;
  final List<_Destination> destinations;
  final User user;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 248,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Brand(),
          const SizedBox(height: 34),
          Text(
            'WORKSPACE',
            style: TextStyle(
              color: context.financeColors.subtleText,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(destinations.length, (index) {
            final destination = destinations[index];
            final selected = selectedIndex == index;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: ListTile(
                selected: selected,
                selectedTileColor: context.financeColors.selectedNavigation,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                leading: Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : context.financeColors.mutedText,
                  size: 20,
                ),
                title: Text(
                  destination.label,
                  style: TextStyle(
                    color: selected
                        ? Theme.of(context).colorScheme.onSurface
                        : context.financeColors.mutedText,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                onTap: () => onSelect(index),
              ),
            );
          }),
          const Spacer(),
          const Divider(),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: CircleAvatar(
              radius: 17,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHigh,
              child: Text(
                _initial(user),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            title: Text(
              user.displayName?.trim().isNotEmpty == true
                  ? user.displayName!
                  : 'My account',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            subtitle: Text(
              user.email ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.financeColors.subtleText,
                fontSize: 11,
              ),
            ),
            trailing: IconButton(
              tooltip: 'Sign out',
              onPressed: onSignOut,
              icon: const Icon(Icons.logout, size: 18),
            ),
            onTap: () => onSelect(4),
          ),
        ],
      ),
    ),
  );
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.asset(
          'assets/images/my_finance_logo.png',
          width: 28,
          height: 28,
          fit: BoxFit.cover,
        ),
      ),
      const SizedBox(width: 10),
      Text(
        'My Finance',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

String _initial(User user) {
  final name = user.displayName?.trim() ?? '';
  return name.isNotEmpty
      ? name[0].toUpperCase()
      : (user.email?.isNotEmpty == true ? user.email![0].toUpperCase() : 'U');
}
