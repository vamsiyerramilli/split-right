import '../core/supabase/client.dart';
import '../models/tag.dart';

class TagsRepository {
  /// Fetches all tags created by the current user.
  Future<List<Tag>> fetchTags() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final rows = await supabase
        .from('tags')
        .select()
        .eq('created_by_user_id', userId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map(Tag.fromJson)
        .toList();
  }

  /// Creates a new tag and returns it.
  Future<Tag> createTag(String name) async {
    final userId = supabase.auth.currentUser!.id;
    final row = await supabase
        .from('tags')
        .insert({'name': name, 'created_by_user_id': userId})
        .select()
        .single();
    return Tag.fromJson(row);
  }
}
