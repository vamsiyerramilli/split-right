import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/client.dart';

class AuthRepository {
  Future<void> sendOtp(String phoneE164) async {
    await supabase.auth.signInWithOtp(phone: phoneE164);
  }

  Future<void> verifyOtp(String phoneE164, String token) async {
    await supabase.auth.verifyOTP(
      phone: phoneE164,
      token: token,
      type: OtpType.sms,
    );
  }

  Future<void> updateName(String name) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Not authenticated');
    await supabase.from('users').update({'name': name}).eq('id', userId);
  }

  User? getCurrentUser() => supabase.auth.currentUser;

  Future<void> signOut() async {
    await supabase.auth.signOut();
  }

  Future<String?> fetchUserName() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;

    final response = await supabase
        .from('users')
        .select('name')
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    final name = response['name'] as String?;
    if (name == null || name.isEmpty) return null;
    return name;
  }
}

final authRepository = AuthRepository();
