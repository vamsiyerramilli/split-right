import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_provider.dart';
import '../../repositories/auth_repository.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tabResetSignalProvider, (prev, next) {
      if (prev == next) return;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
    final nameAsync = ref.watch(userNameProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final phone = authRepository.getCurrentUser()?.phone ?? '';

    final userName = nameAsync.valueOrNull ?? '';

    return Scaffold(
      body: ListView(
        controller: _scrollCtrl,
        children: [
          // ── Hero ──────────────────────────────────────────────────────────
          _Hero(userName: userName, phone: phone),

          const SizedBox(height: 8),

          // ── Settings rows ─────────────────────────────────────────────────
          ListTile(
            leading: Icon(Icons.person_outline_rounded),
            title: Text('Edit profile'),
            trailing: Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/edit-profile'),
          ),
          Divider(height: 1, indent: 56),

          ListTile(
            leading: Icon(Icons.people_outline_rounded),
            title: Text('Contacts'),
            trailing: Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/contacts'),
          ),
          Divider(height: 1, indent: 56),

          ListTile(
            leading: Icon(Icons.notifications_outlined),
            title: Text('Notification preferences'),
            trailing: Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/notifications'),
          ),
          Divider(height: 1, indent: 56),

          ListTile(
            leading: Icon(Icons.dark_mode_rounded),
            title: Text('Dark mode'),
            trailing: Switch(
              value: isDark,
              onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              activeThumbColor: AppColors.primary,
            ),
          ),

          Divider(height: 16, thickness: 1),

          // ── Sign out ──────────────────────────────────────────────────────
          ListTile(
            leading: Icon(Icons.logout_rounded,
                color: AppColors.negative),
            title: Text('Sign out',
                style: TextStyle(color: AppColors.negative)),
            iconColor: AppColors.negative,
            textColor: AppColors.negative,
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Sign out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: Text('Sign out',
                          style: TextStyle(color: AppColors.negative)),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await authRepository.signOut();
              }
            },
          ),
        ],
      ),
    );
  }
}

// ── Hero widget ───────────────────────────────────────────────────────────────

class _Hero extends StatelessWidget {
  const _Hero({required this.userName, required this.phone});

  final String userName;
  final String phone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [context.appHighlights, AppColors.primary],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
        children: [
          // Edit icon (top-right)
          Positioned(
            top: 4,
            right: 8,
            child: IconButton(
              icon: Icon(Icons.edit_rounded, color: Colors.white),
              onPressed: () => GoRouter.of(context).push('/account/edit-profile'),
            ),
          ),

          // Centred content
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MonogramAvatar(
                  displayName: userName.isNotEmpty ? userName : '?',
                  size: 80,
                ),
                const SizedBox(height: 8),
                Text(
                  userName.isNotEmpty ? userName : 'Your account',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    phone,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
