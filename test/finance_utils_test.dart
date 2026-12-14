import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/utils/finance_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final income = FinancialTransaction(
    id: 'income-1',
    amount: 2400,
    isIncome: true,
    category: 'Salary',
    title: 'Monthly pay',
    date: DateTime(2026, 4, 2),
    createdAt: null,
    updatedAt: null,
  );
  final foodExpense = FinancialTransaction(
    id: 'expense-1',
    amount: 125.5,
    isIncome: false,
    category: 'Food',
    title: 'Market',
    date: DateTime(2026, 4, 9),
    createdAt: null,
    updatedAt: null,
  );
  final transportExpense = FinancialTransaction(
    id: 'expense-2',
    amount: 40,
    isIncome: false,
    category: 'Transport',
    title: 'Train pass',
    date: DateTime(2026, 3, 29),
    createdAt: null,
    updatedAt: null,
  );

  test('transaction serialization uses the canonical Firestore fields', () {
    final transaction = FinancialTransaction.fromMap('id-1', {
      'amount': 19.25,
      'isIncome': false,
      'category': 'Food',
      'title': 'Lunch',
      'date': Timestamp.fromDate(DateTime(2026, 4, 5)),
      'note': 'With coworkers',
      'createdAt': Timestamp.fromDate(DateTime(2026, 4, 5)),
      'updatedAt': Timestamp.fromDate(DateTime(2026, 4, 6)),
    });

    expect(transaction.id, 'id-1');
    expect(transaction.amount, 19.25);
    expect(transaction.isIncome, isFalse);
    expect(transaction.title, 'Lunch');
    expect(transaction.category, 'Food');
    expect(transaction.date, DateTime(2026, 4, 5));
    expect(transaction.note, 'With coworkers');
    expect(transaction.toMap().keys, containsAll([
      'amount',
      'isIncome',
      'title',
      'category',
      'date',
      'note',
      'updatedAt',
    ]));
  });

  test('balance is total income minus total expenses', () {
    final totals = FinanceTotals.fromTransactions([
      income,
      foodExpense,
      transportExpense,
    ]);

    expect(totals.income, 2400);
    expect(totals.expenses, 165.5);
    expect(totals.balance, 2234.5);
  });

  test('monthly calculations include only the selected date range', () {
    final totals = FinanceTotals.fromTransactions(
      [income, foodExpense, transportExpense],
      from: DateTime(2026, 4),
      through: DateTime(2026, 4, 30, 23, 59, 59),
    );

    expect(totals.income, 2400);
    expect(totals.expenses, 125.5);
  });

  test('category spending includes expenses only', () {
    final totals = expenseByCategory([income, foodExpense, transportExpense]);

    expect(totals, {'Food': 125.5, 'Transport': 40});
    expect(usd(125.5), r'$125.50');
  });
}
