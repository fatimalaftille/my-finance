import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../firebase.dart';
import '../models/budget.dart';
import '../models/transaction.dart';

abstract interface class FinanceDataSource {
  Stream<List<FinancialTransaction>> watchTransactions();
  Future<String> saveTransaction(FinancialTransaction transaction);
  Future<void> deleteTransaction(String id);
  Stream<List<Budget>> watchBudgets();
  Future<String> saveBudget(Budget budget);
  Future<void> deleteBudget(String id);
}

class FinanceRepository implements FinanceDataSource {
  FinanceRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseServices.auth,
      _firestore = firestore ?? FirebaseServices.firestore;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in before accessing financial data.');
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _transactions => _firestore
      .collection('users')
      .doc(_uid)
      .collection('transactions');

  CollectionReference<Map<String, dynamic>> get _budgets => _firestore
      .collection('users')
      .doc(_uid)
      .collection('budgets');

  @override
  Stream<List<FinancialTransaction>> watchTransactions() => _transactions
      .orderBy('date', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs
          .map((doc) => FinancialTransaction.fromMap(doc.id, doc.data()))
          .toList(growable: false));

  @override
  Future<String> saveTransaction(FinancialTransaction transaction) async {
    final document = transaction.id.isEmpty ? _transactions.doc() : _transactions.doc(transaction.id);
    await document.set(
      transaction.toMap(creating: transaction.id.isEmpty),
      SetOptions(merge: true),
    );
    return document.id;
  }

  @override
  Future<void> deleteTransaction(String id) => _transactions.doc(id).delete();

  @override
  Stream<List<Budget>> watchBudgets() => _budgets.snapshots().map(
    (snapshot) => snapshot.docs
        .map((doc) => Budget.fromMap(doc.id, doc.data()))
        .toList(growable: false),
  );

  @override
  Future<String> saveBudget(Budget budget) async {
    final document = budget.id.isEmpty ? _budgets.doc() : _budgets.doc(budget.id);
    await document.set(
      budget.toMap(creating: budget.id.isEmpty),
      SetOptions(merge: true),
    );
    return document.id;
  }

  @override
  Future<void> deleteBudget(String id) => _budgets.doc(id).delete();
}
