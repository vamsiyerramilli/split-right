import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../models/contact.dart';
import '../../providers/contact_provider.dart';

class EditContactScreen extends ConsumerStatefulWidget {
  const EditContactScreen({super.key, required this.contactId});
  final String contactId;

  @override
  ConsumerState<EditContactScreen> createState() => _EditContactScreenState();
}

class _EditContactScreenState extends ConsumerState<EditContactScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  Contact? _contact;
  bool _initializing = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadContact();
  }

  Future<void> _loadContact() async {
    final contacts = await ref.read(contactsProvider.future);
    final contact = contacts
        .where((c) => c.id == widget.contactId)
        .firstOrNull;
    if (mounted) {
      setState(() {
        _contact = contact;
        _nameController.text = contact?.resolvedName ?? '';
        _phoneController.text = contact?.phoneNumber ?? '';
        _initializing = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _isRegistered => _contact?.isLinked ?? false;

  bool get _nameChanged =>
      _nameController.text.trim() != (_contact?.resolvedName ?? '');

  bool get _phoneChanged =>
      !_isRegistered &&
      _phoneController.text.trim() != (_contact?.phoneNumber ?? '');

  bool get _hasChanges => _nameChanged || _phoneChanged;

  bool get _canSave => _hasChanges && _nameController.text.trim().isNotEmpty;

  Future<bool> _onWillPop() async {
    if (!_hasChanges) return true;
    final result = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Discard changes?',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              "Your edits won't be saved.",
              style: TextStyle(
                fontSize: 14,
                color: AppColors.generalText.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              title: const Text(
                'Discard',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: AppColors.negative,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(true),
            ),
            ListTile(
              title: const Text(
                'Keep editing',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: AppColors.generalText,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(false),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_nameChanged) {
        await ref.read(contactsProvider.notifier).updateDisplayName(
              contactId: widget.contactId,
              displayName: name,
            );
      }
      if (_phoneChanged) {
        final phone = _phoneController.text.trim();
        if (phone.isNotEmpty) {
          await ref.read(contactsProvider.notifier).updatePhoneNumber(
                contactId: widget.contactId,
                phoneNumber: phone,
              );
        }
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && _hasChanges) {
          final router = GoRouter.of(context);
          final shouldPop = await _onWillPop();
          if (shouldPop && mounted) router.pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          title: const Text('Edit contact'),
          centerTitle: false,
        ),
        body: _initializing
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : _contact == null
                ? const Center(child: Text('Contact not found.'))
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          V2Input(
                            controller: _nameController,
                            label: 'Name',
                            hint: 'Display name',
                            onChanged: (_) =>
                                setState(() => _error = null),
                          ),

                          const SizedBox(height: 16),

                          if (_isRegistered) ...[
                            // Registered user: phone is read-only
                            Container(
                              height: 52,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.phone_rounded,
                                      size: 18,
                                      color: AppColors.generalText),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _contact!.phoneNumber ?? 'No phone',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: AppColors.generalText
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Phone number cannot be changed for registered users.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.generalText
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                          ] else ...[
                            // Unregistered contact: phone is editable
                            V2Input(
                              controller: _phoneController,
                              label: 'Phone number',
                              hint: '+91XXXXXXXXXX',
                              keyboardType: TextInputType.phone,
                              onChanged: (_) =>
                                  setState(() => _error = null),
                            ),
                          ],

                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.negative,
                              ),
                            ),
                          ],

                          const Spacer(),

                          SizedBox(
                            width: double.infinity,
                            child: _loading
                                ? const Center(
                                    child: CircularProgressIndicator(
                                        color: AppColors.primary))
                                : V2PrimaryButton(
                                    label: 'Save',
                                    onPressed: _canSave ? _save : null,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
