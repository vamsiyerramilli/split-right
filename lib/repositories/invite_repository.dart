import '../core/supabase/client.dart';

class InviteRepository {
  /// Calls the invite edge function and returns a shareable URL string.
  Future<String> generateInviteUrl() async {
    final response = await supabase.functions.invoke('invite');
    final data = response.data as Map<String, dynamic>;
    return data['url'] as String;
  }
}
