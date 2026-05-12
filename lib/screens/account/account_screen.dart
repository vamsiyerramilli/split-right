import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../repositories/auth_repository.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameAsync = ref.watch(userNameProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final phone = authRepository.getCurrentUser()?.phone ?? '';

    final userName = nameAsync.valueOrNull ?? '';

    return Scaffold(
      body: ListView(
        children: [
          // ── Hero ──────────────────────────────────────────────────────────
          _Hero(userName: userName, phone: phone),

          const SizedBox(height: 8),

          // ── Settings rows ─────────────────────────────────────────────────
          ListTile(
            leading: const Icon(Icons.person_outline_rounded),
            title: const Text('Edit profile'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/edit-profile'),
          ),
          const Divider(height: 1, indent: 56),

          ListTile(
            leading: const Icon(Icons.people_outline_rounded),
            title: const Text('Contacts'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/contacts'),
          ),
          const Divider(height: 1, indent: 56),

          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notification preferences'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.push('/account/notifications'),
          ),
          const Divider(height: 1, indent: 56),

          ListTile(
            leading: const Icon(Icons.dark_mode_rounded),
            title: const Text('Dark mode'),
            trailing: Switch(
              value: isDark,
              onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              activeThumbColor: AppColors.primary,
            ),
          ),

          const Divider(height: 16, thickness: 1),

          // ── Sign out ──────────────────────────────────────────────────────
          ListTile(
            leading: const Icon(Icons.logout_rounded,
                color: AppColors.negative),
            title: const Text('Sign out',
                style: TextStyle(color: AppColors.negative)),
            iconColor: AppColors.negative,
            textColor: AppColors.negative,
            onTap: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign out?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Sign out',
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
      constraints: const BoxConstraints(minHeight: 180),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.highlights, AppColors.primary],
        ),
      ),
      child: Stack(
        children: [
          // Edit icon (top-right)
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
              onPressed: () => GoRouter.of(context).push('/account/edit-profile'),
            ),
          ),

          // Centred content
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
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
                  style: const TextStyle(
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
    );
  }
}
