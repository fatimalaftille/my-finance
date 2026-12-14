import 'package:flutter/material.dart';

import '../data/finance_repository.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../theme/appearance.dart';
import '../utils/finance_utils.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    required this.repository,
    required this.onOpenTransactions,
    required this.onOpenBudgets,
    super.key,
  });

  final FinanceDataSource repository;
  final VoidCallback onOpenTransactions;
  final VoidCallback onOpenBudgets;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month);
    final nextMonth = DateTime(now.year, now.month + 1);
    final monthLabel = '${_monthName(now.month)} ${now.year}';

    return StreamBuilder<List<FinancialTransaction>>(
      stream: repository.watchTransactions(),
      builder: (context, transactionSnapshot) {
        if (transactionSnapshot.hasError) {
          return _DashboardMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load your activity',
            message: 'Check your connection and Firestore access, then retry.',
            onRetry: () {},
          );
        }
        if (!transactionSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final transactions = transactionSnapshot.data!;
        final allTotals = FinanceTotals.fromTransactions(transactions);
        final monthTransactions = transactions
            .where(
              (transaction) => isInMonth(transaction.date, now.month, now.year),
            )
            .toList(growable: false);
        final monthTotals = FinanceTotals.fromTransactions(
          transactions,
          from: monthStart,
          through: nextMonth.subtract(const Duration(microseconds: 1)),
        );
        final categories = expenseByCategory(
          monthTransactions,
          from: monthStart,
          through: nextMonth.subtract(const Duration(microseconds: 1)),
        );
        final topCategories = categories.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        return StreamBuilder<List<Budget>>(
          stream: repository.watchBudgets(),
          builder: (context, budgetSnapshot) {
            if (budgetSnapshot.hasError) {
              return _DashboardMessage(
                icon: Icons.cloud_off_outlined,
                title: 'Could not load budgets',
                message: 'Check your Firestore rules and try again.',
                onRetry: () {},
              );
            }
            if (!budgetSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final budgets = budgetSnapshot.data!
                .where(
                  (budget) =>
                      budget.month == now.month && budget.year == now.year,
                )
                .take(3)
                .toList(growable: false);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                _PageHeading(
                  eyebrow: 'OVERVIEW',
                  title: 'Good to see you',
                  trailing: Text(
                    monthLabel,
                    style: TextStyle(color: context.financeColors.mutedText),
                  ),
                ),
                const SizedBox(height: 22),
                _BalancePanel(
                  balance: allTotals.balance,
                  income: monthTotals.income,
                  expenses: monthTotals.expenses,
                ),
                const SizedBox(height: 22),
                _SectionHeading(
                  title: 'Spending summary',
                  trailing: monthLabel,
                ),
                const SizedBox(height: 12),
                if (topCategories.isEmpty)
                  const _EmptyPanel(
                    icon: Icons.pie_chart_outline,
                    title: 'No expenses this month',
                    message:
                        'Expense transactions will appear in this summary.',
                  )
                else
                  _CategorySummary(entries: topCategories.take(4).toList()),
                const SizedBox(height: 24),
                _SectionHeading(
                  title: 'Budget check-in',
                  actionLabel: 'All budgets',
                  onAction: onOpenBudgets,
                ),
                const SizedBox(height: 12),
                if (budgets.isEmpty)
                  _EmptyActionPanel(
                    icon: Icons.track_changes_outlined,
                    title: 'No monthly budgets yet',
                    message: 'Set category limits to keep spending on course.',
                    buttonLabel: 'Create a budget',
                    onPressed: onOpenBudgets,
                  )
                else
                  ...budgets.map((budget) {
                    final spent = categories[budget.category] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _BudgetProgressTile(budget: budget, spent: spent),
                    );
                  }),
                const SizedBox(height: 14),
                _SectionHeading(
                  title: 'Recent transactions',
                  actionLabel: 'View all',
                  onAction: onOpenTransactions,
                ),
                const SizedBox(height: 12),
                if (transactions.isEmpty)
                  _EmptyActionPanel(
                    icon: Icons.receipt_long_outlined,
                    title: 'Nothing recorded yet',
                    message: 'Add your first income or expense to get started.',
                    buttonLabel: 'Add transaction',
                    onPressed: onOpenTransactions,
                  )
                else
                  ...transactions
                      .take(5)
                      .map(
                        (transaction) =>
                            _TransactionTile(transaction: transaction),
                      ),
              ],
            );
          },
        );
      },
    );
  }
}

