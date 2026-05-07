import '../core/supabase/client.dart';

class SettlementRepository {
  Future<void> recordSettlement({
    String? fromUserId,
    String? fromContactId,
    String? toUserId,
    String? toContactId,
    required double amount,
    required String type,
    String? note,
    String? tagId,
    String? expenseId,
  }) async {
    await supabase.functions.invoke(
      'record-settlement',
      body: {
        'from_user_id': fromUserId,
        'from_contact_id': fromContactId,
        'to_user_id': toUserId,
        'to_contact_id': toContactId,
        'amount': amount,
        'type': type,
        'note': ?(note?.isNotEmpty ?? false) ? note : null,
        'tag_id': ?tagId,
        'expense_id': ?expenseId,
      },
    );
  }
}
