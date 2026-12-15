import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'data/finance_repository.dart';
import 'firebase.dart';
import 'pages/app_shell.dart';
import 'services/profile_image_service.dart';
import 'theme/appearance.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    this.authService,
    this.appearanceSettings,
    this.dataSource,
    this.profileImageService,
  });

  final AuthService? authService;
  final AppearanceSettings? appearanceSettings;
  final FinanceDataSource? dataSource;
  final ProfileImageService? profileImageService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _fallbackAppearance = AppearanceSettings();
  StreamSubscription<User?>? _authSubscription;
  late AuthService _service;
  User? _user;
  Object? _authError;
  int _loadVersion = 0;
  bool _hasAuthState = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _service = widget.authService ?? FirebaseAuthService();
    _listenForAuthChanges();
  }

  @override
  void didUpdateWidget(covariant AuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.authService != oldWidget.authService) {
      _authSubscription?.cancel();
      _service = widget.authService ?? FirebaseAuthService();
      _isLoading = true;
      _listenForAuthChanges();
    } else if (widget.appearanceSettings != oldWidget.appearanceSettings &&
        _hasAuthState) {
      _loadAppearance(_user);
    }
  }

  void _listenForAuthChanges() {
    _authSubscription = _service.authStateChanges.listen(
      _handleAuthUser,
      onError: _handleAuthError,
    );
  }

  void _handleAuthUser(User? user) {
    _user = user;
    _hasAuthState = true;
    _loadAppearance(user);
  }

  void _loadAppearance(User? user) {
    final version = ++_loadVersion;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _authError = null;
      });
    } else {
      _isLoading = true;
      _authError = null;
    }

    final appearance = widget.appearanceSettings;
    final loading = appearance?.loadForUser(user?.uid) ?? Future<void>.value();
    loading.then(
      (_) {
        if (!mounted || version != _loadVersion) return;
        setState(() => _isLoading = false);
      },
      onError: (Object error) {
        appearance?.reportLoadError(error);
        if (!mounted || version != _loadVersion) return;
        setState(() => _isLoading = false);
      },
    );
  }

  void _handleAuthError(Object error, StackTrace stackTrace) {
    if (!mounted) return;
    setState(() {
      _authError = error;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _fallbackAppearance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const _LoadingScreen();
    if (_authError != null) return const _AuthFailureScreen();
    return _homeForUser(
      _user,
      widget.appearanceSettings ?? _fallbackAppearance,
    );
  }

  Widget _homeForUser(User? user, AppearanceSettings appearance) {
    if (user != null) {
      return ExpenseAppShell(
        user: user,
        authService: _service,
        appearanceSettings: appearance,
        dataSource: widget.dataSource,
        profileImageService: widget.profileImageService,
      );
    }
    return _AuthScreen(authService: _service);
  }
}

enum _AuthMode { signIn, register, resetPassword }

class _AuthScreen extends StatefulWidget {
  const _AuthScreen({required this.authService});

  final AuthService authService;

  @override
  State<_AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<_AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _isBusy = false;
  bool _hidePassword = true;
  bool _hideConfirmation = true;
  String? _errorMessage;
  String? _successMessage;

  bool get _isRegistering => _mode == _AuthMode.register;
  bool get _isResetting => _mode == _AuthMode.resetPassword;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _errorMessage = null;
      _successMessage = null;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      if (_isResetting) {
        await widget.authService.sendPasswordResetEmail(
          _emailController.text.trim(),
        );
        if (mounted) {
          setState(() {
            _successMessage = 'Reset link sent. Check your email.';
            _isBusy = false;
          });
        }
        return;
      }
      if (_isRegistering) {
        await widget.authService.register(
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await widget.authService.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await widget.authService.signInWithGoogle();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _errorText(error));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Enter your name';
    if (value.trim().length < 2) return 'Name must be at least 2 characters';
    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email address';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter a password';
    if (value.length < 6) return 'Use at least 6 characters';
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) return 'Confirm your password';
    if (value != _passwordController.text) return 'Passwords do not match';
    return null;
  }

  String _errorText(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'email-already-in-use' => 'An account already exists for this email.',
        'invalid-email' => 'That email address is not valid.',
        'weak-password' => 'Choose a stronger password.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Email or password is incorrect.',
        'user-disabled' => 'This account has been disabled.',
        'operation-not-allowed' =>
          'This sign-in method is not enabled in Firebase Console.',
        'popup-closed-by-user' => 'Google sign-in was cancelled.',
        'popup-blocked' => 'Allow pop-ups in your browser and try again.',
        'unauthorized-domain' =>
          'Add this site to Firebase Authentication authorized domains.',
        'network-request-failed' => 'Check your internet connection and retry.',
        'too-many-requests' => 'Too many attempts. Wait a moment and retry.',
        _ => 'Authentication failed. Please try again.',
      };
    }
    if (error is FirebaseException) {
      return 'Could not save your profile. Check your connection and Firestore rules.';
    }
    return 'Something went wrong. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            final form = _buildForm(context);
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 40 : 20,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Expanded(child: _BrandPanel()),
                            const SizedBox(width: 56),
                            SizedBox(width: 440, child: form),
                          ],
                        )
                      : SizedBox(width: 440, child: form),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final heading = _isResetting
        ? 'Reset your password'
        : _isRegistering
        ? 'Create your account'
        : 'Welcome back';
    final subtitle = _isResetting
        ? 'We’ll email you a secure link to choose a new password.'
        : _isRegistering
        ? 'A clearer view of your money starts here.'
        : 'Sign in to continue to your personal ledger.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (MediaQuery.sizeOf(context).width < 820) ...[
          const _BrandMark(),
          const SizedBox(height: 36),
        ],
        Text(
          heading,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        if (_errorMessage != null) ...[
          _MessageBanner(message: _errorMessage!, isError: true),
          const SizedBox(height: 16),
        ],
        if (_successMessage != null) ...[
          _MessageBanner(message: _successMessage!, isError: false),
          const SizedBox(height: 16),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isRegistering) ...[
                _AuthField(
                  controller: _nameController,
                  label: 'Full name',
                  icon: Icons.person_outline,
                  textCapitalization: TextCapitalization.words,
                  validator: _validateName,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 15),
              ],
              _AuthField(
                controller: _emailController,
                label: 'Email address',
                icon: Icons.alternate_email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: _isResetting
                    ? TextInputAction.done
                    : TextInputAction.next,
                validator: _validateEmail,
              ),
              if (!_isResetting) ...[
                const SizedBox(height: 15),
                _AuthField(
                  controller: _passwordController,
                  label: 'Password',
                  icon: Icons.lock_outline,
                  obscureText: _hidePassword,
                  textInputAction: _isRegistering
                      ? TextInputAction.next
                      : TextInputAction.done,
                  validator: _validatePassword,
                  suffix: IconButton(
                    tooltip: _hidePassword ? 'Show password' : 'Hide password',
                    onPressed: () =>
                        setState(() => _hidePassword = !_hidePassword),
                    icon: Icon(
                      _hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
                ),
              ],
              if (_isRegistering) ...[
                const SizedBox(height: 15),
                _AuthField(
                  controller: _confirmController,
                  label: 'Confirm password',
                  icon: Icons.lock_outline,
                  obscureText: _hideConfirmation,
                  textInputAction: TextInputAction.done,
                  validator: _validateConfirmation,
                  suffix: IconButton(
                    tooltip: _hideConfirmation
                        ? 'Show confirmation password'
                        : 'Hide confirmation password',
                    onPressed: () =>
                        setState(() => _hideConfirmation = !_hideConfirmation),
                    icon: Icon(
                      _hideConfirmation
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                  ),
                ),
              ],
              if (!_isRegistering && !_isResetting)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _isBusy
                        ? null
                        : () => _switchMode(_AuthMode.resetPassword),
                    child: const Text('Forgot password?'),
                  ),
                )
              else
                const SizedBox(height: 20),
              FilledButton(
                onPressed: _isBusy ? null : _submit,
                child: _isBusy
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : Text(
                        _isResetting
                            ? 'Send reset link'
                            : _isRegistering
                            ? 'Create account'
                            : 'Sign in',
                      ),
              ),
            ],
          ),
        ),
        if (kIsWeb && !_isResetting) ...[
          const SizedBox(height: 20),
          const _OrDivider(),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: _isBusy ? null : _signInWithGoogle,
            icon: const _GoogleGlyph(),
            label: const Text('Continue with Google'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              minimumSize: const Size(0, 52),
              side: BorderSide(color: Theme.of(context).colorScheme.outline),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 26),
        if (_isResetting)
          TextButton(
            onPressed: _isBusy ? null : () => _switchMode(_AuthMode.signIn),
            child: const Text('Back to sign in'),
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _isRegistering
                    ? 'Already have an account? '
                    : 'New to My Finance? ',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              TextButton(
                onPressed: _isBusy
                    ? null
                    : () => _switchMode(
                        _isRegistering ? _AuthMode.signIn : _AuthMode.register,
                      ),
                child: Text(_isRegistering ? 'Sign in' : 'Create an account'),
              ),
            ],
          ),
      ],
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.icon,
    this.validator,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.obscureText = false,
    this.suffix,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      obscureText: obscureText,
      autocorrect: !obscureText,
      enableSuggestions: !obscureText,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(
          icon,
          size: 19,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        suffixIcon: suffix,
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/images/my_finance_logo.png',
            width: 42,
            height: 42,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 11),
        Text(
          'My Finance',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _BrandMark(),
        const SizedBox(height: 76),
        Text(
          'Your money,\nin focus.',
          style: Theme.of(context).textTheme.displaySmall
              ?.copyWith(fontSize: 56, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: 390,
          child: Text(
            'A calmer way to keep track of what comes in and what goes out.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: 42),
        const _PrivacyLabel(),
      ],
    );
  }
}

class _PrivacyLabel extends StatelessWidget {
  const _PrivacyLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline,
            color: Theme.of(context).colorScheme.primary,
            size: 16,
          ),
          const SizedBox(width: 9),
          Text(
            'Private to your account',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
    );
  }
}

class _GoogleGlyph extends StatelessWidget {
  const _GoogleGlyph();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      child: Text(
        'G',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 13),
          child: Text(
            'OR',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.28)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: TextStyle(color: color, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF101820),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                'assets/images/my_finance_logo.png',
                width: 96,
                height: 96,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'My Finance',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            const CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _AuthFailureScreen extends StatelessWidget {
  const _AuthFailureScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Unable to check your sign-in status.')),
    );
  }
}
