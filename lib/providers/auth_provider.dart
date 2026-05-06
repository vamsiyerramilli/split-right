import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/client.dart';
import '../repositories/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return authRepository;
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return supabase.auth.onAuthStateChange;
});

final userNameProvider = FutureProvider<String?>((ref) async {
  // Re-run whenever auth state changes.
  ref.watch(authStateProvider);
  final repo = ref.read(authRepositoryProvider);
  return repo.fetchUserName();
});
