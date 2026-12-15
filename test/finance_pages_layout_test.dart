import 'dart:async';
import 'dart:typed_data';

import 'package:expense_tracker/auth_ui.dart';
import 'package:expense_tracker/data/finance_repository.dart';
import 'package:expense_tracker/firebase.dart';
import 'package:expense_tracker/main.dart' show ExpenseTrackerApp;
import 'package:expense_tracker/models/budget.dart';
import 'package:expense_tracker/models/transaction.dart';
import 'package:expense_tracker/pages/account_page.dart';
import 'package:expense_tracker/pages/analytics_page.dart';
import 'package:expense_tracker/pages/budgets_page.dart';
import 'package:expense_tracker/pages/dashboard_page.dart';
import 'package:expense_tracker/pages/transactions_page.dart';
import 'package:expense_tracker/pages/app_shell.dart';
import 'package:expense_tracker/services/profile_image_service.dart';
import 'package:expense_tracker/theme/appearance.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _LayoutAuthService implements AuthService {
  int authStreamReads = 0;

  @override
  Stream<User?> get authStateChanges {
    authStreamReads++;
    return Stream<User?>.value(_LayoutUser());
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async {}
}

class _LayoutUser implements User {
  @override
  String get uid => 'layout-test-user';

  @override
  String? get displayName => 'Layout Test';

  @override
  String? get email => 'layout@example.com';

  @override
  bool get emailVerified => true;

  @override
  UserMetadata get metadata => _LayoutUserMetadata();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LayoutUserMetadata extends UserMetadata {
  _LayoutUserMetadata() : super(null, null);
}

class _LayoutDataSource implements FinanceDataSource {
  final _transactions = [
    FinancialTransaction(
      id: 'tx-1',
      amount: 45.5,
      isIncome: false,
      category: 'Food',
      title: 'Market',
      date: DateTime(2026, 12, 10),
      createdAt: null,
      updatedAt: null,
    ),
    FinancialTransaction(
      id: 'tx-2',
      amount: 1200,
      isIncome: true,
      category: 'Salary',
      title: 'Payday',
      date: DateTime(2026, 12, 1),
      createdAt: null,
      updatedAt: null,
    ),
  ];

  final _budgets = [
    Budget(
      id: 'budget-1',
      category: 'Food',
      limit: 300,
      month: DateTime.now().month,
      year: DateTime.now().year,
      createdAt: null,
      updatedAt: null,
    ),
  ];

  @override
  Stream<List<FinancialTransaction>> watchTransactions() =>
      Stream<List<FinancialTransaction>>.value(_transactions);

  @override
  Future<String> saveTransaction(FinancialTransaction transaction) async =>
      transaction.id.isEmpty ? 'new-tx' : transaction.id;

  @override
  Future<void> deleteTransaction(String id) async {}

  @override
  Stream<List<Budget>> watchBudgets() => Stream<List<Budget>>.value(_budgets);

  @override
  Future<String> saveBudget(Budget budget) async =>
      budget.id.isEmpty ? 'new-budget' : budget.id;

  @override
  Future<void> deleteBudget(String id) async {}
}

class _LayoutProfileImageService implements ProfileImageService {
  @override
  Stream<String?> watchProfileImage(String userId) =>
      Stream<String?>.value(null);

  @override
  Future<Uint8List?> loadProfileImage(String imageDataUrl) async => null;

  @override
  Future<void> saveProfileImage(String userId, Uint8List bytes) async {}

  @override
  Future<void> removeProfileImage(String userId) async {}
}

class _MemoryAppearanceSettings extends AppearanceSettings {
  String? _loadedUserId;
  Future<void>? _loadFuture;

  @override
  Future<void> loadForUser(String? userId) {
    if (_loadedUserId == userId && _loadFuture != null) return _loadFuture!;
    _loadedUserId = userId;
    isLoading = true;
    notifyListeners();
    return _loadFuture = Future<void>.value().then((_) {
      isLoading = false;
      notifyListeners();
    });
  }
}

class _DelayedAppearanceSettings extends AppearanceSettings {
  final _loadCompleter = Completer<void>();
  Future<void>? _loadFuture;

  @override
  Future<void> loadForUser(String? userId) {
    if (_loadFuture != null) return _loadFuture!;
    isLoading = true;
    notifyListeners();
    return _loadFuture = _loadCompleter.future.then((_) {
      accentTheme = AccentTheme.royalBlue;
      isLoading = false;
      notifyListeners();
    });
  }

