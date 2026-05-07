import 'balance_summary.dart';

/// Carries the context for a settlement action.
/// [tagId] and [expenseId] scope the FIFO attribution on the server.
class SettlementContext {
  const SettlementContext({
    required this.balance,
    this.tagId,
    this.expenseId,
  });

  final BalanceSummary balance;

  /// If set, FIFO applies only to shares within this tag.
  final String? tagId;

  /// If set, FIFO applies only to shares for this specific expense.
  final String? expenseId;
}
