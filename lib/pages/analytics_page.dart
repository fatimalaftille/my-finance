import 'package:flutter/material.dart';

import '../data/finance_repository.dart';
import '../models/transaction.dart';
import '../theme/appearance.dart';
import '../utils/finance_utils.dart';

enum _ReportMode { monthly, yearly, custom }

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({required this.repository, super.key});

  final FinanceDataSource repository;

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  _ReportMode _mode = _ReportMode.monthly;
  DateTime _period = DateTime(DateTime.now().year, DateTime.now().month);
  DateTimeRange? _customRange;

  DateTime get _from => switch (_mode) {
    _ReportMode.monthly => DateTime(_period.year, _period.month),
    _ReportMode.yearly => DateTime(_period.year),
    _ReportMode.custom =>
      _customRange?.start ?? DateTime(_period.year, _period.month),
  };

  DateTime get _through => switch (_mode) {
    _ReportMode.monthly => DateTime(
      _period.year,
      _period.month + 1,
    ).subtract(const Duration(microseconds: 1)),
    _ReportMode.yearly => DateTime(
      _period.year + 1,
    ).subtract(const Duration(microseconds: 1)),
    _ReportMode.custom =>
      _customRange == null
          ? DateTime(
              _period.year,
              _period.month + 1,
            ).subtract(const Duration(microseconds: 1))
          : DateTime(
              _customRange!.end.year,
              _customRange!.end.month,
              _customRange!.end.day,
              23,
              59,
              59,
              999,
            ),
  };

  void _movePeriod(int delta) {
    setState(() {
      _period = _mode == _ReportMode.yearly
          ? DateTime(_period.year + delta, _period.month)
          : DateTime(_period.year, _period.month + delta);
    });
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5),
      initialDateRange: _customRange,
      helpText: 'Choose report dates',
    );
    if (range != null) setState(() => _customRange = range);
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<List<FinancialTransaction>>(
    stream: widget.repository.watchTransactions(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const _AnalyticsStatus(
          icon: Icons.cloud_off_outlined,
          title: 'Reports unavailable',
          message:
              'Check your connection and Firestore access, then try again.',
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final transactions = snapshot.data!
          .where(
            (item) =>
                !item.date.isBefore(_from) && !item.date.isAfter(_through),
          )
          .toList(growable: false);
      final totals = FinanceTotals.fromTransactions(transactions);
      final categoryTotals = expenseByCategory(transactions).entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final grouped = _groupedTotals(transactions);
      final peak = grouped.fold<double>(
        0,
        (max, item) => item.income > item.expenses
            ? (item.income > max ? item.income : max)
            : (item.expenses > max ? item.expenses : max),
      );

      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'Analytics',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          SegmentedButton<_ReportMode>(
            segments: const [
              ButtonSegment(value: _ReportMode.monthly, label: Text('Monthly')),
              ButtonSegment(value: _ReportMode.yearly, label: Text('Yearly')),
              ButtonSegment(value: _ReportMode.custom, label: Text('Custom')),
            ],
            selected: {_mode},
            onSelectionChanged: (selected) {
              setState(() => _mode = selected.first);
              if (selected.first == _ReportMode.custom) _pickRange();
            },
          ),
          const SizedBox(height: 12),
          if (_mode == _ReportMode.custom)
            OutlinedButton.icon(
              onPressed: _pickRange,
              icon: const Icon(Icons.date_range_outlined),
              label: Text(
                _customRange == null
                    ? 'Choose date range'
                    : '${fullDate(_customRange!.start)} – ${fullDate(_customRange!.end)}',
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Previous period',
                  onPressed: () => _movePeriod(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  _periodLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  tooltip: 'Next period',
                  onPressed: () => _movePeriod(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          const SizedBox(height: 16),
          _SummaryGrid(totals: totals),
          const SizedBox(height: 24),
          const _PanelHeading(title: 'Income vs expenses'),
          const SizedBox(height: 10),
          if (transactions.isEmpty)
            const _AnalyticsEmpty(
              message: 'No transactions in this reporting period.',
            )
          else
            _ComparisonChart(groups: grouped, peak: peak),
          const SizedBox(height: 24),
          const _PanelHeading(title: 'Spending by category'),
          const SizedBox(height: 10),
          if (categoryTotals.isEmpty)
            const _AnalyticsEmpty(
              message: 'Expense transactions will appear here by category.',
            )
          else
            _CategoryChart(entries: categoryTotals.take(8).toList()),
        ],
      );
    },
  );

  String get _periodLabel => _mode == _ReportMode.yearly
      ? '${_period.year}'
      : '${_monthName(_period.month)} ${_period.year}';

  List<_GroupedTotals> _groupedTotals(List<FinancialTransaction> transactions) {
    if (_mode == _ReportMode.monthly) {
      final weeks = List.generate(
        5,
        (index) => _GroupedTotals(label: 'W${index + 1}'),
      );
      for (final transaction in transactions) {
        final week = ((transaction.date.day - 1) ~/ 7).clamp(0, 4);
        weeks[week].add(transaction);
      }
      return weeks;
    }

    final groupCount = _mode == _ReportMode.yearly
        ? 12
        : _customRange == null
        ? 12
        : (_through.year - _from.year) * 12 + _through.month - _from.month + 1;
    final groups = List.generate(groupCount, (index) {
      final date = _mode == _ReportMode.yearly
          ? DateTime(_period.year, index + 1)
          : DateTime(_from.year, _from.month + index);
      return _GroupedTotals(label: _monthName(date.month));
    });
    for (final transaction in transactions) {
      final index = _mode == _ReportMode.yearly
          ? transaction.date.month - 1
          : (transaction.date.year - _from.year) * 12 +
                transaction.date.month -
                _from.month;
      if (index >= 0 && index < groups.length) groups[index].add(transaction);
    }
    return groups;
  }
}

String _monthName(int month) => const [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
][month - 1];

class _GroupedTotals {
  _GroupedTotals({required this.label});
  final String label;
  double income = 0;
  double expenses = 0;

  void add(FinancialTransaction transaction) {
    if (transaction.isIncome) {
      income += transaction.amount;
    } else {
      expenses += transaction.amount;
    }
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.totals});
  final FinanceTotals totals;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 560;
      final children = [
        _SummaryTile(
          label: 'Income',
          amount: totals.income,
          color: context.financeColors.positive,
          icon: Icons.south_west,
        ),
        _SummaryTile(
          label: 'Expenses',
          amount: totals.expenses,
          color: context.financeColors.negative,
          icon: Icons.north_east,
        ),
        _SummaryTile(
          label: 'Net balance',
          amount: totals.balance,
          color: Theme.of(context).colorScheme.primary,
          icon: Icons.account_balance_wallet_outlined,
        ),
      ];
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: children
            .map(
              (child) => SizedBox(
                width: compact
                    ? (constraints.maxWidth - 10) / 2
                    : (constraints.maxWidth - 20) / 3,
                child: child,
              ),
            )
            .toList(),
      );
    },
  );
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.financeColors.panel,
      border: Border.all(color: context.financeColors.panelBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(height: 12),
        Text(
          label,
          style: TextStyle(
            color: context.financeColors.mutedText,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(
            usd(amount),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

class _PanelHeading extends StatelessWidget {
  const _PanelHeading({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
  );
}

class _ComparisonChart extends StatelessWidget {
  const _ComparisonChart({required this.groups, required this.peak});
  final List<_GroupedTotals> groups;
  final double peak;

  @override
  Widget build(BuildContext context) => Container(
    height: 246,
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    decoration: BoxDecoration(
      color: context.financeColors.panel,
      border: Border.all(color: context.financeColors.panelBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: [
        Wrap(
          spacing: 18,
          children: [
            _LegendDot(color: context.financeColors.positive, label: 'Income'),
            _LegendDot(
              color: context.financeColors.negative,
              label: 'Expenses',
            ),
          ],
        ),
        const SizedBox(height: 15),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: groups.length * 36.0,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: groups
                    .map(
                      (group) => SizedBox(
                        width: 36,
                        child: _BarGroup(
                          group: group,
                          peak: peak,
                          incomeColor: context.financeColors.positive,
                          expenseColor: context.financeColors.negative,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _BarGroup extends StatelessWidget {
  const _BarGroup({
    required this.group,
    required this.peak,
    required this.incomeColor,
    required this.expenseColor,
  });
  final _GroupedTotals group;
  final double peak;
  final Color incomeColor;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    final safePeak = peak <= 0 ? 1 : peak;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: FractionallySizedBox(
                    heightFactor: (group.income / safePeak).clamp(0.02, 1.0),
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        color: incomeColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: FractionallySizedBox(
                    heightFactor: (group.expenses / safePeak).clamp(0.02, 1.0),
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        color: expenseColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            group.label,
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              color: context.financeColors.mutedText,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 11,
        ),
      ),
    ],
  );
}

class _CategoryChart extends StatelessWidget {
  const _CategoryChart({required this.entries});
  final List<MapEntry<String, double>> entries;

  @override
  Widget build(BuildContext context) {
    final maximum = entries.fold<double>(
      0,
      (max, entry) => entry.value > max ? entry.value : max,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.financeColors.panel,
        border: Border.all(color: context.financeColors.panelBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: entries
            .map(
              (entry) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(
                        entry.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: maximum == 0 ? 0 : entry.value / maximum,
                          minHeight: 8,
                          backgroundColor: context.financeColors.panelBorder,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 86,
                      child: Text(
                        usd(entry.value),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _AnalyticsEmpty extends StatelessWidget {
  const _AnalyticsEmpty({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.financeColors.panel,
      border: Border.all(color: context.financeColors.panelBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: TextStyle(color: context.financeColors.mutedText),
    ),
  );
}

class _AnalyticsStatus extends StatelessWidget {
  const _AnalyticsStatus({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.error, size: 38),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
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
