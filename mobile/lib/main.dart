import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'auth/auth_controller.dart';
import 'screens/auth_screens.dart';
import 'screens/family_dashboard_screen.dart';
import 'screens/family_landing_screen.dart';
import 'screens/family_screen.dart';
import 'screens/family_search_screen.dart';
import 'screens/member_brand_sizes_screen.dart';
import 'screens/member_measurements_screen.dart';
import 'screens/member_notes_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'theme/familygrid_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(authController.initialize());
  runApp(const FamilygridApp());
}

final GoRouter _router = GoRouter(
  initialLocation: '/',
  refreshListenable: authController,
  errorBuilder: (context, state) => const _InvalidFamilyScreen(),
  redirect: (context, state) {
    if (!authController.initialized) return null;
    final path = state.matchedLocation;
    final isAuthPage = {
      '/login',
      '/signup',
      '/forgot-password',
      '/reset-password',
    }.contains(path);
    final isProtected = path == '/profile' ||
        path == '/settings' ||
        path == '/family' ||
        path.startsWith('/family/');
    if (!authController.isAuthenticated && isProtected) return '/login';
    if (authController.isAuthenticated &&
        (path == '/login' || path == '/signup')) {
      return '/family';
    }
    if (isAuthPage || path == '/' || isProtected) return null;
    return null;
  },
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/signup',
      builder: (context, state) => const SignupScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/reset-password',
      builder: (context, state) => ResetPasswordScreen(
        token: state.uri.queryParameters['token'] ?? '',
      ),
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/family',
      builder: (context, state) => const FamilyLandingScreen(),
    ),
    GoRoute(
      path: '/family/:familyId',
      builder: (context, state) {
        return _familyRoute(
          state,
          (familyId) => FamilyDashboardScreen(familyId: familyId),
        );
      },
    ),
    GoRoute(
      path: '/family/:familyId/members',
      builder: (context, state) => _familyRoute(
        state,
        (familyId) => FamilyScreen(familyId: familyId),
      ),
    ),
    GoRoute(
      path: '/family/:familyId/members/:memberId/measurements',
      builder: (context, state) => _memberMeasurementsRoute(state),
    ),
    GoRoute(
      path: '/family/:familyId/members/:memberId/sizes',
      builder: (context, state) => _memberBrandSizesRoute(state),
    ),
    GoRoute(
      path: '/family/:familyId/members/:memberId/notes',
      builder: (context, state) => _memberNotesRoute(state),
    ),
    GoRoute(
      path: '/family/:familyId/sizes',
      builder: (context, state) => _familyRoute(
        state,
        (familyId) => FamilyFeatureScreen(
          familyId: familyId,
          feature: FamilyFeature.sizes,
        ),
      ),
    ),
    GoRoute(
      path: '/family/:familyId/brands',
      builder: (context, state) => _familyRoute(
        state,
        (familyId) => FamilyFeatureScreen(
          familyId: familyId,
          feature: FamilyFeature.brands,
        ),
      ),
    ),
    GoRoute(
      path: '/family/:familyId/purchases',
      builder: (context, state) => _familyRoute(
        state,
        (familyId) => FamilyFeatureScreen(
          familyId: familyId,
          feature: FamilyFeature.purchases,
        ),
      ),
    ),
    GoRoute(
      path: '/family/:familyId/search',
      builder: (context, state) => _familyRoute(
        state,
        (familyId) => FamilySearchScreen(familyId: familyId),
      ),
    ),
  ],
);

Widget _familyRoute(
  GoRouterState state,
  Widget Function(int familyId) builder,
) {
  final familyId = int.tryParse(state.pathParameters['familyId'] ?? '');
  if (familyId == null || familyId <= 0) {
    return const _InvalidFamilyScreen();
  }
  return builder(familyId);
}

Widget _memberMeasurementsRoute(GoRouterState state) {
  final familyId = int.tryParse(state.pathParameters['familyId'] ?? '');
  final memberId = int.tryParse(state.pathParameters['memberId'] ?? '');
  if (familyId == null || familyId <= 0 || memberId == null || memberId <= 0) {
    return const _InvalidFamilyScreen();
  }
  return MemberMeasurementsScreen(
    familyId: familyId,
    memberId: memberId,
  );
}

Widget _memberBrandSizesRoute(GoRouterState state) {
  final familyId = int.tryParse(state.pathParameters['familyId'] ?? '');
  final memberId = int.tryParse(state.pathParameters['memberId'] ?? '');
  if (familyId == null || familyId <= 0 || memberId == null || memberId <= 0) {
    return const _InvalidFamilyScreen();
  }
  return MemberBrandSizesScreen(
    familyId: familyId,
    memberId: memberId,
  );
}

Widget _memberNotesRoute(GoRouterState state) {
  final familyId = int.tryParse(state.pathParameters['familyId'] ?? '');
  final memberId = int.tryParse(state.pathParameters['memberId'] ?? '');
  if (familyId == null || familyId <= 0 || memberId == null || memberId <= 0) {
    return const _InvalidFamilyScreen();
  }
  return MemberNotesScreen(
    familyId: familyId,
    memberId: memberId,
  );
}

class FamilygridApp extends StatelessWidget {
  const FamilygridApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: authController,
      builder: (context, _) => MaterialApp.router(
        title: 'Familygrid',
        theme: FamilygridTheme.light,
        darkTheme: FamilygridTheme.dark,
        themeMode: authController.themeMode,
        routerConfig: _router,
      ),
    );
  }
}

class _InvalidFamilyScreen extends StatelessWidget {
  const _InvalidFamilyScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('familygrid')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: FamilygridColors.mint,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.grid_view_rounded,
                        color: FamilygridColors.deepNavy,
                        size: 31,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'This family space isn’t in your grid.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Let’s take you back to your family’s home base.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => context.go('/'),
                      icon: const Icon(Icons.arrow_back_rounded),
                      label: const Text('Back to Familygrid'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
