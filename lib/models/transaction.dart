import 'package:cloud_firestore/cloud_firestore.dart';

class FinancialTransaction {
  const FinancialTransaction({
    required this.id,
    required this.amount,
    required this.isIncome,
    required this.category,
    required this.title,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    this.note = '',
  });

  final String id;
  final double amount;
  final bool isIncome;
  final String category;
  final String title;
  final DateTime date;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String note;

  factory FinancialTransaction.fromMap(String id, Map<String, dynamic> data) {
    DateTime readDate(Object? value, {DateTime? fallback}) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      return fallback ?? DateTime.now();
    }

    return FinancialTransaction(
      id: id,
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
        isIncome: data['isIncome'] == true,
      category: data['category'] as String? ?? 'Other',
        title: data['title'] as String? ?? data['description'] as String? ?? '',
      date: readDate(data['date']),
      createdAt: data['createdAt'] == null ? null : readDate(data['createdAt']),
      updatedAt: data['updatedAt'] == null ? null : readDate(data['updatedAt']),
      note: data['note'] as String? ?? '',
    );
  }

  Map<String, Object?> toMap({bool creating = false}) => {
    'amount': amount,
    'isIncome': isIncome,
    'category': category,
    'title': title,
    'date': Timestamp.fromDate(date),
    'note': note,
    'updatedAt': FieldValue.serverTimestamp(),
    if (creating) 'createdAt': FieldValue.serverTimestamp(),
  };
}
