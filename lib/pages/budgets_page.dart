import 'package:flutter/material.dart';

import '../data/finance_repository.dart';
import '../models/budget.dart';
import '../models/transaction.dart';
import '../theme/appearance.dart';
import '../utils/finance_utils.dart';

class BudgetsPage extends StatefulWidget {
  const BudgetsPage({required this.repository, super.key});

  final FinanceDataSource repository;

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  DateTime _period = DateTime(DateTime.now().year, DateTime.now().month);
  String? _errorMessage;

  List<Budget> _forPeriod(List<Budget> budgets) =>
      budgets
          .where(
            (budget) =>
                budget.month == _period.month && budget.year == _period.year,
          )
          .toList()
        ..sort((a, b) => a.category.compareTo(b.category));

  void _shiftMonth(int amount) {
    setState(() => _period = DateTime(_period.year, _period.month + amount));
  }

  Future<void> _editBudget({
    Budget? budget,
    required List<Budget> existing,
  }) async {
    final result = await showDialog<Budget>(
      context: context,
      builder: (context) => _BudgetEditor(budget: budget, period: _period),
    );
    if (result == null) return;

    final duplicate = existing.any(
      (item) => item.category == result.category && item.id != result.id,
    );
    if (duplicate) {
      setState(
        () => _errorMessage =
            'A ${result.category} budget already exists for this month.',
      );
      return;
    }

    try {
      await widget.repository.saveBudget(result);
      if (mounted) setState(() => _errorMessage = null);
      _notify(budget == null ? 'Budget created.' : 'Budget updated.');
    } catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage = 'Could not save budget. Check your connection and Firestore rules.',
        );
      }
    }
  }

  Future<void> _deleteBudget(Budget budget) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete budget?'),
        content: Text(
          'The ${budget.category} budget for ${_monthLabel(_period)} will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.repository.deleteBudget(budget.id);
      _notify('Budget deleted.');
    } catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage = 'Could not delete budget. Check your connection and Firestore rules.',
        );
      }
    }
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Budget>>(
      stream: widget.repository.watchBudgets(),
      builder: (context, budgetSnapshot) {
        if (budgetSnapshot.hasError) {
          return const _BudgetState(
            icon: Icons.cloud_off_outlined,
            title: 'Budgets unavailable',
            message: 'Check your connection and Firestore rules.',
          );
        }
        if (!budgetSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final budgets = _forPeriod(budgetSnapshot.data!);
        return StreamBuilder<List<FinancialTransaction>>(
          stream: widget.repository.watchTransactions(),
          builder: (context, transactionSnapshot) {
            if (transactionSnapshot.hasError) {
              return const _BudgetState(
                icon: Icons.cloud_off_outlined,
                title: 'Spending unavailable',
                message: 'Transactions could not be loaded to calculate budget progress.',
              );
            }
            if (!transactionSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final monthTransactions = transactionSnapshot.data!
                .where(
                  (item) => isInMonth(item.date, _period.month, _period.year),
                )
                .toList(growable: false);
            final spending = expenseByCategory(monthTransactions);
            final totalBudget = budgets.fold<double>(
              0,
              (sum, item) => sum + item.limit,
            );
            final totalSpent = budgets.fold<double>(
              0,
              (sum, item) => sum + (spending[item.category] ?? 0),
            );
            final remaining = totalBudget - totalSpent;

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Budgets',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      _monthLabel(_period),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _BudgetTotals(
                  total: totalBudget,
                  spent: totalSpent,
                  remaining: remaining,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Category limits',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => _editBudget(existing: budgets),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add budget'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (budgets.isEmpty)
                  _BudgetState(
                    icon: Icons.track_changes_outlined,
                    title: 'No budgets for ${_monthLabel(_period)}',
                    message: 'Create a category budget to track expense transactions against a monthly limit.',
                    action: FilledButton.icon(
                      onPressed: () => _editBudget(existing: budgets),
                      icon: const Icon(Icons.add),
                      label: const Text('Create your first budget'),
                    ),
                  )
                else
                  ...budgets.map((budget) {
                    final spent = spending[budget.category] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _BudgetCard(
                        budget: budget,
                        spent: spent,
                        onEdit: () =>
                            _editBudget(budget: budget, existing: budgets),
                        onDelete: () => _deleteBudget(budget),
                      ),
                    );
                  }),
              ],
            );
          },
        );
      },
    );
  }
}

