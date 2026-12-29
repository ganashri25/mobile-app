import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/family_api.dart';
import '../api/user_facing_error.dart';
import '../auth/auth_controller.dart';

class FamilyLandingScreen extends StatefulWidget {
  const FamilyLandingScreen({super.key});

  @override
  State<FamilyLandingScreen> createState() => _FamilyLandingScreenState();
}

class _FamilyLandingScreenState extends State<FamilyLandingScreen> {
  final _api = FamilyApi();
  final _name = TextEditingController();
  late Future<List<FamilySummary>> _families;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _families = _loadFamilies();
  }

  Future<List<FamilySummary>> _loadFamilies() async {
    final token = authController.token;
    if (token == null) {
      throw StateError('Sign in before loading your family spaces.');
    }
    try {
      return await _api.getFamilies(token);
    } on AuthApiException catch (error) {
      if (error.statusCode == 401) {
        await authController.clearExpiredSession();
      }
      rethrow;
    }
  }

  void _reload() {
    setState(() {
      _error = null;
      _families = _loadFamilies();
    });
  }

  Future<void> _createFamily() async {
    final token = authController.token;
    final name = _name.text.trim();
    if (token == null) return;
    if (name.isEmpty) {
      setState(() => _error = 'Enter a family name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final family = await _api.createFamily(token, name);
      if (mounted) context.go('/family/${family.id}');
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _error = userFacingError(
            error,
            fallback: 'Could not create your family. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    try {
      final warning = await authController.signOut();
      if (!mounted) return;
      context.go('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(warning ?? 'You have signed out.')),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      context.go('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(
                  userFacingError(
                    error,
                    fallback: 'Could not clear the saved session. Please try again.',
                  ),
                )),
      );
    }
  }

  @override
  void dispose() {
    _api.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Your families'),
          actions: [
            IconButton(
              tooltip: 'Profile',
              onPressed: () => context.go('/profile'),
              icon: const Icon(Icons.person_outline_rounded),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.go('/settings'),
              icon: const Icon(Icons.settings_outlined),
            ),
            IconButton(
              tooltip: 'Sign out',
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: FutureBuilder<List<FamilySummary>>(
            future: _families,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _LandingMessage(
                  message: userFacingError(snapshot.error!),
                  actionLabel: 'Try again',
                  onPressed: _reload,
                  isError: true,
                );
              }
              final families = snapshot.data ?? const <FamilySummary>[];
              if (families.isEmpty) {
                return _CreateFamilyForm(
                  nameController: _name,
                  busy: _busy,
                  error: _error,
                  onCreate: _createFamily,
                );
              }
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Choose a family space to continue.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 15),
                  for (final family in families)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.people_alt_rounded),
                        title: Text(family.name),
                        trailing: const Icon(Icons.arrow_forward_rounded),
                        onTap: () => context.go('/family/${family.id}'),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
}

class _CreateFamilyForm extends StatelessWidget {
  const _CreateFamilyForm({
    required this.nameController,
    required this.busy,
    required this.error,
    required this.onCreate,
  });

  final TextEditingController nameController;
  final bool busy;
  final String? error;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Create your first family space',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your account is ready. Give your family space a name to continue.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 17),
                    TextField(
                      controller: nameController,
                      maxLength: 120,
                      decoration:
                          const InputDecoration(labelText: 'Family name'),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      _LandingMessage(message: error!, isError: true),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: busy ? null : onCreate,
                      child: Text(busy ? 'Creating…' : 'Create family'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _LandingMessage extends StatelessWidget {
  const _LandingMessage({
    required this.message,
    this.actionLabel,
    this.onPressed,
    this.isError = false,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onPressed;
  final bool isError;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isError
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.primary,
                ),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 14),
                FilledButton(onPressed: onPressed, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      );
}
