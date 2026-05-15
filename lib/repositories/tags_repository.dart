import '../core/supabase/client.dart';
import '../models/expense.dart';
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

  /// Fetches all non-deleted expenses for a tag, newest first.
  Future<List<Expense>> fetchExpensesForTag(String tagId) async {
    final rows = await supabase
        .from('expenses')
        .select('*, expense_shares(*)')
        .eq('tag_id', tagId)
        .isFilter('deleted_at', null)
        .order('expense_date', ascending: false);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(Expense.fromJson)
        .toList();
  }

  /// Calls the suggest-settlement edge function and returns transfer list.
  Future<List<Map<String, dynamic>>> suggestSettlement(String tagId) async {
    final response = await supabase.functions.invoke(
      'suggest-settlement',
      body: {'tag_id': tagId},
    );
    final data = response.data as Map<String, dynamic>;
    return (data['transfers'] as List).cast<Map<String, dynamic>>();
  }

  /// Updates the name of a tag.
  Future<void> updateTagName(String tagId, String name) async {
    await supabase.from('tags').update({'name': name}).eq('id', tagId);
  }

  /// Calls the confirm-settlement edge function with a list of transfers.
  /// [tagId] is required so the server can scope FIFO attribution to that tag.
  Future<void> confirmSettlement(
    List<Map<String, dynamic>> transfers,
    String tagId,
  ) async {
    await supabase.functions.invoke(
      'confirm-settlement',
      body: {'transfers': transfers, 'tag_id': tagId},
    );
  }
}
