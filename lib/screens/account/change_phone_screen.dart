import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../core/supabase/client.dart';

class ChangePhoneScreen extends ConsumerStatefulWidget {
  const ChangePhoneScreen({super.key});

  @override
  ConsumerState<ChangePhoneScreen> createState() => _ChangePhoneScreenState();
}

class _ChangePhoneScreenState extends ConsumerState<ChangePhoneScreen> {
  final _phoneController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  bool get _isValidPhone {
    final digits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 6;
  }

  Future<void> _sendCode() async {
    final phone = _phoneController.text.trim();
    if (!_isValidPhone) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await supabase.auth.updateUser(UserAttributes(phone: phone));
      if (mounted) {
        context.push('/auth/otp?phone=${Uri.encodeComponent(phone)}');
      }
    } catch (e) {
      if (mounted) {
        // Extract just the meaningful part from verbose auth exceptions
        final raw = e.toString();
        final match = RegExp(r'message: (.+?)[,)]').firstMatch(raw);
        setState(() => _error = match?.group(1) ??
            'Failed to send code. Check the number is in international format (e.g. +91XXXXXXXXXX).');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Change phone number'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the new phone number you want to use for your account.',
                style: TextStyle(fontSize: 16, color: AppColors.generalText),
              ),
              const SizedBox(height: 24),

              V2Input(
                controller: _phoneController,
                label: 'New phone number',
                hint: '+91XXXXXXXXXX',
                keyboardType: TextInputType.phone,
                onChanged: (_) => setState(() => _error = null),
              ),

              const SizedBox(height: 6),
              Text(
                'A verification code will be sent to this number.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.generalText.withValues(alpha: 0.6),
                ),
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
                        label: 'Send verification code',
                        onPressed: _isValidPhone ? _sendCode : null,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
