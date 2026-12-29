import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_controller.dart';
import '../api/user_facing_error.dart';
import '../theme/familygrid_theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    try {
      final warning = await authController.signOut();
      if (!context.mounted) return;
      context.go('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(warning ?? 'You have signed out.')),
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      context.go('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
          userFacingError(
            error,
            fallback: 'Could not clear the saved session. Please try again.',
          ),
        )),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: authController,
      builder: (context, _) {
        final isSignedIn = authController.isAuthenticated;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: FamilygridColors.mint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.grid_view_rounded,
                    color: FamilygridColors.deepNavy,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'familygrid',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: isSignedIn
                ? [
                    if (MediaQuery.sizeOf(context).width >= 600)
                      TextButton.icon(
                        onPressed: () => context.go('/family'),
                        icon: const Icon(Icons.people_alt_outlined),
                        label: const Text('My families'),
                        style: TextButton.styleFrom(
                          foregroundColor:
                              Theme.of(context).colorScheme.primary,
                          textStyle:
                              const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      )
                    else
                      IconButton(
                        tooltip: 'My families',
                        onPressed: () => context.go('/family'),
                        icon: const Icon(Icons.people_alt_outlined),
                      ),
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
                      onPressed: () => _signOut(context),
                      icon: const Icon(Icons.logout_rounded),
                    ),
                    const SizedBox(width: 8),
                  ]
                : null,
          ),
          body: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontalPadding =
                    constraints.maxWidth > 700 ? 32.0 : 20.0;
                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    18,
                    horizontalPadding,
                    36,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: EdgeInsets.all(
                              constraints.maxWidth > 700 ? 34 : 24,
                            ),
                            decoration: BoxDecoration(
                              color: FamilygridColors.deepNavy,
                              borderRadius: BorderRadius.circular(26),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: FamilygridColors.mint,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    'A LITTLE CLOSER, EVERY DAY',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: FamilygridColors.deepNavy,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 1,
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                                Text(
                                  'Your family, in sync.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        color: FamilygridColors.cream,
                                        fontSize: constraints.maxWidth > 700
                                            ? 42
                                            : 34,
                                        height: 1.12,
                                      ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'One welcoming space for the people, plans and little moments that make a family.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyLarge
                                      ?.copyWith(color: FamilygridColors.cream),
                                ),
                                const SizedBox(height: 22),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: () => context.go(
                                        isSignedIn ? '/family' : '/signup',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: FamilygridColors.mint,
                                        foregroundColor:
                                            FamilygridColors.deepNavy,
                                        minimumSize: const Size(48, 54),
                                      ),
                                      icon: Icon(
                                        isSignedIn
                                            ? Icons.people_alt_outlined
                                            : Icons.arrow_forward_rounded,
                                        size: 19,
                                      ),
                                      label: Text(
                                        isSignedIn
                                            ? 'Open your family spaces'
                                            : 'Get Started',
                                      ),
                                    ),
                                    if (!isSignedIn)
                                      OutlinedButton.icon(
                                        onPressed: () => context.go('/login'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              FamilygridColors.cream,
                                          side: const BorderSide(
                                            color: FamilygridColors.mint,
                                          ),
                                          minimumSize: const Size(48, 54),
                                        ),
                                        icon: const Icon(
                                          Icons.login_rounded,
                                          size: 19,
                                        ),
                                        label: const Text('Login'),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: FamilygridColors.cream,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.home_rounded,
                                            color: FamilygridColors.teal,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'A PLACE TO BEGIN',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    color:
                                                        FamilygridColors.teal,
                                                    fontWeight: FontWeight.w600,
                                                    letterSpacing: 1,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Make room for your people.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge
                                            ?.copyWith(
                                              color: FamilygridColors.deepNavy,
                                            ),
                                      ),
                                      const SizedBox(height: 7),
                                      Text(
                                        'Create a family space and add the people who belong in it.',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: FamilygridColors.deepNavy,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 30),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: FamilygridColors.mint,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(
                                  Icons.people_alt_rounded,
                                  color: FamilygridColors.deepNavy,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'A SPACE THAT FEELS LIKE YOURS',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: FamilygridColors.teal,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 1,
                                          ),
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      'Together is a lovely place to be.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    const SizedBox(height: 7),
                                    Text(
                                      'Start with your family. Keep the people and plans that matter close at hand.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
