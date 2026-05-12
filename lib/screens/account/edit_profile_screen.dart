import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/auth_repository.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _nameController = TextEditingController();
  String? _loadedName;
  bool _loading = false;
  bool _initializing = true;

  String get _phone =>
      authRepository.getCurrentUser()?.phone ?? '';

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    final name = await ref.read(authRepositoryProvider).fetchUserName();
    if (mounted) {
      setState(() {
        _loadedName = name ?? '';
        _nameController.text = _loadedName!;
        _initializing = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _hasChanges =>
      !_initializing && _nameController.text.trim() != _loadedName;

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
    if (name.isEmpty || name == _loadedName) return;

    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).updateName(name);
      ref.invalidate(userNameProvider);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save name. Try again.')),
        );
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _hasChanges && _nameController.text.trim().isNotEmpty;
    final currentName = _nameController.text.isNotEmpty
        ? _nameController.text
        : (_loadedName ?? '');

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
          title: const Text('Edit profile'),
          centerTitle: false,
        ),
        body: _initializing
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : Column(
                children: [
                  // ── Small hero ───────────────────────────────────────────
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 120),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.highlights, AppColors.primary],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MonogramAvatar(
                            displayName: currentName.isNotEmpty
                                ? currentName
                                : '?',
                            size: 60,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            currentName.isNotEmpty
                                ? currentName
                                : 'Your account',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── Fields ───────────────────────────────────────────────
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          V2Input(
                            controller: _nameController,
                            label: 'Display name',
                            hint: 'Your name',
                            onChanged: (_) => setState(() {}),
                          ),

                          const SizedBox(height: 16),

                          // Phone row
                          Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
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
                                    _phone.isNotEmpty ? _phone : 'No phone',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: AppColors.generalText,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.push('/account/change-phone'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    textStyle: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('Change'),
                                ),
                              ],
                            ),
                          ),

                          const Spacer(),

                          // Save button
                          SizedBox(
                            width: double.infinity,
                            child: _loading
                                ? const Center(
                                    child: CircularProgressIndicator(
                                        color: AppColors.primary))
                                : V2PrimaryButton(
                                    label: 'Save',
                                    onPressed: canSave ? _save : null,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
