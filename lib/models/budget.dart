import 'package:cloud_firestore/cloud_firestore.dart';

class Budget {
  const Budget({
    required this.id,
    required this.category,
    required this.limit,
    required this.month,
    required this.year,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String category;
  final double limit;
  final int month;
  final int year;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Budget.fromMap(String id, Map<String, dynamic> data) {
    DateTime? readTimestamp(Object? value) =>
        value is Timestamp ? value.toDate() : value is DateTime ? value : null;

    return Budget(
      id: id,
      category: data['category'] as String? ?? 'Other',
      limit: (data['limit'] as num?)?.toDouble() ?? 0,
      month: (data['month'] as num?)?.toInt() ?? DateTime.now().month,
      year: (data['year'] as num?)?.toInt() ?? DateTime.now().year,
      createdAt: readTimestamp(data['createdAt']),
      updatedAt: readTimestamp(data['updatedAt']),
    );
  }

  Map<String, Object?> toMap({bool creating = false}) => {
    'category': category,
    'limit': limit,
    'month': month,
    'year': year,
    'updatedAt': FieldValue.serverTimestamp(),
    if (creating) 'createdAt': FieldValue.serverTimestamp(),
  };
}
