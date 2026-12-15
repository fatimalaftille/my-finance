import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/finance_repository.dart';
import '../firebase.dart';
import '../services/profile_image_service.dart';
import '../theme/appearance.dart';
import 'account_page.dart';
import 'analytics_page.dart';
import 'budgets_page.dart';
import 'dashboard_page.dart';
import '../widgets/profile_photo_editor.dart';
import 'transactions_page.dart';

class ExpenseAppShell extends StatefulWidget {
  const ExpenseAppShell({
    required this.user,
    required this.authService,
    required this.appearanceSettings,
    this.dataSource,
    this.profileImageService,
    super.key,
  });

  final User user;
  final AuthService authService;
  final AppearanceSettings appearanceSettings;
  final FinanceDataSource? dataSource;
  final ProfileImageService? profileImageService;

  @override
  State<ExpenseAppShell> createState() => _ExpenseAppShellState();
}

class _ExpenseAppShellState extends State<ExpenseAppShell> {
  late final FinanceDataSource _repository =
      widget.dataSource ?? FinanceRepository();
  late final ProfileImageService _profileImages =
      widget.profileImageService ?? FirebaseProfileImageService();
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
      profileImageService: _profileImages,
    ),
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
                  user: widget.user,
                  profileImageService: _profileImages,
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
        bottomNavigationBar: FinanceBottomNavigation(
          selectedIndex: _selectedIndex,
          user: widget.user,
          profileImageService: _profileImages,
          onSelect: _selectPage,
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

const _destinations = <_Destination>[
  _Destination(
    'Dashboard',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard,
  ),
  _Destination('Transactions', Icons.receipt_long_outlined, Icons.receipt_long),
  _Destination('Budgets', Icons.track_changes_outlined, Icons.track_changes),
  _Destination('Analytics', Icons.query_stats_outlined, Icons.query_stats),
  _Destination('Profile', Icons.person_outline, Icons.person),
];

class FinanceBottomNavigation extends StatelessWidget {
  const FinanceBottomNavigation({
    required this.selectedIndex,
    required this.user,
    required this.profileImageService,
    required this.onSelect,
    super.key,
  });

  final int selectedIndex;
  final User user;
  final ProfileImageService profileImageService;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Material(
    color: context.financeColors.navigation,
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 72,
        child: Row(
          children: List.generate(_destinations.length, (index) {
            final destination = _destinations[index];
            final selected = selectedIndex == index;
            final icon = index == 4
                ? ProfileAvatar(
                    userId: user.uid,
                    initials: _initial(user),
                    imageUrl: null,
                    service: profileImageService,
                    radius: 12,
                  )
                : Icon(
                    selected ? destination.selectedIcon : destination.icon,
                    size: 22,
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : context.financeColors.mutedText,
                  );
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                label: destination.label,
                child: InkWell(
                  onTap: () => onSelect(index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 5,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? context.financeColors.selectedNavigation
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: icon,
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            destination.label,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: selected
                                  ? Theme.of(context).colorScheme.onSurface
                                  : context.financeColors.mutedText,
                              fontSize: 10,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    ),
  );
}

class _DesktopNavigation extends StatelessWidget {
  const _DesktopNavigation({
    required this.selectedIndex,
    required this.user,
    required this.profileImageService,
    required this.onSelect,
    required this.onSignOut,
  });

  final int selectedIndex;
  final User user;
  final ProfileImageService profileImageService;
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
          ...List.generate(_destinations.length, (index) {
            final destination = _destinations[index];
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
            leading: ProfileAvatar(
              userId: user.uid,
              initials: _initial(user),
              imageUrl: null,
              service: profileImageService,
              radius: 17,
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
