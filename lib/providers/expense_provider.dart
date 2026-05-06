import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/expense.dart';
import '../repositories/expenses_repository.dart';

// ── Repository provider ──────────────────────────────────────────────────────

final expensesRepositoryProvider = Provider<ExpensesRepository>((ref) {
  return ExpensesRepository();
});

// ── Detail provider ───────────────────────────────────────────────────────────

/// Fetches a single expense with its shares.
final expenseDetailProvider =
    FutureProvider.family<Expense, String>((ref, expenseId) async {
  final repo = ref.read(expensesRepositoryProvider);
  return repo.fetchExpense(expenseId);
});
