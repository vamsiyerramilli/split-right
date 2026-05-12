import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/push_notification_repository.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Returning users (session expired) already have a name — skip to home.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final name = await ref.read(authRepositoryProvider).fetchUserName();
      if (mounted && name != null && name.isNotEmpty) {
        context.go('/');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref.read(authRepositoryProvider).updateName(name);
      // Invalidate userNameProvider so the router refreshes.
      ref.invalidate(userNameProvider);
      // Register push token in background — non-blocking
      PushNotificationRepository().registerToken();
      if (mounted) {
        context.go('/auth/welcome');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Failed to save your name. Please try again.';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isValid = _controller.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 24),
              const Text(
                'What should we call you?',
                style: TextStyle(
                  fontSize: 18,
                  color: AppColors.generalText,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              V2Input(
                controller: _controller,
                label: 'Your name',
                keyboardType: TextInputType.name,
                onChanged: (_) => setState(() => _error = null),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.negative,
                  ),
                ),
              ],
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: V2PrimaryButton(
                  label: _loading ? '' : 'Continue',
                  onPressed: (isValid && !_loading) ? _submit : null,
                ),
              ),
              if (_loading) ...[
                const SizedBox(height: 16),
                const Center(
                  child: SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