String _monthName(int month) => const [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
][month - 1];

class _PageHeading extends StatelessWidget {
  const _PageHeading({
    required this.eyebrow,
    required this.title,
    this.trailing,
  });

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _BalancePanel extends StatelessWidget {
  const _BalancePanel({
    required this.balance,
    required this.income,
    required this.expenses,
  });

  final double balance;
  final double income;
  final double expenses;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.financeColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.financeColors.panelBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOTAL BALANCE',
            style: TextStyle(
              color: context.financeColors.mutedText,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            usd(balance),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 36,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 22),
          const Divider(height: 1),
          const SizedBox(height: 18),
          Wrap(
            spacing: 34,
            runSpacing: 14,
            children: [
              _MoneyMetric(
                label: 'Income this month',
                amount: income,
                positive: true,
              ),
              _MoneyMetric(
                label: 'Expenses this month',
                amount: expenses,
                positive: false,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoneyMetric extends StatelessWidget {
  const _MoneyMetric({
    required this.label,
    required this.amount,
    required this.positive,
  });

  final String label;
  final double amount;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          positive ? Icons.south_west : Icons.north_east,
          color: positive
              ? context.financeColors.positive
              : context.financeColors.negative,
          size: 18,
        ),
        const SizedBox(width: 9),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: context.financeColors.mutedText,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              usd(amount),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    this.trailing,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? trailing;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: TextStyle(
              color: context.financeColors.mutedText,
              fontSize: 12,
            ),
          ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _CategorySummary extends StatelessWidget {
  const _CategorySummary({required this.entries});

  final List<MapEntry<String, double>> entries;

  @override
  Widget build(BuildContext context) {
    final total = entries.fold<double>(0, (sum, entry) => sum + entry.value);
    return _Panel(
      child: Column(
        children: entries.map((entry) {
          final ratio = total == 0 ? 0.0 : entry.value / total;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(entry.key, overflow: TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      backgroundColor: context.financeColors.panelBorder,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 88,
                  child: Text(
                    usd(entry.value),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _BudgetProgressTile extends StatelessWidget {
  const _BudgetProgressTile({required this.budget, required this.spent});

  final Budget budget;
  final double spent;

  @override
  Widget build(BuildContext context) {
    final progress = budget.limit <= 0
        ? 0.0
        : (spent / budget.limit).clamp(0.0, 1.0);
    final breached = spent >= budget.limit;
    final nearLimit = spent >= budget.limit * 0.8;
    final color = breached
        ? context.financeColors.negative
        : nearLimit
        ? context.financeColors.warning
        : context.financeColors.positive;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  budget.category,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${usd(spent)} / ${usd(budget.limit)}',
                style: TextStyle(
                  fontSize: 12,
                  color: context.financeColors.mutedText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: context.financeColors.panelBorder,
              color: color,
            ),
          ),
          if (nearLimit) ...[
            const SizedBox(height: 8),
            Text(
              breached
                  ? 'Over budget by ${usd(spent - budget.limit)}'
                  : 'Approaching budget limit',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final FinancialTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final color = transaction.isIncome
        ? context.financeColors.positive
        : context.financeColors.negative;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: context.financeColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.financeColors.panelBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              transaction.isIncome ? Icons.south_west : Icons.north_east,
              size: 19,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  '${transaction.category} · ${shortDate(transaction.date)}',
                  style: TextStyle(
                    color: context.financeColors.mutedText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${transaction.isIncome ? '+' : '-'}${usd(transaction.amount)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.financeColors.panel,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: context.financeColors.panelBorder),
    ),
    child: child,
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                message,
                style: TextStyle(
                  color: context.financeColors.mutedText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _EmptyActionPanel extends StatelessWidget {
  const _EmptyActionPanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String message;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _EmptyPanel(icon: icon, title: title, message: message),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.add, size: 18),
            label: Text(buttonLabel),
          ),
        ),
      ],
    ),
  );
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.error, size: 36),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.financeColors.mutedText),
          ),
        ],
      ),
    ),
  );
}
