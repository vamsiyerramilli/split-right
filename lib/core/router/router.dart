import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../repositories/auth_repository.dart';
import '../../repositories/push_notification_repository.dart';
import '../../screens/account/account_screen.dart';
import '../../screens/account/change_phone_screen.dart';
import '../../screens/account/contacts_screen.dart';
import '../../screens/account/edit_profile_screen.dart';
import '../../screens/account/notification_prefs_screen.dart';
import '../../screens/auth/onboarding_screen.dart';
import '../../screens/auth/otp_screen.dart';
import '../../screens/auth/phone_entry_screen.dart';
import '../../screens/auth/welcome_screen.dart';
import '../../screens/contacts/add_contact_screen.dart';
import '../../screens/contacts/edit_contact_screen.dart';
import '../../screens/expense/add_expense_screen.dart';
import '../../screens/expense/edit_expense_screen.dart';
import '../../screens/expense/expense_detail_screen.dart';
import '../../models/settlement_context.dart';
import '../../screens/home/all_people_screen.dart';
import '../../screens/home/all_tags_screen.dart';
import '../../screens/home/home_screen.dart';
import '../../screens/home/person_detail_screen.dart';
import '../../screens/home/tag_detail_screen.dart';
import '../../screens/ledger/ledger_screen.dart';
import '../../screens/settlement/record_settlement_screen.dart';
import '../../core/widgets/v2_nav_bar.dart';
import '../../providers/contact_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/realtime_provider.dart';
import '../../providers/shell_provider.dart';

// ── Bottom-nav shell ──────────────────────────────────────────────────────────

class _AppShell extends ConsumerStatefulWidget {
  const _AppShell({required this.child});
  final Widget child;

  @override
  ConsumerState<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<_AppShell> {
  static const _primary = Color(0xFF61428A);
  bool _didInvalidate = false;

  @override
  void initState() {
    super.initState();
    _setupNotificationHandlers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInvalidate) {
      _didInvalidate = true;
      ref.invalidate(contactsProvider);
      ref.invalidate(sharesWithContextProvider);
      ref.invalidate(ledgerEntriesProvider);
    }
  }

  void _setupNotificationHandlers() {
    PushNotificationRepository().setupNotificationTapHandler((data) {
      if (!mounted) return;
      _handleNotificationTap(data);
    });
  }

  void _handleNotificationTap(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    final expenseId = data['expense_id'] as String?;
    final fromUserId = data['from_user_id'] as String?;
    final fromContactId = data['from_contact_id'] as String?;

    if (type == 'expense_split') {
      if (expenseId != null && expenseId.isNotEmpty) {
        context.push('/expense/$expenseId');
      } else if (fromContactId != null && fromContactId.isNotEmpty) {
        context.push('/person/$fromContactId');
      } else if (fromUserId != null && fromUserId.isNotEmpty) {
        context.push('/person/$fromUserId');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(realtimeProvider);
    final location = GoRouterState.of(context).uri.toString();
    final currentIndex =
        location.startsWith('/ledger') ? 1 : location.startsWith('/account') ? 2 : 0;

    return Scaffold(
      body: widget.child,
      floatingActionButton: FloatingActionButton(
        heroTag: 'shell-add-expense',
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/expense/new'),
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: V2NavBar(
        currentIndex: currentIndex,
        destinations: const [
          V2NavDestination(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: 'Home',
          ),
          V2NavDestination(
            icon: Icons.receipt_long_outlined,
            selectedIcon: Icons.receipt_long,
            label: 'Ledger',
          ),
          V2NavDestination(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: 'Account',
          ),
        ],
        onChanged: (i) {
          const roots = ['/', '/ledger', '/account'];
          if (i != currentIndex) {
            context.go(roots[i]);
          } else {
            final loc = GoRouterState.of(context).uri.toString();
            if (loc != roots[i]) context.go(roots[i]);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                ref
                    .read(tabResetSignalProvider.notifier)
                    .update((s) => s + 1);
              }
            });
          }
        },
      ),
    );
  }
}

// ── Shared-axis Z page transition helper ─────────────────────────────────────

Page<void> _scaledPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        SharedAxisTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          transitionType: SharedAxisTransitionType.scaled,
          child: child,
        ),
  );
}

// ── Auth refresh listenable ───────────────────────────────────────────────────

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

