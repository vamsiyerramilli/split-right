/// An expense share enriched with the payer and tag from its parent expense.
/// Used for share-based balance computation — replaces the ledger-entry-based
/// computation that required reversal deduplication and pro-rating.
class ShareWithContext {
  const ShareWithContext({
    required this.id,
    this.expenseId,
    this.participantUserId,
    this.participantContactId,
    required this.shareAmount,
    required this.settledAmount,
    this.payerUserId,
    this.payerContactId,
    this.tagId,
    required this.expenseDate,
  });

  final String id;
  final String? expenseId;

  /// Who owes (the participant, not the payer).
  final String? participantUserId;
  final String? participantContactId;

  final double shareAmount;
  final double settledAmount;

  /// Who is owed (the expense payer).
  final String? payerUserId;
  final String? payerContactId;

  final String? tagId;
  final DateTime expenseDate;

  double get outstanding => shareAmount - settledAmount;

  factory ShareWithContext.fromJson(Map<String, dynamic> json) {
    final expense = json['expenses'] as Map<String, dynamic>?;
    return ShareWithContext(
      id: json['id'] as String,
      expenseId: json['expense_id'] as String?,
      participantUserId: json['user_id'] as String?,
      participantContactId: json['contact_id'] as String?,
      shareAmount: (json['share_amount'] as num).toDouble(),
      settledAmount: json['settled_amount'] == null
          ? 0
          : (json['settled_amount'] as num).toDouble(),
      payerUserId: expense?['paid_by_user_id'] as String?,
      payerContactId: expense?['paid_by_contact_id'] as String?,
      tagId: expense?['tag_id'] as String?,
      expenseDate: expense != null
          ? DateTime.parse(expense['expense_date'] as String)
          : DateTime(2000),
    );
  }
}
