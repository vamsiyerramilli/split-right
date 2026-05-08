import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../models/contact.dart';
import '../../providers/contact_provider.dart';
import 'import_contacts_screen.dart';

class ContactsScreen extends ConsumerWidget {
  const ContactsScreen({super.key});

  static const _primary = Color(0xFF61428A);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contactsAsync = ref.watch(contactsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Import from phone',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ImportContactsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add contact',
            onPressed: () => context.push('/contacts/new'),
          ),
        ],
      ),
      body: contactsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Failed to load contacts.\n$err',
            textAlign: TextAlign.center,
          ),
        ),
        data: (contacts) => contacts.isEmpty
            ? _EmptyState(
                onAdd: () => context.push('/contacts/new'),
              )
            : RefreshIndicator(
                color: _primary,
                onRefresh: () => ref.refresh(contactsProvider.future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: contacts.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1, indent: 72),
                  itemBuilder: (context, index) {
                    final contact = contacts[index];
                    return _ContactTile(
                      contact: contact,
                      onTap: () =>
                          context.push('/contacts/${contact.id}'),
                      onDelete: () =>
                          _confirmDelete(context, ref, contact),
                    );
                  },
                ),
              ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Contact contact,
  ) async {
    final name = contact.resolvedName ?? 'this contact';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete contact'),
        content: Text('Remove $name from your contacts?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child:
                const Text('Delete', style: TextStyle(color: Color(0xFFD45248))),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(contactsProvider.notifier).deleteContact(contact.id);
    }
  }
}

// ── Individual contact row ────────────────────────────────────────────────────

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.contact,
    required this.onTap,
    required this.onDelete,
  });

  final Contact contact;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final resolvedName = contact.resolvedName;
    final initial =
        resolvedName != null && resolvedName.isNotEmpty ? resolvedName[0].toUpperCase() : '?';

    return Dismissible(
      key: ValueKey(contact.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        color: Color(0xFFD45248),
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        onDelete();
        // Return false so Dismissible doesn't handle the removal itself —
        // the provider update will trigger a rebuild.
        return false;
      },
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: AppColors.highlights,
          foregroundColor: AppColors.primary,
          child: Text(
            initial,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        title: resolvedName != null
            ? Text(
                resolvedName,
                style: const TextStyle(
                  color: Color(0xFF1A1A1A),
                  fontWeight: FontWeight.w500,
                ),
              )
            : const Text(
                'Unnamed contact',
                style: TextStyle(color: Color(0x991A1A1A)),
              ),
        subtitle: _buildSubtitle(context),
        trailing: const Icon(Icons.chevron_right, color: Color(0x661A1A1A)),
      ),
    );
  }

  Widget? _buildSubtitle(BuildContext context) {
    final parts = <Widget>[];

    if (contact.phoneNumber != null) {
      parts.add(
        Text(
          contact.phoneNumber!,
          style: const TextStyle(color: Color(0x991A1A1A), fontSize: 13),
        ),
      );
    }

    if (contact.isLinked) {
      parts.add(
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.highlights,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary),
          ),
          child: Text(
            'Linked',
            style: TextStyle(
              color: Color(0xFF5A9E5D),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    if (parts.isEmpty) return null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: parts,
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  static const _primary = Color(0xFF61428A);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline,
              size: 64,
              color: _primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            const Text(
              'No contacts yet. Add one to start splitting.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0x991A1A1A),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: onAdd,
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                    horizontal: 32, vertical: 14),
              ),
              child: const Text(
                'Add contact',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
