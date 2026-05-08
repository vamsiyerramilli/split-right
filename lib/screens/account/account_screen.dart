import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../repositories/invite_repository.dart';

const _primary = Color(0xFF61428A);

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _inviteLoading = false;

  Future<void> _inviteFriend() async {
    setState(() => _inviteLoading = true);
    try {
      final url = await InviteRepository().generateInviteUrl();
      if (!mounted) return;
      await Share.share(url, subject: 'Join me on SplitRight');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not generate invite link. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _inviteLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nameAsync = ref.watch(userNameProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
      ),
      body: ListView(
        children: [
          // Profile header
          nameAsync.when(
            loading: () => const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator(color: _primary))),
            error: (e, _) => const SizedBox.shrink(),
            data: (name) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.highlights,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 2),
                    ),
                    child: Center(
                      child: Text(
                        name != null && name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name ?? 'Your account',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      TextButton(
                        onPressed: () => context.push('/account/edit-profile'),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: _primary,
                        ),
                        child: const Text('Edit name'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          // Contacts
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('Contacts'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/account/contacts'),
          ),
          const Divider(height: 1, indent: 56),

          // Invite a friend
          ListTile(
            leading: _inviteLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: _primary),
                  )
                : const Icon(Icons.person_add_outlined),
            title: const Text('Invite a friend'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _inviteLoading ? null : _inviteFriend,
          ),
          const Divider(height: 1, indent: 56),

          // Notifications
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notifications'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/account/notifications'),
          ),
          const Divider(height: 1, indent: 56),

          // Dark mode
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Dark mode'),
            trailing: Switch(
              value: isDark,
              onChanged: (_) =>
                  ref.read(themeModeProvider.notifier).toggle(),
              activeThumbColor: _primary,
            ),
          ),
          const Divider(height: 1, indent: 56),

          // About
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final version = snapshot.hasData
                  ? 'Version ${snapshot.data!.version}'
                  : '';
              return ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('About'),
                subtitle: version.isNotEmpty ? Text(version) : null,
              );
            },
          ),
          const Divider(height: 1),

          // Sign out
          ListTile(
            leading: const Icon(Icons.logout, color: Color(0xFFD45248)),
            title: const Text('Sign out', style: TextStyle(color: Color(0xFFD45248))),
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
                          style: TextStyle(color: Color(0xFFD45248))),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await ref.read(authRepositoryProvider).signOut();
              }
            },
          ),
        ],
      ),
    );
  }
}
