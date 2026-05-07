class TagMemberBalance {
  const TagMemberBalance({
    this.contactId,
    this.userId,
    required this.displayName,
    required this.netBalance,
  });

  final String? contactId;
  final String? userId;
  final String displayName;

  /// Positive = they owe me within this tag. Negative = I owe them.
  final double netBalance;

  double get absBalance => netBalance.abs();
  bool get theyOweMe => netBalance > 0;
}
