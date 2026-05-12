import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../providers/contact_provider.dart';

class AddContactScreen extends ConsumerStatefulWidget {
  const AddContactScreen({super.key});

  @override
  ConsumerState<AddContactScreen> createState() => _AddContactScreenState();
}

class _AddContactScreenState extends ConsumerState<AddContactScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _loading = false;
  String? _error;
  bool _nameTouched = false;
  bool _phoneTouched = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _hasChanges => _nameTouched || _phoneTouched;

  bool get _canSubmit {
    final name = _nameController.text.trim();
    final digits =
        _phoneController.text.trim().replaceAll(RegExp(r'\D'), '');
    return name.isNotEmpty && digits.length >= 6;
  }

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

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Please enter a name.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(contactsProvider.notifier).addContact(
            displayName: name.isEmpty ? null : name,
            phoneNumber: phone.isEmpty ? null : phone,
          );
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
          title: const Text('Add contact'),
          centerTitle: false,
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  V2Input(
                    controller: _nameController,
                    label: 'Full name',
                    hint: 'What do you call them?',
                    onChanged: (_) => setState(() {
                      _nameTouched = true;
                      _error = null;
                    }),
                  ),

                  const SizedBox(height: 16),

                  V2Input(
                    controller: _phoneController,
                    label: 'Phone number',
                    hint: '+91XXXXXXXXXX',
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => setState(() {
                      _phoneTouched = true;
                      _error = null;
                    }),
                  ),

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
                            label: 'Add contact',
                            onPressed: _canSubmit ? _submit : null,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
