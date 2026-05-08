import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../models/contact.dart';
import '../../providers/contact_provider.dart';

class ContactDetailScreen extends ConsumerStatefulWidget {
  const ContactDetailScreen({super.key, required this.contactId});

  final String contactId;

  @override
  ConsumerState<ContactDetailScreen> createState() =>
      _ContactDetailScreenState();
}

class _ContactDetailScreenState
    extends ConsumerState<ContactDetailScreen> {
  static const _primary = Color(0xFF61428A);

  // Inline name editing
  bool _editingName = false;
  final _nameController = TextEditingController();
  bool _savingName = false;

  // Inline phone editing
  bool _editingPhone = false;
  final _phoneController = TextEditingController();
  bool _savingPhone = false;

  // Link flow
  final _linkIdController = TextEditingController();
  bool _linking = false;
  String? _linkError;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _linkIdController.dispose();
    super.dispose();
  }

  Contact? _findContact(List<Contact> contacts) {
    try {
      return contacts.firstWhere((c) => c.id == widget.contactId);
    } catch (_) {
      return null;
    }
  }

  // ── Name editing ────────────────────────────────────────────────────────────

  void _startEditingName(Contact contact) {
    _nameController.text = contact.displayName ?? '';
    setState(() => _editingName = true);
  }

  Future<void> _saveName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) return;

    setState(() => _savingName = true);
    try {
      await ref.read(contactsProvider.notifier).updateDisplayName(
            contactId: widget.contactId,
            displayName: newName,
          );
      if (mounted) setState(() => _editingName = false);
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  // ── Phone editing ────────────────────────────────────────────────────────────

  void _startEditingPhone(Contact contact) {
    _phoneController.text = contact.phoneNumber ?? '';
    setState(() => _editingPhone = true);
  }

  Future<void> _savePhone() async {
    final newPhone = _phoneController.text.trim();
    if (newPhone.isEmpty) return;
    setState(() => _savingPhone = true);
    try {
      await ref.read(contactsProvider.notifier).updatePhoneNumber(
            contactId: widget.contactId,
            phoneNumber: newPhone,
          );
      if (mounted) setState(() => _editingPhone = false);
    } finally {
      if (mounted) setState(() => _savingPhone = false);
    }
  }

  // ── Link contact ────────────────────────────────────────────────────────────

  Future<void> _linkContact(Contact contact) async {
    final linkedUserId = _linkIdController.text.trim();
    if (linkedUserId.isEmpty) {
      setState(() => _linkError = 'Please enter a user ID.');
      return;
    }

    setState(() {
      _linking = true;
      _linkError = null;
    });

    try {
      final repo = ref.read(contactsRepositoryProvider);
      await repo.linkContact(
        contactId: contact.id,
        linkedUserId: linkedUserId,
      );
      // Refresh the full list so the linked user name is resolved.
      ref.invalidate(contactsProvider);
      if (mounted) {
        _linkIdController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Contact linked successfully.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _linkError = e.toString());
    } finally {
      if (mounted) setState(() => _linking = false);
    }
  }

  // ── Delete contact ──────────────────────────────────────────────────────────

  Future<void> _confirmDelete(Contact contact) async {
    final name = contact.resolvedName ?? 'this contact';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete contact'),
        content: Text('Remove $name from your contacts? This cannot be undone.'),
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

    if (confirmed == true && mounted) {
      await ref
          .read(contactsProvider.notifier)
          .deleteContact(contact.id);
      if (mounted) context.pop();
    }
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(contactsProvider);

    return contactsAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator(color: _primary)),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Color(0xFFD45248)),
                const SizedBox(height: 12),
                Text('Failed to load', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('$err', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => ref.refresh(contactsProvider),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (contacts) {
        final contact = _findContact(contacts);
        if (contact == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Contact')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person_off_outlined, size: 56, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    'Contact not found',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => context.pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Go back'),
                  ),
                ],
              ),
            ),
          );
        }
        return _buildScaffold(contact);
      },
    );
  }

  Widget _buildScaffold(Contact contact) {
    return Scaffold(
      appBar: AppBar(
        title: Text(contact.resolvedName ?? 'Unnamed contact'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete contact',
            onPressed: () => _confirmDelete(contact),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        children: [
          // ── Balance placeholder ────────────────────────────────────────
          _SectionCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Balance',
                  style: TextStyle(
                    color: Color(0x991A1A1A),
                    fontSize: 14,
                  ),
                ),
                const Text(
                  '₹0.00',
                  style: TextStyle(
                    color: Color(0x661A1A1A),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Name section ───────────────────────────────────────────────
          if (!contact.isLinked) ...[
            _SectionHeader(
              label: 'Name',
              trailing: !_editingName
                  ? IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      color: _primary,
                      onPressed: () => _startEditingName(contact),
                    )
                  : null,
            ),
            const SizedBox(height: 8),
            _SectionCard(
              child: _editingName
                  ? Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            autofocus: true,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Enter a name',
                            ),
                          ),
                        ),
                        if (_savingName)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else ...[
                          TextButton(
                            onPressed: () =>
                                setState(() => _editingName = false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: _saveName,
                            child: Text(
                              'Save',
                              style: TextStyle(color: _primary),
                            ),
                          ),
                        ],
                      ],
                    )
                  : Text(
                      contact.displayName ?? 'Not set',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF1A1A1A),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
          ] else ...[
            _SectionHeader(label: 'Name'),
            const SizedBox(height: 8),
            _SectionCard(
              child: Text(
                contact.linkedUserName ?? 'Unknown',
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF1A1A1A),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ── Phone section ──────────────────────────────────────────────
          _SectionHeader(
            label: 'Phone number',
            trailing: !_editingPhone
                ? IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    color: _primary,
                    onPressed: () => _startEditingPhone(contact),
                  )
                : null,
          ),
          const SizedBox(height: 8),
          _SectionCard(
            child: _editingPhone
                ? Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _phoneController,
                          autofocus: true,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: '+91XXXXXXXXXX',
                          ),
                        ),
                      ),
                      if (_savingPhone)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else ...[
                        TextButton(
                          onPressed: () => setState(() => _editingPhone = false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: _savePhone,
                          child: Text('Save', style: TextStyle(color: _primary)),
                        ),
                      ],
                    ],
                  )
                : Text(
                    contact.phoneNumber ?? 'Not set',
                    style: TextStyle(
                      fontSize: 16,
                      color: contact.phoneNumber != null
                          ? const Color(0xFF1A1A1A)
                          : const Color(0x661A1A1A),
                    ),
                  ),
          ),
          const SizedBox(height: 16),

          // ── Link status section ────────────────────────────────────────
          _buildLinkStatus(contact),
        ],
      ),
    );
  }

  Widget _buildLinkStatus(Contact contact) {
    if (contact.isLinked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeader(label: 'Link status'),
          const SizedBox(height: 8),
          _SectionCard(
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined,
                    color: Color(0xFF5A9E5D), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Linked to SplitRight',
                        style: TextStyle(
                          color: Color(0xFF5A9E5D),
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      if (contact.linkedUserName != null)
                        Text(
                          contact.linkedUserName!,
                          style: const TextStyle(
                            color: Color(0x991A1A1A),
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (contact.phoneNumber == null) return const SizedBox.shrink();

    // Not linked, has phone — show the link flow.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(label: 'Link status'),
        const SizedBox(height: 8),
        _SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Not on SplitRight yet',
                style: TextStyle(
                  color: Color(0x991A1A1A),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              // Temporary: let user enter the linked user's UUID directly.
              TextField(
                controller: _linkIdController,
                decoration: InputDecoration(
                  labelText: 'User ID (temporary)',
                  hintText: 'Enter the user\'s UUID',
                  filled: true,
                  fillColor: AppColors.highlights,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: Color(0xFFE0D8D0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                        const BorderSide(color: Color(0xFFE0D8D0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                        color: Color(0xFF61428A), width: 1.5),
                  ),
                ),
                onChanged: (_) => setState(() => _linkError = null),
              ),
              if (_linkError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _linkError!,
                  style: TextStyle(
                      color: Color(0xFFD45248), fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed:
                      _linking ? null : () => _linkContact(contact),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnDark,
                    disabledBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.4),
                    disabledForegroundColor: AppColors.textOnDark,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _linking
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Find & link'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Shared UI components ──────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0x991A1A1A),
            letterSpacing: 0.5,
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0D8D0)),
      ),
      child: child,
    );
  }
}
