import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';
import '../theme/familygrid_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _displayNameController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late Future<UserProfile> _profileFuture;
  UserProfile? _loadedProfile;

  bool _isSavingProfile = false;
  bool _isChangingPassword = false;
  bool _isDeletingAccount = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<UserProfile> _loadProfile() async {
    final profile = await authController.refreshProfile();
    if (mounted) {
      _loadedProfile = profile;
      _displayNameController.text = profile.displayName;
    }
    return profile;
  }

  void _reload() {
    setState(() {
      _profileFuture = _loadProfile();
    });
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;
    final nextName = _displayNameController.text.trim();
    setState(() => _isSavingProfile = true);
    try {
      final updated = await authController.updateProfile(nextName);
      if (!mounted) return;
      setState(() {
        _loadedProfile = updated;
        _displayNameController.text = updated.displayName;
        _profileFuture = Future.value(updated);
      });
      _showMessage('Profile updated.');
    } on AuthApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          userFacingError(error, fallback: 'Could not update your profile. Please try again.'),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  void _resetDisplayName() {
    final profile = _loadedProfile;
    if (profile == null) return;
    _displayNameController.text = profile.displayName;
    _profileFormKey.currentState?.validate();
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
          'This permanently deletes your account, active sessions, and any family spaces owned solely by you. This action cannot be undone.',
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
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to family spaces',
          onPressed: () => context.go('/family'),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: (_isSavingProfile ||
                    _isChangingPassword ||
                    _isDeletingAccount)
                ? null
                : () => context.go('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: 'Refresh profile',
            onPressed: (_isSavingProfile ||
                    _isChangingPassword ||
                    _isDeletingAccount)
                ? null
                : _reload,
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
        child: FutureBuilder<UserProfile>(
          future: _profileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                _loadedProfile == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError && _loadedProfile == null) {
              return _ProfileErrorCard(
                message: userFacingError(snapshot.error!),
                onRetry: _reload,
              );
            }
            final profile = _loadedProfile ?? snapshot.data!;
            final initial = profile.displayName.trim().isEmpty
                ? '?'
                : profile.displayName.trim().substring(0, 1).toUpperCase();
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
                          Container(
                            padding: const EdgeInsets.all(22),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outline
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: FamilygridColors.mint,
                                  foregroundColor: FamilygridColors.deepNavy,
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'YOUR ACCOUNT',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: FamilygridColors.teal,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 1,
                                            ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        profile.displayName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        profile.email,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Account information',
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 12),
                                  _InfoRow(label: 'Email', value: profile.email),
                                  const SizedBox(height: 8),
                                  _InfoRow(
                                    label: 'Account ID',
                                    value: '#${profile.id}',
                                  ),
                                  if (profile.createdAt.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _InfoRow(
                                      label: 'Created',
                                      value: _formatDateTime(profile.createdAt),
                                    ),
                                  ],
                                  if (profile.updatedAt.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _InfoRow(
                                      label: 'Last updated',
                                      value: _formatDateTime(profile.updatedAt),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Form(
                                key: _profileFormKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Edit profile',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    const SizedBox(height: 12),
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
                                          onPressed: (_isSavingProfile ||
                                                  _isDeletingAccount)
                                              ? null
                                              : _saveProfile,
                                          icon: _isSavingProfile
                                              ? const SizedBox.square(
                                                  dimension: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(Icons.save_outlined),
                                          label: Text(
                                            _isSavingProfile
                                                ? 'Saving…'
                                                : 'Save profile',
                                          ),
                                        ),
                                        OutlinedButton(
                                          onPressed: (_isSavingProfile ||
                                                  _isDeletingAccount)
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
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Form(
                                key: _passwordFormKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Change password',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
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
                                        onPressed: (_isChangingPassword ||
                                                _isDeletingAccount)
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
                          OutlinedButton.icon(
                            onPressed: _isDeletingAccount ? null : _signOut,
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text('Sign out'),
                          ),
                          const SizedBox(height: 20),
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
                                    'Permanently delete your account, active sessions, and any family spaces owned solely by you. This cannot be undone.',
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
                                    onPressed: (_isSavingProfile ||
                                            _isChangingPassword ||
                                            _isDeletingAccount)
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: FamilygridColors.teal,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        Expanded(
          child: SelectableText(
            value,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ],
    );
  }
}

class _ProfileErrorCard extends StatelessWidget {
  const _ProfileErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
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
                    'We couldn’t load your profile.',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: onRetry,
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
}

String _formatDateTime(String raw) {
  final parsed = DateTime.tryParse(raw)?.toLocal();
  if (parsed == null) return raw;
  final date =
      '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  final time =
      '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
  return '$date $time';
}
