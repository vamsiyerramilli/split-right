import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../models/contact.dart';
import '../../providers/contact_provider.dart';

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  bool _searchActive = false;
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSearch() => setState(() => _searchActive = true);

  void _closeSearch() {
    setState(() {
      _searchActive = false;
      _query = '';
      _searchController.clear();
    });
  }

  List<Contact> _filter(List<Contact> contacts) {
    if (_query.isEmpty) return contacts;
    final q = _query.toLowerCase();
    return contacts.where((c) {
      final name = (c.resolvedName ?? '').toLowerCase();
      final phone = (c.phoneNumber ?? '').toLowerCase();
      return name.contains(q) || phone.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(contactsProvider);

    return Scaffold(
      appBar: _searchActive
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _closeSearch,
              ),
              title: TextField(
                controller: _searchController,
                autofocus: true,
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'Search contacts',
                  hintStyle: TextStyle(
                    fontSize: 16,
                    color: AppColors.generalText.withValues(alpha: 0.5),
                  ),
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              actions: [
                TextButton(
                  onPressed: _closeSearch,
                  child: const Text('Cancel'),
                ),
              ],
            )
          : AppBar(
              title: const Text('Contacts'),
              centerTitle: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.search_rounded),
                  tooltip: 'Search',
                  onPressed: _openSearch,
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/contacts/new'),
        child: const Icon(Icons.add_rounded),
      ),
      body: contactsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.only(top: 8),
          child: V2SkeletonList(count: 3),
        ),
        error: (err, _) => Center(
          child: Text(
            'Failed to load contacts.\n$err',
            textAlign: TextAlign.center,
          ),
        ),
        data: (contacts) {
          final filtered = _filter(contacts);

          if (contacts.isEmpty) {
            return V2EmptyState(
              icon: Icons.person_add_rounded,
              title: 'No contacts yet',
              subtitle: 'Add someone to start splitting expenses',
              actionLabel: 'Add contact',
              onAction: () => context.push('/contacts/new'),
            );
          }

          if (filtered.isEmpty) {
            return const V2EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No results',
              subtitle: 'Try a different name or number',
            );
          }

          final sorted = List<Contact>.from(filtered)
            ..sort((a, b) {
              final an = (a.resolvedName ?? '').toLowerCase();
              final bn = (b.resolvedName ?? '').toLowerCase();
              return an.compareTo(bn);
            });

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(contactsProvider.future),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: sorted.length,
              separatorBuilder: (context, index) =>
                  const Divider(height: 1, indent: 68),
              itemBuilder: (context, index) {
                final contact = sorted[index];
                return _ContactTile(
                  contact: contact,
                  onTap: () => context.push('/person/${contact.id}'),
                  onDelete: () => _confirmDelete(context, ref, contact),
                );
              },
            ),
          );
        },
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
            child: const Text('Delete',
                style: TextStyle(color: AppColors.negative)),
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
    final name = contact.resolvedName ?? '';

    return Dismissible(
      key: ValueKey(contact.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        color: AppColors.negative,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        onDelete();
        return false;
      },
      child: ListTile(
        onTap: onTap,
        leading: MonogramAvatar(
          displayName: name.isNotEmpty ? name : '?',
          size: 40,
        ),
        title: Text(
          name.isNotEmpty ? name : 'Unnamed contact',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: name.isNotEmpty
                ? AppColors.generalText
                : AppColors.generalText.withValues(alpha: 0.6),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: contact.phoneNumber != null
            ? Text(
                contact.phoneNumber!,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.generalText.withValues(alpha: 0.6),
                ),
              )
            : null,
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.border),
      ),
    );
  }
}
