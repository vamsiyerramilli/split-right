import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../screens/auth/onboarding_screen.dart';
import '../../screens/auth/otp_screen.dart';
import '../../screens/auth/phone_entry_screen.dart';
import '../../screens/auth/welcome_screen.dart';

// ── Placeholder home screen ──────────────────────────────────────────────────

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: const Center(child: Text('Home')),
    );
  }
}

// ── Auth refresh listenable ──────────────────────────────────────────────────

/// Notifies GoRouter whenever auth state changes so the redirect runs again.
class _AuthChangeNotifier extends ChangeNotifier {
  _AuthChangeNotifier(Stream<AuthState> stream) {
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

// ── Router provider ──────────────────────────────────────────────────────────

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _AuthChangeNotifier(
    Supabase.instance.client.auth.onAuthStateChange,
  );
  ref.onDispose(notifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) async {
      final user = authRepository.getCurrentUser();
      final isAuthenticated = user != null;
      final location = state.uri.toString();

      final isAuthRoute = location.startsWith('/auth/');

      if (!isAuthenticated) {
        // Always allow auth routes when not signed in.
        if (isAuthRoute) return null;
        return '/auth/phone';
      }

      // Authenticated — check name.
      // Allow /auth/onboarding and /auth/welcome to pass through so the user
      // can complete the flow without being bounced in a loop.
      if (location == '/auth/onboarding' || location == '/auth/welcome') {
        return null;
      }

      // Fetch the name synchronously from the Riverpod cache if available,
      // or await it.
      String? name;
      try {
        name = await ref.read(userNameProvider.future);
      } catch (_) {
        name = null;
      }

      if (name == null || name.isEmpty) {
        return '/auth/onboarding';
      }

      // Authenticated and has name — if still on an auth route, send home.
      if (isAuthRoute) return '/';

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/auth/phone',
        builder: (context, state) => const PhoneEntryScreen(),
      ),
      GoRoute(
        path: '/auth/otp',
        builder: (context, state) {
          final phone = state.uri.queryParameters['phone'] ?? '';
          return OtpScreen(phone: phone);
        },
      ),
      GoRoute(
        path: '/auth/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
    ],
  );
});
