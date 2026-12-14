import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'auth_ui.dart';
import 'firebase.dart';
import 'firebase_options.dart';
import 'theme/appearance.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ExpenseTrackerApp());
}

class Transaction {
  const Transaction(this.title, this.amount, this.isIncome);
  final String title;
  final double amount;
  final bool isIncome;
}

class ExpenseTrackerApp extends StatefulWidget {
  const ExpenseTrackerApp({super.key});

  static ThemeData get appTheme =>
      buildFinanceTheme(AccentTheme.emerald, Brightness.dark);

  @override
  State<ExpenseTrackerApp> createState() => _ExpenseTrackerAppState();
}

class _ExpenseTrackerAppState extends State<ExpenseTrackerApp> {
  final _authService = FirebaseAuthService();
  final _appearance = AppearanceSettings();

  @override
  void dispose() {
    _appearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _appearance,
      builder: (context, _) => MaterialApp(
        title: 'My Finance',
        debugShowCheckedModeBanner: false,
        theme: buildFinanceTheme(_appearance.accentTheme, Brightness.light),
        darkTheme: buildFinanceTheme(_appearance.accentTheme, Brightness.dark),
        themeMode: _appearance.displayMode.themeMode,
        home: AuthGate(
          authService: _authService,
          appearanceSettings: _appearance,
        ),
      ),
    );
  }
}

class ExpenseTrackerPage extends StatefulWidget {
  const ExpenseTrackerPage({super.key});

  @override
  State<ExpenseTrackerPage> createState() => _ExpenseTrackerPageState();
}

class _ExpenseTrackerPageState extends State<ExpenseTrackerPage> {
  final items = <Transaction>[];

  double get income => items
      .where((item) => item.isIncome)
      .fold(0, (sum, item) => sum + item.amount);
  double get expenses => items
      .where((item) => !item.isIncome)
      .fold(0, (sum, item) => sum + item.amount);
  double get balance => income - expenses;

  String money(double value) => '\$${value.toStringAsFixed(2)}';

  Future<void> addTransaction() async {
    final title = TextEditingController();
    final amount = TextEditingController();
    bool isIncome = false;

    final result = await showModalBottomSheet<Transaction>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              MediaQuery.viewInsetsOf(context).bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add transaction',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.arrow_upward),
                      label: Text('Expense'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.arrow_downward),
                      label: Text('Income'),
                    ),
                  ],
                  selected: {isIncome},
                  onSelectionChanged: (value) =>
                      setSheetState(() => isIncome = value.first),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    prefixText: r'$',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () {
                      final parsed = double.tryParse(amount.text.trim());
                      if (title.text.trim().isEmpty ||
                          parsed == null ||
                          parsed <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Enter a description and valid amount',
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.pop(
                        context,
                        Transaction(title.text.trim(), parsed, isIncome),
                      );
                    },
                    child: const Text('Add transaction'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    title.dispose();
    amount.dispose();
    if (result != null) setState(() => items.insert(0, result));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Finance',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.financeColors.panel,
                border: Border.all(color: context.financeColors.panelBorder),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total balance',
                    style: TextStyle(color: context.financeColors.mutedText),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    money(balance),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: summary(
                          'Income',
                          money(income),
                          Icons.arrow_downward,
                          context.financeColors.positive,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: summary(
                          'Expenses',
                          money(expenses),
                          Icons.arrow_upward,
                          context.financeColors.negative,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent activity',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  '${items.length} transactions',
                  style: TextStyle(
                    color: context.financeColors.mutedText,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Container(
                height: 220,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.financeColors.panel,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: context.financeColors.panelBorder),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 38,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    SizedBox(height: 10),
                    Text('No transactions yet'),
                  ],
                ),
              )
            else
              ...items.map(
                (item) => Dismissible(
                  key: ValueKey(item),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) => setState(() => items.remove(item)),
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.error,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.financeColors.panel,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: context.financeColors.panelBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: item.isIncome
                                ? context.financeColors.positive.withValues(
                                    alpha: 0.14,
                                  )
                                : context.financeColors.negative.withValues(
                                    alpha: 0.14,
                                  ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            item.isIncome
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                            color: item.isIncome
                                ? context.financeColors.positive
                                : context.financeColors.negative,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${item.isIncome ? '+' : '-'}${money(item.amount)}',
                          style: TextStyle(
                            color: item.isIncome
                                ? context.financeColors.positive
                                : context.financeColors.negative,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: addTransaction,
        icon: const Icon(Icons.add),
        label: const Text('Add transaction'),
      ),
    );
  }

  Widget summary(String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 18,
            color: Theme.of(context).colorScheme.onPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: context.financeColors.mutedText,
                  fontSize: 12,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