// ── Router provider ───────────────────────────────────────────────────────────

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _AuthChangeNotifier(
    Supabase.instance.client.auth.onAuthStateChange,
  );
  ref.onDispose(notifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final user = authRepository.getCurrentUser();
      final isAuthenticated = user != null;
      final location = state.uri.toString();
      final isAuthRoute = location.startsWith('/auth/');

      if (!isAuthenticated) {
        if (isAuthRoute) return null;
        return '/auth/phone';
      }

      if (location == '/auth/onboarding' || location == '/auth/welcome') {
        return null;
      }

      if (isAuthRoute) return '/auth/onboarding';

      // Authenticated users landing on an invite link go home
      if (location.startsWith('/invite/')) return '/';

      return null;
    },
    routes: [
      // ── Shell: tabs with bottom nav + FAB ──
      ShellRoute(
        builder: (context, state, child) => _AppShell(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/ledger',
            builder: (context, state) => const LedgerScreen(),
          ),
          GoRoute(
            path: '/account',
            builder: (context, state) => const AccountScreen(),
          ),
        ],
      ),

      // ── Auth screens (no bottom nav) ──
      GoRoute(
        path: '/auth/phone',
        pageBuilder: (context, state) => _scaledPage(state, const PhoneEntryScreen()),
      ),
      GoRoute(
        path: '/auth/otp',
        pageBuilder: (context, state) {
          final phone = state.uri.queryParameters['phone'] ?? '';
          return _scaledPage(state, OtpScreen(phone: phone));
        },
      ),
      GoRoute(
        path: '/auth/onboarding',
        pageBuilder: (context, state) => _scaledPage(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: '/auth/welcome',
        pageBuilder: (context, state) => _scaledPage(state, const WelcomeScreen()),
      ),

      // ── Full-screen routes (no bottom nav) ──
      GoRoute(
        path: '/person/:id',
        pageBuilder: (context, state) => _scaledPage(
          state,
          PersonDetailScreen(personId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/tag/:id',
        pageBuilder: (context, state) => _scaledPage(
          state,
          TagDetailScreen(tagId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/account/contacts',
        pageBuilder: (context, state) => _scaledPage(state, const ContactsScreen()),
      ),
      GoRoute(
        path: '/contacts/new',
        pageBuilder: (context, state) => _scaledPage(state, const AddContactScreen()),
      ),
      GoRoute(
        path: '/contacts/:id',
        redirect: (_, state) => '/person/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/contacts/:id/edit',
        pageBuilder: (context, state) => _scaledPage(
          state,
          EditContactScreen(contactId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/people/all',
        pageBuilder: (context, state) => _scaledPage(state, const AllPeopleScreen()),
      ),
      GoRoute(
        path: '/tags/all',
        pageBuilder: (context, state) => _scaledPage(state, const AllTagsScreen()),
      ),
      GoRoute(
        path: '/account/change-phone',
        pageBuilder: (context, state) => _scaledPage(state, const ChangePhoneScreen()),
      ),
      GoRoute(
        path: '/expense/new',
        pageBuilder: (context, state) => _scaledPage(state, const AddExpenseScreen()),
      ),
      GoRoute(
        path: '/expense/:id',
        pageBuilder: (context, state) => _scaledPage(
          state,
          ExpenseDetailScreen(expenseId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/expense/:id/edit',
        pageBuilder: (context, state) => _scaledPage(
          state,
          EditExpenseScreen(expenseId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/settle',
        redirect: (context, state) =>
            state.extra is SettlementContext ? null : '/',
        pageBuilder: (context, state) => _scaledPage(
          state,
          RecordSettlementScreen(context: state.extra as SettlementContext),
        ),
      ),
      GoRoute(
        path: '/account/edit-profile',
        pageBuilder: (context, state) => _scaledPage(state, const EditProfileScreen()),
      ),
      GoRoute(
        path: '/account/notifications',
        pageBuilder: (context, state) => _scaledPage(state, const NotificationPrefsScreen()),
      ),

      // ── Invite deep link ──
      GoRoute(
        path: '/invite/:referrerId',
        pageBuilder: (context, state) => _scaledPage(state, const _InviteLandingScreen()),
      ),
    ],
  );
});

// ── Invite landing screen ─────────────────────────────────────────────────────

class _InviteLandingScreen extends StatefulWidget {
  const _InviteLandingScreen();

  @override
  State<_InviteLandingScreen> createState() => _InviteLandingScreenState();
}

class _InviteLandingScreenState extends State<_InviteLandingScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go('/');
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(color: Color(0xFF61428A)),
      ),
    );
  }
}
