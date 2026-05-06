import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/auth_provider.dart' show authRepositoryProvider;
import '../../repositories/auth_repository.dart';
import '../../screens/account/contacts_screen.dart';
import '../../screens/auth/onboarding_screen.dart';
import '../../screens/auth/otp_screen.dart';
import '../../screens/auth/phone_entry_screen.dart';
import '../../screens/auth/welcome_screen.dart';
import '../../screens/contacts/add_contact_screen.dart';
import '../../screens/contacts/contact_detail_screen.dart';
import '../../screens/expense/add_expense_screen.dart';
import '../../screens/expense/edit_expense_screen.dart';
import '../../screens/expense/expense_detail_screen.dart';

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
            icon: const Icon(Icons.people_outline),
            tooltip: 'Contacts',
            onPressed: () => context.push('/account/contacts'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: const Center(child: Text('Home')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFFFF850F),
        foregroundColor: Colors.white,
        onPressed: () => context.push('/expense/new'),
        child: const Icon(Icons.add),
      ),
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
    // Synchronous redirect — no async to avoid race conditions with Supabase
    // emitting multiple auth events on startup. Name check is handled by
    // OnboardingScreen.initState (auto-skips to home if name already set).
    redirect: (context, state) {
      final user = authRepository.getCurrentUser();
      final isAuthenticated = user != null;
      final location = state.uri.toString();
      final isAuthRoute = location.startsWith('/auth/');

      if (!isAuthenticated) {
        if (isAuthRoute) return null;
        return '/auth/phone';
      }

      // Let onboarding and welcome complete their flow without interference.
      if (location == '/auth/onboarding' || location == '/auth/welcome') {
        return null;
      }

      // Authenticated user on a phone/otp route — send to onboarding.
      // OnboardingScreen.initState will auto-skip to home if name is set.
      if (isAuthRoute) return '/auth/onboarding';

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
      GoRoute(
        path: '/account/contacts',
        builder: (context, state) => const ContactsScreen(),
      ),
      GoRoute(
        path: '/contacts/new',
        builder: (context, state) => const AddContactScreen(),
      ),
      GoRoute(
        path: '/contacts/:id',
        builder: (context, state) => ContactDetailScreen(
          contactId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/expense/new',
        builder: (context, state) => const AddExpenseScreen(),
      ),
      GoRoute(
        path: '/expense/:id',
        builder: (context, state) => ExpenseDetailScreen(
          expenseId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/expense/:id/edit',
        builder: (context, state) => EditExpenseScreen(
          expenseId: state.pathParameters['id']!,
        ),
      ),
    ],
  );
});
