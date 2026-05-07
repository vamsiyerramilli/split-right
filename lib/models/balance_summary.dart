class BalanceSummary {
  const BalanceSummary({
    this.contactId,
    this.userId,
    required this.displayName,
    required this.netBalance,
    this.currency = 'INR',
    this.oldestShareDate,
  });

  final String? contactId;
  final String? userId;
  final String displayName;

  /// Positive = they owe me. Negative = I owe them.
  final double netBalance;
  final String currency;

  /// The date of the oldest outstanding share for this person, if any.
  final DateTime? oldestShareDate;

  bool get theyOweMe => netBalance > 0;
  bool get iOweThem => netBalance < 0;
  double get absBalance => netBalance.abs();
}
