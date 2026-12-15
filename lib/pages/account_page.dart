import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../firebase.dart';
import '../services/profile_image_service.dart';
import '../theme/appearance.dart';
import '../utils/finance_utils.dart';
import '../widgets/profile_photo_editor.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    required this.user,
    required this.authService,
    this.appearanceSettings,
    this.profileImageService,
    super.key,
  });

  final User user;
  final AuthService authService;
  final AppearanceSettings? appearanceSettings;
  final ProfileImageService? profileImageService;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _settingsSelected = false;
  late final ProfileImageService _profileImages =
      widget.profileImageService ?? FirebaseProfileImageService();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _settingsSelected ? 'Settings' : 'Profile',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.person_outline),
                  label: Text('Profile'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.tune),
                  label: Text('Settings'),
                ),
              ],
              selected: {_settingsSelected},
              onSelectionChanged: (value) =>
                  setState(() => _settingsSelected = value.first),
            ),
          ],
        ),
      ),
      Expanded(
        child: _settingsSelected
            ? _SettingsContent(
                user: widget.user,
                authService: widget.authService,
                appearanceSettings: widget.appearanceSettings,
              )
            : _ProfileContent(user: widget.user, imageService: _profileImages),
      ),
    ],
  );
}

class _ProfileContent extends StatefulWidget {
  const _ProfileContent({required this.user, required this.imageService});
  final User user;
  final ProfileImageService imageService;

  @override
  State<_ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<_ProfileContent> {
  late final TextEditingController _nameController;
  late final StreamSubscription<String?> _imageSubscription;
  String? _profileImageUrl;
  String? _imageLoadError;
  bool _saving = false;
  String? _error;
  String? _success;

  DocumentReference<Map<String, dynamic>> get _profile =>
      FirebaseServices.firestore.collection('users').doc(widget.user.uid);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.user.displayName ?? '',
    );
    _imageSubscription = widget.imageService
        .watchProfileImage(widget.user.uid)
        .listen(
          (imageUrl) {
            if (!mounted) return;
            setState(() {
              _profileImageUrl = imageUrl;
              _imageLoadError = null;
            });
          },
          onError: (Object error) {
            if (mounted) {
              setState(
                () => _imageLoadError = 'Could not load your profile picture. Check your connection.',
              );
            }
          },
        );
  }

  @override
  void dispose() {
    _imageSubscription.cancel();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Name must be at least 2 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _success = null;
    });
    try {
      await widget.user.updateDisplayName(name);
      await _profile.set({
        'uid': widget.user.uid,
        'email': widget.user.email,
        'name': name,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted) setState(() => _success = 'Profile updated.');
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = 'Could not update your profile. Check your connection and Firestore rules.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
    children: [
      _AccountPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: ProfilePhotoEditor(
                userId: widget.user.uid,
                initials: _initials,
                imageUrl: _profileImageUrl,
                service: widget.imageService,
              ),
            ),
            if (_imageLoadError != null) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  _imageLoadError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Center(
              child: Text(
                widget.user.email ?? 'Account',
                style: TextStyle(color: context.financeColors.mutedText),
              ),
            ),
            const SizedBox(height: 26),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Display name',
                prefixIcon: Icon(Icons.person_outline),
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_success != null) ...[
              const SizedBox(height: 10),
              Text(
                _success!,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save profile'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _AccountPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Account information',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _InfoLine(
              label: 'Email',
              value: widget.user.email ?? 'Not available',
            ),
            _InfoLine(
              label: 'Email verified',
              value: widget.user.emailVerified ? 'Yes' : 'Not yet',
            ),
            _InfoLine(
              label: 'Member since',
              value: widget.user.metadata.creationTime == null
                  ? 'Not available'
                  : fullDate(widget.user.metadata.creationTime!),
            ),
          ],
        ),
      ),
    ],
  );

  String get _initials {
    final name = widget.user.displayName?.trim() ?? '';
    if (name.isNotEmpty) {
      final parts = name.split(RegExp(r'\s+'));
      return parts.length > 1
          ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
          : name[0].toUpperCase();
    }
    return (widget.user.email?.isNotEmpty == true ? widget.user.email![0] : 'U')
        .toUpperCase();
  }
}

