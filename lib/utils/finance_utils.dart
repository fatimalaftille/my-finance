import '../models/transaction.dart';

const expenseCategories = <String>[
  'Food',
  'Transport',
  'Housing',
  'Utilities',
  'Health',
  'Shopping',
  'Entertainment',
  'Other',
];

const incomeCategories = <String>[
  'Salary',
  'Freelance',
  'Other',
];

const transactionCategories = <String>[
  ...expenseCategories,
  'Salary',
  'Freelance',
];

String usd(double amount) => '\$${amount.toStringAsFixed(2)}';

String shortDate(DateTime date) => '${_monthName(date.month)} ${date.day}';

String fullDate(DateTime date) =>
    '${_monthName(date.month)} ${date.day}, ${date.year}';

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

class FinanceTotals {
  const FinanceTotals({required this.income, required this.expenses});

  final double income;
  final double expenses;
  double get balance => income - expenses;

  factory FinanceTotals.fromTransactions(
    Iterable<FinancialTransaction> transactions, {
    DateTime? from,
    DateTime? through,
  }) {
    double income = 0;
    double expenses = 0;
    for (final transaction in transactions) {
      if (from != null && transaction.date.isBefore(from)) continue;
      if (through != null && transaction.date.isAfter(through)) continue;
      if (transaction.isIncome) {
        income += transaction.amount;
      } else {
        expenses += transaction.amount;
      }
    }
    return FinanceTotals(income: income, expenses: expenses);
  }
}

Map<String, double> expenseByCategory(
  Iterable<FinancialTransaction> transactions, {
  DateTime? from,
  DateTime? through,
}) {
  final totals = <String, double>{};
  for (final transaction in transactions) {
    if (transaction.isIncome) continue;
    if (from != null && transaction.date.isBefore(from)) continue;
    if (through != null && transaction.date.isAfter(through)) continue;
    totals.update(
      transaction.category,
      (value) => value + transaction.amount,
      ifAbsent: () => transaction.amount,
    );
  }
  return totals;
}

bool isInMonth(DateTime date, int month, int year) =>
    date.month == month && date.year == year;