  void completeLoad() => _loadCompleter.complete();
}

void main() {
  testWidgets('finance pages layout at mobile width', (tester) async {
    await _checkPagesAtSize(tester, const Size(390, 844));
  });

  testWidgets('finance pages layout at tablet width', (tester) async {
    await _checkPagesAtSize(tester, const Size(640, 900));
  });

  testWidgets('finance pages layout at desktop width', (tester) async {
    await _checkPagesAtSize(tester, const Size(1365, 900));
  });

  testWidgets('changing accent keeps the selected Settings page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = _MemoryAppearanceSettings();
    final authService = _LayoutAuthService();
    addTearDown(settings.dispose);
    await _pumpAppShell(tester, settings, authService);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FinanceBottomNavigation>(find.byType(FinanceBottomNavigation))
          .selectedIndex,
      4,
    );

    await tester.tap(find.text(AccentTheme.royalBlue.label));
    await tester.pumpAndSettle();

    expect(settings.accentTheme, AccentTheme.royalBlue);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Good to see you'), findsNothing);
    expect(
      tester
          .widget<FinanceBottomNavigation>(find.byType(FinanceBottomNavigation))
          .selectedIndex,
      4,
    );
    expect(authService.authStreamReads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('authenticated shell waits for saved appearance preferences', (
    tester,
  ) async {
    final settings = _DelayedAppearanceSettings();
    final authService = _LayoutAuthService();
    addTearDown(settings.dispose);

    await _pumpAppShell(tester, settings, authService);
    await tester.pump();
    await tester.pump();

    expect(find.text('Good to see you'), findsNothing);
    expect(find.byType(FinanceBottomNavigation), findsNothing);
    expect(find.text('My Finance'), findsOneWidget);

    settings.completeLoad();
    await tester.pumpAndSettle();

    expect(settings.accentTheme, AccentTheme.royalBlue);
    expect(find.text('Good to see you'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Good to see you')))
          .colorScheme
          .primary,
      buildFinanceTheme(
        AccentTheme.royalBlue,
        Brightness.dark,
      ).colorScheme.primary,
    );
    expect(authService.authStreamReads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile navigation labels fit on one line at narrow widths', (
    tester,
  ) async {
    final profileImages = _LayoutProfileImageService();
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [320.0, 360.0, 375.0, 393.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: ExpenseTrackerApp.appTheme,
          home: Scaffold(
            bottomNavigationBar: FinanceBottomNavigation(
              selectedIndex: 0,
              user: _LayoutUser(),
              profileImageService: profileImages,
              onSelect: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final label in [
        'Dashboard',
        'Transactions',
        'Budgets',
        'Analytics',
        'Profile',
      ]) {
        final labelFinder = find.text(label).first;
        expect(labelFinder, findsOneWidget);
        final paragraph = tester.renderObject<RenderParagraph>(labelFinder);
        final renderedLabel = paragraph.text.toPlainText();
        expect(
          paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: renderedLabel.length),
          ),
          hasLength(1),
          reason: '$label wraps at $width logical pixels',
        );
      }
      expect(tester.takeException(), isNull);
    }
  });
}

Future<void> _pumpAppShell(
  WidgetTester tester,
  AppearanceSettings settings,
  _LayoutAuthService authService,
) async {
  await tester.pumpWidget(
    AnimatedBuilder(
      animation: settings,
      builder: (context, _) => MaterialApp(
        theme: buildFinanceTheme(settings.accentTheme, Brightness.light),
        darkTheme: buildFinanceTheme(settings.accentTheme, Brightness.dark),
        themeMode: settings.displayMode.themeMode,
        home: AuthGate(
          authService: authService,
          appearanceSettings: settings,
          dataSource: _LayoutDataSource(),
          profileImageService: _LayoutProfileImageService(),
        ),
      ),
    ),
  );
}

Future<void> _checkPagesAtSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final repository = _LayoutDataSource();
  final user = _LayoutUser();
  final authService = _LayoutAuthService();
  final pages = <MapEntry<String, Widget>>[
    MapEntry(
      'Good to see you',
      DashboardPage(
        repository: repository,
        onOpenTransactions: () {},
        onOpenBudgets: () {},
      ),
    ),
    MapEntry('Transactions', TransactionsPage(repository: repository)),
    MapEntry('Analytics', AnalyticsPage(repository: repository)),
    MapEntry('Budgets', BudgetsPage(repository: repository)),
    MapEntry(
      'Save profile',
      AccountPage(
        user: user,
        authService: authService,
        profileImageService: _LayoutProfileImageService(),
      ),
    ),
  ];

  for (final page in pages) {
    await tester.pumpWidget(
      MaterialApp(
        theme: ExpenseTrackerApp.appTheme,
        home: Scaffold(body: SafeArea(child: page.value)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text(page.key), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  await _checkAppearanceSettings(tester, user, authService);
}

Future<void> _checkAppearanceSettings(
  WidgetTester tester,
  User user,
  AuthService authService,
) async {
  final settings = AppearanceSettings();
  addTearDown(settings.dispose);

  await tester.pumpWidget(
    AnimatedBuilder(
      animation: settings,
      builder: (context, _) => MaterialApp(
        theme: buildFinanceTheme(settings.accentTheme, Brightness.light),
        darkTheme: buildFinanceTheme(settings.accentTheme, Brightness.dark),
        themeMode: settings.displayMode.themeMode,
        home: Scaffold(
          body: SafeArea(
            child: AccountPage(
              user: user,
              authService: authService,
              appearanceSettings: settings,
              profileImageService: _LayoutProfileImageService(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  expect(find.text('Appearance'), findsOneWidget);

  await tester.tap(find.text(DisplayMode.light.label));
  await tester.pumpAndSettle();
  expect(settings.displayMode, DisplayMode.light);
  expect(
    Theme.of(tester.element(find.text('Appearance'))).brightness,
    Brightness.light,
  );

  await tester.tap(find.text(DisplayMode.dark.label));
  await tester.pumpAndSettle();
  expect(settings.displayMode, DisplayMode.dark);
  expect(
    Theme.of(tester.element(find.text('Appearance'))).brightness,
    Brightness.dark,
  );

  await tester.tap(find.text(DisplayMode.system.label));
  await tester.pumpAndSettle();
  expect(settings.displayMode, DisplayMode.system);

  for (final accent in AccentTheme.values) {
    await tester.tap(find.text(accent.label, skipOffstage: false));
    await tester.pumpAndSettle();
    expect(settings.accentTheme, accent);
    expect(
      Theme.of(tester.element(find.text('Appearance'))).colorScheme.primary,
      accent.previewColor,
    );
    expect(tester.takeException(), isNull);
  }
}
