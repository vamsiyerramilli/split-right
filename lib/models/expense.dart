import 'expense_share.dart';

class Expense {
  const Expense({
    required this.id,
    this.paidByUserId,
    this.paidByContactId,
    required this.title,
    required this.totalAmount,
    required this.currency,
    required this.splitType,
    this.tagId,
    required this.expenseDate,
    this.receiptUrl,
    this.notes,
    required this.createdByUserId,
    required this.createdAt,
    required this.updatedAt,
    this.shares = const [],
  });

  final String id;
  final String? paidByUserId;
  final String? paidByContactId;
  final String title;
  final double totalAmount;
  final String currency;
  final String splitType;
  final String? tagId;
  final DateTime expenseDate;
  final String? receiptUrl;
  final String? notes;
  final String createdByUserId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ExpenseShare> shares;

  factory Expense.fromJson(Map<String, dynamic> json) {
    final rawShares = json['expense_shares'] as List<dynamic>?;
    return Expense(
      id: json['id'] as String,
      paidByUserId: json['paid_by_user_id'] as String?,
      paidByContactId: json['paid_by_contact_id'] as String?,
      title: json['title'] as String,
      totalAmount: (json['total_amount'] as num).toDouble(),
      currency: json['currency'] as String? ?? 'INR',
      splitType: json['split_type'] as String,
      tagId: json['tag_id'] as String?,
      expenseDate: DateTime.parse(json['expense_date'] as String),
      receiptUrl: json['receipt_url'] as String?,
      notes: json['notes'] as String?,
      createdByUserId: json['created_by_user_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      shares: rawShares == null
          ? []
          : rawShares
              .cast<Map<String, dynamic>>()
              .map(ExpenseShare.fromJson)
              .toList(),
    );
  }

  Expense copyWith({
    String? id,
    Object? paidByUserId = _absent,
    Object? paidByContactId = _absent,
    String? title,
    double? totalAmount,
    String? currency,
    String? splitType,
    Object? tagId = _absent,
    DateTime? expenseDate,
    Object? receiptUrl = _absent,
    Object? notes = _absent,
    String? createdByUserId,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<ExpenseShare>? shares,
  }) {
    return Expense(
      id: id ?? this.id,
      paidByUserId: paidByUserId == _absent ? this.paidByUserId : paidByUserId as String?,
      paidByContactId: paidByContactId == _absent ? this.paidByContactId : paidByContactId as String?,
      title: title ?? this.title,
      totalAmount: totalAmount ?? this.totalAmount,
      currency: currency ?? this.currency,
      splitType: splitType ?? this.splitType,
      tagId: tagId == _absent ? this.tagId : tagId as String?,
      expenseDate: expenseDate ?? this.expenseDate,
      receiptUrl:
          receiptUrl == _absent ? this.receiptUrl : receiptUrl as String?,
      notes: notes == _absent ? this.notes : notes as String?,
      createdByUserId: createdByUserId ?? this.createdByUserId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      shares: shares ?? this.shares,
    );
  }
}

const Object _absent = Object();
