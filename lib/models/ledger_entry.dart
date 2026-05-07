class LedgerEntry {
  const LedgerEntry({
    required this.id,
    this.fromUserId,
    this.fromContactId,
    this.toUserId,
    this.toContactId,
    required this.amount,
    required this.currency,
    required this.entryType,
    this.expenseId,
    this.expenseShareId,
    required this.recordedAt,
    required this.createdByUserId,
    this.note,
    this.expenseTitle,
    this.expenseTagId,
    this.expenseTagName,
  });

  final String id;
  final String? fromUserId;
  final String? fromContactId;
  final String? toUserId;
  final String? toContactId;
  final double amount;
  final String currency;

  /// 'expense_split' | 'expense_reversal' | 'settlement' | 'write_off'
  final String entryType;
  final String? expenseId;
  final String? expenseShareId;
  final DateTime recordedAt;
  final String createdByUserId;
  final String? note;

  /// Joined from expenses.title when the entry is an expense_split/reversal.
  final String? expenseTitle;

  /// Joined from expenses.tag_id — used for home-screen tag balance computation.
  final String? expenseTagId;

  /// Joined from expenses.tags.name — used for display in the ledger screen.
  final String? expenseTagName;

  bool get isExpense => entryType == 'expense_split' || entryType == 'expense_reversal';
  bool get isSettlement => entryType == 'settlement';
  bool get isWriteOff => entryType == 'write_off';

  factory LedgerEntry.fromJson(Map<String, dynamic> json) {
    final expense = json['expenses'] as Map<String, dynamic>?;
    final tag = expense?['tags'] as Map<String, dynamic>?;
    return LedgerEntry(
      id: json['id'] as String,
      fromUserId: json['from_user_id'] as String?,
      fromContactId: json['from_contact_id'] as String?,
      toUserId: json['to_user_id'] as String?,
      toContactId: json['to_contact_id'] as String?,
      amount: (json['amount'] as num).toDouble(),
      currency: json['currency'] as String? ?? 'INR',
      entryType: json['entry_type'] as String,
      expenseId: json['expense_id'] as String?,
      expenseShareId: json['expense_share_id'] as String?,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
      createdByUserId: json['created_by_user_id'] as String,
      note: json['note'] as String?,
      expenseTitle: expense?['title'] as String?,
      expenseTagId: expense?['tag_id'] as String?,
      expenseTagName: tag?['name'] as String?,
    );
  }
}
