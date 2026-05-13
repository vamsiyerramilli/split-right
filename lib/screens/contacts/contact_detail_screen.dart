import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../models/contact.dart';
import '../../providers/contact_provider.dart';

class ContactDetailScreen extends ConsumerStatefulWidget {
  const ContactDetailScreen({super.key, required this.contactId});

  final String contactId;

  @override
  ConsumerState<ContactDetailScreen> createState() =>
      _ContactDetailScreenState();
}

class _ContactDetailScreenState extends ConsumerState<ContactDetailScreen> {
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

  Future<void> _confirmDelete(Contact contact) async {
    final name = contact.resolvedName ?? 'this contact';
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Delete contact?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.generalText,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Remove $name from your contacts? This cannot be undone.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.generalText.withValues(alpha: 0.6),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            V2DestructiveButton(
              label: 'Delete',
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
            const SizedBox(height: 12),
            V2TextButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(contactsProvider.notifier).deleteContact(contact.id);
      if (mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(contactsProvider);

    return contactsAsync.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_rounded,
                    size: 48, color: AppColors.negative),
                const SizedBox(height: 12),
                Text('Failed to load',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('$err',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.generalText.withValues(alpha: 0.6))),
                const SizedBox(height: 20),
                V2PrimaryButton(
                  label: 'Retry',
                  onPressed: () => ref.refresh(contactsProvider),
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
            backgroundColor: AppColors.surface,
            appBar: AppBar(title: const Text('Contact')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person_off_rounded,
                      size: 56,
                      color: AppColors.generalText.withValues(alpha: 0.3)),
                  const SizedBox(height: 12),
                  Text(
                    'Contact not found',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 20),
                  V2PrimaryButton(
                    label: 'Go back',
                    onPressed: () => context.pop(),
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
    final name = contact.resolvedName ?? 'Unnamed contact';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(name),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── Hero ──────────────────────────────────────────────────────────
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.highlights, AppColors.primary],
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Column(
                children: [
                  MonogramAvatar(displayName: name, size: 64),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (contact.isLinked) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.verified_rounded,
                            size: 14,
                            color: Colors.white.withValues(alpha: 0.8)),
                        const SizedBox(width: 4),
                        Text(
                          'On SplitRight',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ── Fields ────────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name
                  const _SectionLabel('Name'),
                  const SizedBox(height: 8),
                  _SectionCard(
                    trailing: !contact.isLinked && !_editingName
                        ? IconButton(
                            icon: const Icon(Icons.edit_rounded, size: 18),
                            color: AppColors.primary,
                            onPressed: () => _startEditingName(contact),
                          )
                        : null,
                    child: _editingName
                        ? Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _nameController,
                                  autofocus: true,
                                  textCapitalization:
                                      TextCapitalization.words,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      color: AppColors.generalText),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    hintText: 'Enter a name',
                                    hintStyle: TextStyle(
                                      color: AppColors.generalText
                                          .withValues(alpha: 0.4),
                                    ),
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              if (_savingName)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary),
                                )
                              else ...[
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _editingName = false),
                                  child: Text('Cancel',
                                      style: TextStyle(
                                          color: AppColors.generalText
                                              .withValues(alpha: 0.6))),
                                ),
                                TextButton(
                                  onPressed: _saveName,
                                  child: const Text('Save',
                                      style: TextStyle(
                                          color: AppColors.primary)),
                                ),
                              ],
                            ],
                          )
                        : Text(
                            contact.isLinked
                                ? (contact.linkedUserName ?? 'Unknown')
                                : (contact.displayName ?? 'Not set'),
                            style: const TextStyle(
                              fontSize: 16,
                              color: AppColors.generalText,
                            ),
                          ),
                  ),

                  const SizedBox(height: 20),

                  // Phone
                  const _SectionLabel('Phone number'),
                  const SizedBox(height: 8),
                  _SectionCard(
                    trailing: !_editingPhone
                        ? IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            color: AppColors.primary,
                            onPressed: () => _startEditingPhone(contact),
                          )
                        : null,
                    child: _editingPhone
                        ? Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _phoneController,
                                  autofocus: true,
                                  keyboardType: TextInputType.phone,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      color: AppColors.generalText),
                                  decoration: InputDecoration(
                                    border: InputBorder.none,
                                    hintText: '+91XXXXXXXXXX',
                                    hintStyle: TextStyle(
                                      color: AppColors.generalText
                                          .withValues(alpha: 0.4),
                                    ),
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              if (_savingPhone)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary),
                                )
                              else ...[
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _editingPhone = false),
                                  child: Text('Cancel',
                                      style: TextStyle(
                                          color: AppColors.generalText
                                              .withValues(alpha: 0.6))),
                                ),
                                TextButton(
                                  onPressed: _savePhone,
                                  child: const Text('Save',
                                      style: TextStyle(
                                          color: AppColors.primary)),
                                ),
                              ],
                            ],
                          )
                        : Text(
                            contact.phoneNumber ?? 'Not set',
                            style: TextStyle(
                              fontSize: 16,
                              color: contact.phoneNumber != null
                                  ? AppColors.generalText
                                  : AppColors.generalText
                                      .withValues(alpha: 0.4),
                            ),
                          ),
                  ),

                  const SizedBox(height: 20),

                  // Link status
                  _buildLinkStatus(contact),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkStatus(Contact contact) {
    if (contact.isLinked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel('Link status'),
          const SizedBox(height: 8),
          _SectionCard(
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded,
                    color: AppColors.positive, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Linked to SplitRight',
                        style: TextStyle(
                          color: AppColors.positive,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      if (contact.linkedUserName != null)
                        Text(
                          contact.linkedUserName!,
                          style: TextStyle(
                            color: AppColors.generalText.withValues(alpha: 0.6),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionLabel('Link status'),
        const SizedBox(height: 8),
        _SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Not on SplitRight yet',
                style: TextStyle(
                  color: AppColors.generalText.withValues(alpha: 0.6),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              V2Input(
                controller: _linkIdController,
                label: 'User ID (temporary)',
                hint: "Enter the user's UUID",
                onChanged: (_) => setState(() => _linkError = null),
              ),
              if (_linkError != null) ...[
                const SizedBox(height: 6),
                Text(
                  _linkError!,
                  style: const TextStyle(
                      color: AppColors.negative, fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              V2PrimaryButton(
                label: _linking ? '' : 'Find & link',
                onPressed: _linking ? null : () => _linkContact(contact),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Shared UI components ──────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.primary,
        letterSpacing: 0.5,
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child, this.trailing});
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: trailing != null
          ? Row(
              children: [
                Expanded(child: child),
                trailing!,
              ],
            )
          : child,
    );
  }
}
