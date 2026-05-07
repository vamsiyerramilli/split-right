import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../providers/auth_provider.dart';
import '../../repositories/invite_repository.dart';

const _primary = Color(0xFFFF850F);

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
      ),
      body: ListView(
        children: [
          // Profile header
          nameAsync.when(
            loading: () => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator(color: _primary))),
            error: (e, _) => const SizedBox.shrink(),
            data: (name) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: _primary,
                    child: Text(
                      name != null && name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    name ?? 'Your account',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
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
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: _primary),
                  )
                : const Icon(Icons.person_add_outlined),
            title: const Text('Invite a friend'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _inviteLoading ? null : _inviteFriend,
          ),
          const Divider(height: 1, indent: 56),

          // Sign out
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Sign out', style: TextStyle(color: Colors.red)),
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
                      child: const Text('Sign out', style: TextStyle(color: Colors.red)),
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
