import 'package:flutter/material.dart';

import '../data/finance_repository.dart';
import '../models/transaction.dart';
import '../theme/appearance.dart';
import '../utils/finance_utils.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({required this.repository, super.key});

  final FinanceDataSource repository;

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final _searchController = TextEditingController();
  bool? _incomeFilter;
  String? _categoryFilter;
  DateTimeRange? _dateRange;
  bool _newestFirst = true;
  Object? _actionError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openEditor({FinancialTransaction? transaction}) async {
    final result = await showDialog<FinancialTransaction>(
      context: context,
      builder: (context) => _TransactionEditor(transaction: transaction),
    );
    if (result == null) return;
    try {
      await widget.repository.saveTransaction(result);
      if (mounted) {
        setState(() => _actionError = null);
        _showMessage(
          transaction == null ? 'Transaction saved.' : 'Transaction updated.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _actionError = error);
    }
  }

  Future<void> _delete(FinancialTransaction transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text('“${transaction.title}” will be permanently removed.'),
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
      await widget.repository.deleteTransaction(transaction.id);
      if (mounted) {
        Navigator.of(context).maybePop();
        _showMessage('Transaction deleted.');
      }
    } catch (error) {
      if (mounted) setState(() => _actionError = error);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5),
      initialDateRange: _dateRange,
      helpText: 'Filter transactions by date',
    );
    if (range != null) setState(() => _dateRange = range);
  }

  List<FinancialTransaction> _filtered(List<FinancialTransaction> source) {
    final query = _searchController.text.trim().toLowerCase();
    final results = source.where((transaction) {
      if (_incomeFilter != null && transaction.isIncome != _incomeFilter) {
        return false;
      }
      if (_categoryFilter != null && transaction.category != _categoryFilter) {
        return false;
      }
      if (_dateRange != null &&
          (transaction.date.isBefore(_dateRange!.start) ||
              transaction.date.isAfter(
                DateTime(
                  _dateRange!.end.year,
                  _dateRange!.end.month,
                  _dateRange!.end.day,
                  23,
                  59,
                  59,
                  999,
                ),
              ))) {
        return false;
      }
      if (query.isNotEmpty &&
          !transaction.title.toLowerCase().contains(query) &&
          !transaction.category.toLowerCase().contains(query) &&
          !transaction.note.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
    results.sort(
      (a, b) =>
          _newestFirst ? b.date.compareTo(a.date) : a.date.compareTo(b.date),
    );
    return results;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FinancialTransaction>>(
      stream: widget.repository.watchTransactions(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _TransactionsStatus(
            title: 'Transactions unavailable',
            message: 'Check your connection and Firestore rules, then retry.',
            icon: Icons.cloud_off_outlined,
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snapshot.data!;
        final filtered = _filtered(all);
        final content = all.isEmpty
            ? _TransactionsStatus(
                title: 'No transactions yet',
                message:
                    'Add income or expenses to start building your history.',
                icon: Icons.receipt_long_outlined,
                actionLabel: 'Add transaction',
                onAction: _openEditor,
              )
            : filtered.isEmpty
            ? _TransactionsStatus(
                title: 'No matching transactions',
                message: 'Try adjusting your search or filters.',
                icon: Icons.filter_alt_off_outlined,
                actionLabel: 'Clear filters',
                onAction: () => setState(() {
                  _searchController.clear();
                  _incomeFilter = null;
                  _categoryFilter = null;
                  _dateRange = null;
                }),
              )
            : Column(
                children: filtered
                    .map(
                      (transaction) => _TransactionRow(
                        transaction: transaction,
                        onTap: () => _showDetails(transaction),
                        onEdit: () => _openEditor(transaction: transaction),
                        onDelete: () => _delete(transaction),
                      ),
                    )
                    .toList(),
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Transactions',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add, size: 19),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search title, category or note',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                children: [
                  _FilterChip(
                    label: _incomeFilter == null
                        ? 'All types'
                        : _incomeFilter!
                        ? 'Income'
                        : 'Expenses',
                    icon: Icons.swap_vert,
                    selected: _incomeFilter != null,
                    onTap: _showTypeFilter,
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: _categoryFilter ?? 'Category',
                    icon: Icons.category_outlined,
                    selected: _categoryFilter != null,
                    onTap: _showCategoryFilter,
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: _dateRange == null
                        ? 'Date range'
                        : '${shortDate(_dateRange!.start)} – ${shortDate(_dateRange!.end)}',
                    icon: Icons.date_range_outlined,
                    selected: _dateRange != null,
                    onTap: _selectDateRange,
                  ),
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: _newestFirst ? 'Newest' : 'Oldest',
                    icon: Icons.sort,
                    selected: false,
                    onTap: () => setState(() => _newestFirst = !_newestFirst),
                  ),
                ],
              ),
            ),
            if (_actionError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  'Could not save this change. Check your connection and rules.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  if (all.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        '${filtered.length} of ${all.length} transactions',
                        style: TextStyle(
                          color: context.financeColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  content,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showTypeFilter() async {
    final selected = await showModalBottomSheet<bool?>(
      context: context,
      showDragHandle: true,
      builder: (context) => _ChoiceSheet<bool?>(
        title: 'Transaction type',
        selected: _incomeFilter,
        options: const [
          _ChoiceOption(value: null, label: 'All types', icon: Icons.swap_vert),
          _ChoiceOption(value: true, label: 'Income', icon: Icons.south_west),
          _ChoiceOption(
            value: false,
            label: 'Expenses',
            icon: Icons.north_east,
          ),
        ],
      ),
    );
    if (selected != null || _incomeFilter != null) {
      setState(() => _incomeFilter = selected);
    }
  }

  Future<void> _showCategoryFilter() async {
    final selected = await showModalBottomSheet<String?>(
      context: context,
      showDragHandle: true,
      builder: (context) => _ChoiceSheet<String?>(
        title: 'Category',
        selected: _categoryFilter,
        options: [
          const _ChoiceOption(
            value: null,
            label: 'All categories',
            icon: Icons.category_outlined,
          ),
          ...transactionCategories.map(
            (category) => _ChoiceOption(
              value: category,
              label: category,
              icon: _categoryIcon(category),
            ),
          ),
        ],
      ),
    );
    if (selected != null || _categoryFilter != null) {
      setState(() => _categoryFilter = selected);
    }
  }

  Future<void> _showDetails(FinancialTransaction transaction) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              transaction.title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              '${transaction.isIncome ? '+' : '-'}${usd(transaction.amount)}',
              style: TextStyle(
                color: transaction.isIncome
                    ? context.financeColors.positive
                    : context.financeColors.negative,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Divider(height: 28),
            _DetailLine(
              label: 'Type',
              value: transaction.isIncome ? 'Income' : 'Expense',
            ),
            _DetailLine(label: 'Category', value: transaction.category),
            _DetailLine(label: 'Date', value: fullDate(transaction.date)),
            if (transaction.note.isNotEmpty)
              _DetailLine(label: 'Note', value: transaction.note),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _openEditor(transaction: transaction);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _delete(transaction),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

IconData _categoryIcon(String category) => switch (category) {
  'Food' => Icons.restaurant_outlined,
  'Transport' => Icons.directions_transit_outlined,
  'Housing' => Icons.home_outlined,
  'Utilities' => Icons.bolt_outlined,
  'Health' => Icons.favorite_border,
  'Shopping' => Icons.shopping_bag_outlined,
  'Entertainment' => Icons.movie_outlined,
  'Salary' || 'Freelance' => Icons.work_outline,
  _ => Icons.category_outlined,
};

class _TransactionEditor extends StatefulWidget {
  const _TransactionEditor({this.transaction});

  final FinancialTransaction? transaction;

  @override
  State<_TransactionEditor> createState() => _TransactionEditorState();
}

class _TransactionEditorState extends State<_TransactionEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late bool _isIncome;
  late String _category;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final item = widget.transaction;
    _titleController = TextEditingController(text: item?.title ?? '');
    _amountController = TextEditingController(
      text: item == null ? '' : item.amount.toStringAsFixed(2),
    );
    _noteController = TextEditingController(text: item?.note ?? '');
    _isIncome = item?.isIncome ?? false;
    _category = item?.category ?? transactionCategories.first;
    _date = item?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final item = widget.transaction;
    Navigator.pop(
      context,
      FinancialTransaction(
        id: item?.id ?? '',
        amount: double.parse(_amountController.text.trim()),
        isIncome: _isIncome,
        category: _category,
        title: _titleController.text.trim(),
        date: _date,
        createdAt: item?.createdAt,
        updatedAt: item?.updatedAt,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Dialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 760),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            22,
            22,
            keyboardBottom > 0 ? 14 : 22,
          ),
          child: Form(
            key: _formKey,
            child: ListView(
              shrinkWrap: true,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.transaction == null
                            ? 'Add transaction'
                            : 'Edit transaction',
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      label: Text('Expense'),
                      icon: Icon(Icons.north_east),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Income'),
                      icon: Icon(Icons.south_west),
                    ),
                  ],
                  selected: {_isIncome},
                  onSelectionChanged: (value) => setState(() {
                    _isIncome = value.first;
                    final allowedCategories = _isIncome
                        ? incomeCategories
                        : expenseCategories;
                    if (!allowedCategories.contains(_category)) {
                      _category = allowedCategories.first;
                    }
                  }),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount in USD',
                    prefixText: r'$ ',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final amount = double.tryParse(value?.trim() ?? '');
                    if (amount == null || amount <= 0 || !amount.isFinite) {
                      return 'Enter a valid amount greater than zero';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a description'
                      : null,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: (_isIncome ? incomeCategories : expenseCategories)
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
                OutlinedButton.icon(
                  onPressed: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(DateTime.now().year + 5),
                    );
                    if (selected != null) setState(() => _date = selected);
                  },
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(fullDate(_date)),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _noteController,
                  maxLines: 3,
                  minLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _save,
                  child: Text(
                    widget.transaction == null
                        ? 'Save transaction'
                        : 'Save changes',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.transaction,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final FinancialTransaction transaction;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = transaction.isIncome
        ? context.financeColors.positive
        : context.financeColors.negative;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: context.financeColors.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: context.financeColors.panelBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(
              transaction.isIncome ? Icons.south_west : Icons.north_east,
              color: color,
              size: 19,
            ),
          ),
          title: Text(
            transaction.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${transaction.category} · ${fullDate(transaction.date)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${transaction.isIncome ? '+' : '-'}${usd(transaction.amount)}',
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
              PopupMenuButton<String>(
                tooltip: 'Transaction actions',
                onSelected: (action) =>
                    action == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Edit'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text('Delete'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: Icon(
      icon,
      size: 16,
      color: selected
          ? Theme.of(context).colorScheme.primary
          : context.financeColors.mutedText,
    ),
    label: Text(label),
    onPressed: onTap,
    side: BorderSide(
      color: selected
          ? Theme.of(context).colorScheme.primary
          : context.financeColors.panelBorder,
    ),
    backgroundColor: context.financeColors.panel,
  );
}

class _ChoiceOption<T> {
  const _ChoiceOption({
    required this.value,
    required this.label,
    required this.icon,
  });
  final T value;
  final String label;
  final IconData icon;
}

class _ChoiceSheet<T> extends StatelessWidget {
  const _ChoiceSheet({
    required this.title,
    required this.selected,
    required this.options,
  });

  final String title;
  final T selected;
  final List<_ChoiceOption<T>> options;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          ...options.map(
            (option) => ListTile(
              leading: Icon(option.icon),
              title: Text(option.label),
              trailing: option.value == selected
                  ? Icon(
                      Icons.check,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : null,
              onTap: () => Navigator.pop(context, option.value),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: TextStyle(color: context.financeColors.mutedText),
          ),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _TransactionsStatus extends StatelessWidget {
  const _TransactionsStatus({
    required this.title,
    required this.message,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 38),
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
          if (actionLabel != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}
