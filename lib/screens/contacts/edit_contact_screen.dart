import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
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

  bool _loaded = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _prefill(List contacts) {
    if (_loaded) return;
    final contact = contacts.where((c) => c.id == widget.contactId).firstOrNull;
    if (contact == null) return;
    _nameController.text = contact.displayName ?? '';
    _phoneController.text = contact.phoneNumber ?? '';
    _loaded = true;
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final notifier = ref.read(contactsProvider.notifier);
      await notifier.updateDisplayName(
        contactId: widget.contactId,
        displayName: name,
      );
      await notifier.updatePhoneNumber(
        contactId: widget.contactId,
        phoneNumber: phone,
      );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    _prefill(contacts);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Edit contact'),
        backgroundColor: AppColors.surface,
        centerTitle: false,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          children: [
            V2Input(
              controller: _nameController,
              label: 'Name',
              hint: 'What do you call them?',
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 20),
            V2Input(
              controller: _phoneController,
              label: 'Phone number',
              hint: '+91XXXXXXXXXX',
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[+\d]'))],
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.negative,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 32),
            V2PrimaryButton(
              label: _saving ? 'Saving…' : 'Save',
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
