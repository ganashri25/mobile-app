import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../theme/familygrid_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _accountFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _displayNameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late Future<void> _loadFuture;
  UserProfile? _profile;
  UserSettings _settings = const UserSettings();

  bool _isSavingAccount = false;
  bool _isChangingPassword = false;
  bool _isUpdatingPreferences = false;
  bool _isDeletingAccount = false;

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _loadFuture = _loadData();
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final results = await Future.wait<Object>([
      authController.refreshProfile(),
      authController.refreshSettings(),
    ]);
    if (!mounted) return;
    final profile = results[0] as UserProfile;
    final settings = results[1] as UserSettings;
    setState(() {
      _profile = profile;
      _settings = settings;
      _displayNameController.text = profile.displayName;
    });
  }

  void _reload() {
    setState(() {
      _loadFuture = _loadData();
    });
  }

  bool get _isBusy =>
      _isSavingAccount ||
      _isChangingPassword ||
      _isUpdatingPreferences ||
      _isDeletingAccount;

  Future<void> _saveAccount() async {
    if (!_accountFormKey.currentState!.validate()) return;
    final nextName = _displayNameController.text.trim();
    setState(() => _isSavingAccount = true);
    try {
      final updated = await authController.updateProfile(nextName);
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _displayNameController.text = updated.displayName;
      });
      _showMessage('Account updated.');
    } on AuthApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not update your account. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingAccount = false);
    }
  }

  void _resetDisplayName() {
    final profile = _profile;
    if (profile == null) return;
    _displayNameController.text = profile.displayName;
    _accountFormKey.currentState?.validate();
    setState(() {});
  }

  Future<void> _changePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;
    setState(() => _isChangingPassword = true);
    try {
      final message = await authController.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _passwordFormKey.currentState?.reset();
      _reload();
      _showMessage(message);
    } on AuthApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not change your password. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isChangingPassword = false);
    }
  }

  Future<void> _updatePreferences({
    bool? notificationsEnabled,
    bool? emailNotifications,
    String? measurementUnit,
    String? themeMode,
    String? successMessage,
  }) async {
    final previous = _settings;
    setState(() {
      _isUpdatingPreferences = true;
      _settings = UserSettings(
        notificationsEnabled:
            notificationsEnabled ?? previous.notificationsEnabled,
        emailNotifications: emailNotifications ?? previous.emailNotifications,
        measurementUnit: measurementUnit ?? previous.measurementUnit,
        themeMode: themeMode ?? previous.themeMode,
        updatedAt: previous.updatedAt,
      );
    });
    try {
      final updated = await authController.updateSettings(
        notificationsEnabled: notificationsEnabled,
        emailNotifications: emailNotifications,
        measurementUnit: measurementUnit,
        themeMode: themeMode,
      );
      if (!mounted) return;
      setState(() => _settings = updated);
      if (successMessage != null) _showMessage(successMessage);
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() => _settings = previous);
      _showMessage(error.message);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _settings = previous);
      _showMessage(
        userFacingError(error, fallback: 'Could not save this setting. Please try again.'),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingPreferences = false);
    }
  }

  Future<void> _signOut() async {
    try {
      final warning = await authController.signOut();
      if (!mounted) return;
      context.go('/login');
      _showMessage(warning ?? 'You have signed out.');
    } on Exception catch (error) {
      if (!mounted) return;
      context.go('/login');
      _showMessage(
        userFacingError(error, fallback: 'Could not clear the saved session. Please try again.'),
      );
    }
  }

  Future<void> _confirmAndDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
          'This permanently deletes your account, active sessions, saved preferences, and any family spaces owned solely by you. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FamilygridColors.coral,
              foregroundColor: FamilygridColors.deepNavy,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDeletingAccount = true);
    try {
      await authController.deleteAccount();
      if (!mounted) return;
      context.go('/');
      _showMessage('Your account has been permanently deleted.');
    } on AuthApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not delete your account. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeletingAccount = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to family spaces',
          onPressed: () => context.go('/family'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Settings'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: _isBusy ? null : () => context.go('/profile'),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          IconButton(
            tooltip: 'Refresh settings',
            onPressed: _isBusy ? null : _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: _isDeletingAccount ? null : _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<void>(
          future: _loadFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                _profile == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError && _profile == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: FamilygridColors.coral,
                              size: 40,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'We couldn’t load your settings.',
                              style: Theme.of(context).textTheme.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              userFacingError(snapshot.error!),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _reload,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final profile = _profile;
            return LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding =
                    constraints.maxWidth > 700 ? 32.0 : 20.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    18,
                    horizontalPadding,
                    32,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_isUpdatingPreferences)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: LinearProgressIndicator(),
                            ),
                          // 1. Account
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Form(
                                key: _accountFormKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.manage_accounts_outlined,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Account',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge,
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _isBusy
                                              ? null
                                              : () => context.go('/profile'),
                                          child: const Text('View profile'),
                                        ),
                                      ],
                                    ),
                                    if (profile != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        '${profile.email}  ·  ID #${profile.id}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _displayNameController,
                                      maxLength: 80,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      decoration: const InputDecoration(
                                        labelText: 'Display name',
                                        prefixIcon: Icon(Icons.badge_outlined),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Enter a display name.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 8,
                                      children: [
                                        FilledButton.icon(
                                          onPressed: _isBusy
                                              ? null
                                              : _saveAccount,
                                          icon: _isSavingAccount
                                              ? const SizedBox.square(
                                                  dimension: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(Icons.save_outlined),
                                          label: Text(
                                            _isSavingAccount
                                                ? 'Saving…'
                                                : 'Save account',
                                          ),
                                        ),
                                        OutlinedButton(
                                          onPressed: _isBusy
                                              ? null
                                              : _resetDisplayName,
                                          child: const Text('Reset'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 2. Password
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Form(
                                key: _passwordFormKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.lock_outline_rounded,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Password',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Use at least 12 characters for your new password.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _currentPasswordController,
                                      obscureText: _obscureCurrent,
                                      decoration: InputDecoration(
                                        labelText: 'Current password',
                                        prefixIcon:
                                            const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          tooltip: _obscureCurrent
                                              ? 'Show password'
                                              : 'Hide password',
                                          onPressed: () => setState(
                                            () => _obscureCurrent =
                                                !_obscureCurrent,
                                          ),
                                          icon: Icon(
                                            _obscureCurrent
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Enter your current password.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _newPasswordController,
                                      obscureText: _obscureNew,
                                      decoration: InputDecoration(
                                        labelText: 'New password',
                                        prefixIcon:
                                            const Icon(Icons.lock_reset),
                                        suffixIcon: IconButton(
                                          tooltip: _obscureNew
                                              ? 'Show password'
                                              : 'Hide password',
                                          onPressed: () => setState(
                                            () => _obscureNew = !_obscureNew,
                                          ),
                                          icon: Icon(
                                            _obscureNew
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.length < 12) {
                                          return 'New password must be at least 12 characters.';
                                        }
                                        if (value ==
                                            _currentPasswordController.text) {
                                          return 'New password must be different from your current password.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _confirmPasswordController,
                                      obscureText: _obscureConfirm,
                                      decoration: InputDecoration(
                                        labelText: 'Confirm new password',
                                        prefixIcon: const Icon(
                                          Icons.verified_user_outlined,
                                        ),
                                        suffixIcon: IconButton(
                                          tooltip: _obscureConfirm
                                              ? 'Show password'
                                              : 'Hide password',
                                          onPressed: () => setState(
                                            () => _obscureConfirm =
                                                !_obscureConfirm,
                                          ),
                                          icon: Icon(
                                            _obscureConfirm
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value !=
                                            _newPasswordController.text) {
                                          return 'Passwords do not match.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: FilledButton.icon(
                                        onPressed: _isBusy
                                            ? null
                                            : _changePassword,
                                        icon: _isChangingPassword
                                            ? const SizedBox.square(
                                                dimension: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const Icon(Icons.key_rounded),
                                        label: Text(
                                          _isChangingPassword
                                              ? 'Updating…'
                                              : 'Update password',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 3. Notifications
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.notifications_outlined,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Notifications',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Push notifications'),
                                    subtitle: const Text(
                                      'Updates about family activity and saved sizes.',
                                    ),
                                    value: _settings.notificationsEnabled,
                                    onChanged: _isBusy
                                        ? null
                                        : (value) => _updatePreferences(
                                              notificationsEnabled: value,
                                              successMessage: value
                                                  ? 'Push notifications enabled.'
                                                  : 'Push notifications disabled.',
                                            ),
                                  ),
                                  const Divider(height: 1),
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Email notifications'),
                                    subtitle: const Text(
                                      'Account and security emails.',
                                    ),
                                    value: _settings.emailNotifications,
                                    onChanged: _isBusy
                                        ? null
                                        : (value) => _updatePreferences(
                                              emailNotifications: value,
                                              successMessage: value
                                                  ? 'Email notifications enabled.'
                                                  : 'Email notifications disabled.',
                                            ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 4. Units
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.straighten_rounded,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Measurement units',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Preferred unit used for family measurements.',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 14),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: SegmentedButton<String>(
                                      segments: const [
                                        ButtonSegment(
                                          value: 'cm',
                                          label: Text('Metric (cm)'),
                                          icon: Icon(Icons.square_foot_outlined),
                                        ),
                                        ButtonSegment(
                                          value: 'in',
                                          label: Text('Imperial (in)'),
                                          icon: Icon(Icons.straighten_outlined),
                                        ),
                                      ],
                                      selected: {_settings.measurementUnit},
                                      onSelectionChanged: _isBusy
                                          ? null
                                          : (selection) {
                                              final next = selection.first;
                                              if (next ==
                                                  _settings.measurementUnit) {
                                                return;
                                              }
                                              _updatePreferences(
                                                measurementUnit: next,
                                                successMessage:
                                                    'Measurement unit saved (${next.toUpperCase()}).',
                                              );
                                            },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 5. Theme
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.palette_outlined,
                                        color: colors.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Theme',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Choose how Familygrid looks on your device.',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 14),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: SegmentedButton<String>(
                                      segments: const [
                                        ButtonSegment(
                                          value: 'system',
                                          label: Text('System'),
                                          icon: Icon(
                                            Icons.brightness_auto_outlined,
                                          ),
                                        ),
                                        ButtonSegment(
                                          value: 'light',
                                          label: Text('Light'),
                                          icon: Icon(Icons.light_mode_outlined),
                                        ),
                                        ButtonSegment(
                                          value: 'dark',
                                          label: Text('Dark'),
                                          icon: Icon(Icons.dark_mode_outlined),
                                        ),
                                      ],
                                      selected: {_settings.themeMode},
                                      onSelectionChanged: _isBusy
                                          ? null
                                          : (selection) {
                                              final next = selection.first;
                                              if (next == _settings.themeMode) {
                                                return;
                                              }
                                              _updatePreferences(
                                                themeMode: next,
                                                successMessage:
                                                    'Theme updated to $next.',
                                              );
                                            },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 6. Delete Account
                          Card(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: FamilygridColors.coral
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Delete account',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? FamilygridColors.coral
                                              : const Color(0xFFB42318),
                                        ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Permanently delete your account, active sessions, saved preferences, and any family spaces owned solely by you. This cannot be undone.',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: FamilygridColors.coral,
                                      foregroundColor:
                                          FamilygridColors.deepNavy,
                                    ),
                                    onPressed: _isBusy
                                        ? null
                                        : _confirmAndDeleteAccount,
                                    icon: _isDeletingAccount
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: FamilygridColors.deepNavy,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.delete_forever_outlined,
                                          ),
                                    label: Text(
                                      _isDeletingAccount
                                          ? 'Deleting account…'
                                          : 'Delete account',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