class _SettingsContent extends StatefulWidget {
  const _SettingsContent({
    required this.user,
    required this.authService,
    this.appearanceSettings,
  });
  final User user;
  final AuthService authService;
  final AppearanceSettings? appearanceSettings;

  @override
  State<_SettingsContent> createState() => _SettingsContentState();
}

class _SettingsContentState extends State<_SettingsContent> {
  bool _saving = false;
  bool _isError = false;
  String? _message;

  Future<void> _sendPasswordReset() async {
    final email = widget.user.email;
    if (email == null || email.isEmpty) {
      setState(() {
        _message = 'This account has no password email address.';
        _isError = true;
      });
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
      _isError = false;
    });
    try {
      await widget.authService.sendPasswordResetEmail(email);
      if (mounted) {
        setState(() {
          _message = 'Password reset email sent.';
          _isError = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Could not send reset email. Try again later.';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
    children: [
      _AppearancePanel(settings: widget.appearanceSettings),
      const SizedBox(height: 16),
      _AccountPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Preferences',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 14),
            const _InfoLine(label: 'Currency', value: 'USD  ·  \$'),
            const _InfoLine(
              label: 'Data location',
              value: 'Private to your account',
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _AccountPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Security',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.password_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: const Text('Reset password'),
              subtitle: const Text(
                'Send a password reset email to your account address.',
              ),
              trailing: IconButton(
                tooltip: 'Send password reset',
                onPressed: _saving ? null : _sendPasswordReset,
                icon: const Icon(Icons.chevron_right),
              ),
            ),
            if (_saving) const LinearProgressIndicator(minHeight: 2),
            if (_message != null) ...[
              const SizedBox(height: 10),
              Text(
                _message!,
                style: TextStyle(
                  color: _isError
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: _saving ? null : widget.authService.signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHigh,
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                minimumSize: const Size(0, 50),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _AppearancePanel extends StatelessWidget {
  const _AppearancePanel({required this.settings});

  final AppearanceSettings? settings;

  @override
  Widget build(BuildContext context) {
    final settings = this.settings;
    if (settings == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => _AccountPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Appearance',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 5),
            Text(
              'Choose how My Finance looks on this device.',
              style: TextStyle(color: context.financeColors.mutedText),
            ),
            const SizedBox(height: 18),
            SegmentedButton<DisplayMode>(
              showSelectedIcon: false,
              segments: DisplayMode.values
                  .map(
                    (mode) => ButtonSegment(
                      value: mode,
                      label: Text(
                        mode.label,
                        maxLines: 1,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  )
                  .toList(),
              selected: {settings.displayMode},
              onSelectionChanged: (selected) =>
                  settings.setDisplayMode(selected.first),
            ),
            const SizedBox(height: 20),
            const Text(
              'Color theme',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 11),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 360 ? 2 : 3;
                final width =
                    (constraints.maxWidth - (columns - 1) * 8) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AccentTheme.values
                      .map(
                        (accent) => SizedBox(
                          width: width,
                          child: _AccentChoice(
                            accent: accent,
                            selected: settings.accentTheme == accent,
                            onTap: () => settings.setAccentTheme(accent),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            if (settings.isLoading) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(minHeight: 2),
            ],
            if (settings.loadError != null || settings.saveError != null) ...[
              const SizedBox(height: 12),
              Text(
                settings.saveError ?? settings.loadError!,
                style: TextStyle(
                  color: settings.saveError == null
                      ? context.financeColors.mutedText
                      : Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AccentChoice extends StatelessWidget {
  const _AccentChoice({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final AccentTheme accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.financeColors;
    return Semantics(
      button: true,
      selected: selected,
      label: '${accent.label} color theme',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.panel,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : colors.panelBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: accent.previewColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  accent.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.financeColors.panel,
      border: Border.all(color: context.financeColors.panelBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    child: child,
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: TextStyle(color: context.financeColors.mutedText),
          ),
        ),
        Expanded(child: Text(value, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}
