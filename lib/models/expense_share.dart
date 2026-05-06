class ExpenseShare {
  const ExpenseShare({
    required this.id,
    required this.expenseId,
    this.userId,
    this.contactId,
    required this.shareAmount,
    this.sharePercentage,
    required this.createdAt,
  });

  final String id;
  final String expenseId;
  final String? userId;
  final String? contactId;
  final double shareAmount;
  final double? sharePercentage;
  final DateTime createdAt;

  factory ExpenseShare.fromJson(Map<String, dynamic> json) {
    return ExpenseShare(
      id: json['id'] as String,
      expenseId: json['expense_id'] as String,
      userId: json['user_id'] as String?,
      contactId: json['contact_id'] as String?,
      shareAmount: (json['share_amount'] as num).toDouble(),
      sharePercentage: json['share_percentage'] == null
          ? null
          : (json['share_percentage'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