String _monthLabel(DateTime date) =>
    '${const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][date.month - 1]} ${date.year}';

class _BudgetEditor extends StatefulWidget {
  const _BudgetEditor({required this.period, this.budget});

  final DateTime period;
  final Budget? budget;

  @override
  State<_BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends State<_BudgetEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;
  late String _category;

  @override
  void initState() {
    super.initState();
    _category = widget.budget?.category ?? expenseCategories.first;
    _limitController = TextEditingController(
      text: widget.budget == null
          ? ''
          : widget.budget!.limit.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      Budget(
        id: widget.budget?.id ?? '',
        category: _category,
        limit: double.parse(_limitController.text.trim()),
        month: widget.period.month,
        year: widget.period.year,
        createdAt: widget.budget?.createdAt,
        updatedAt: widget.budget?.updatedAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.budget == null ? 'Create monthly budget' : 'Edit budget',
    ),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
              items: expenseCategories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _limitController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Monthly limit',
                prefixText: r'$ ',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final limit = double.tryParse(value?.trim() ?? '');
                if (limit == null || limit <= 0 || !limit.isFinite) {
                  return 'Enter a limit greater than zero';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _monthLabel(widget.period),
                style: TextStyle(color: context.financeColors.mutedText),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save budget')),
    ],
  );
}

class _BudgetTotals extends StatelessWidget {
  const _BudgetTotals({
    required this.total,
    required this.spent,
    required this.remaining,
  });

  final double total;
  final double spent;
  final double remaining;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.financeColors.panel,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: context.financeColors.panelBorder),
    ),
    child: Wrap(
      spacing: 28,
      runSpacing: 14,
      children: [
        _TotalMetric(label: 'Allocated', amount: total),
        _TotalMetric(label: 'Spent', amount: spent),
        _TotalMetric(
          label: remaining < 0 ? 'Over budget' : 'Remaining',
          amount: remaining.abs(),
          alert: remaining < 0,
        ),
      ],
    ),
  );
}

class _TotalMetric extends StatelessWidget {
  const _TotalMetric({
    required this.label,
    required this.amount,
    this.alert = false,
  });
  final String label;
  final double amount;
  final bool alert;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label.toUpperCase(),
        style: TextStyle(
          color: context.financeColors.mutedText,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        usd(amount),
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: alert
              ? Theme.of(context).colorScheme.error
              : Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ],
  );
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.budget,
    required this.spent,
    required this.onEdit,
    required this.onDelete,
  });

  final Budget budget;
  final double spent;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ratio = budget.limit <= 0
        ? 0.0
        : (spent / budget.limit).clamp(0.0, 1.0);
    final over = spent > budget.limit;
    final near = spent >= budget.limit * 0.8;
    final color = over
        ? context.financeColors.negative
        : near
        ? context.financeColors.warning
        : context.financeColors.positive;
    final remaining = budget.limit - spent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.financeColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.financeColors.panelBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  budget.category,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit budget',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
              IconButton(
                tooltip: 'Delete budget',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, size: 19),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${usd(spent)} spent',
                style: TextStyle(color: context.financeColors.mutedText),
              ),
              Text(
                'of ${usd(budget.limit)}',
                style: TextStyle(color: context.financeColors.mutedText),
              ),
            ],
          ),
          const SizedBox(height: 11),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: context.financeColors.panelBorder,
              color: color,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            over
                ? 'Over by ${usd(remaining.abs())}'
                : near
                ? 'Approaching limit · ${usd(remaining)} left'
                : '${usd(remaining)} remaining',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetState extends StatelessWidget {
  const _BudgetState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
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
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}
