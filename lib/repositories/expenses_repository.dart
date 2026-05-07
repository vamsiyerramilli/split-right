import 'package:supabase_flutter/supabase_flutter.dart' show HttpMethod;

import '../core/supabase/client.dart';
import '../models/expense.dart';

class ExpensesRepository {
  /// Calls the `create-expense` edge function and returns the new expense_id.
  Future<String> createExpense(Map<String, dynamic> payload) async {
    final response = await supabase.functions.invoke(
      'create-expense',
      body: payload,
    );
    final data = response.data as Map<String, dynamic>;
    return data['expense_id'] as String;
  }

  /// Calls the `edit-expense` edge function.
  Future<void> editExpense(Map<String, dynamic> payload) async {
    await supabase.functions.invoke(
      'edit-expense',
      body: payload,
      method: HttpMethod.patch,
    );
  }

  /// Calls the `delete-expense` edge function.
  Future<void> deleteExpense(String expenseId) async {
    await supabase.functions.invoke(
      'delete-expense',
      body: {'expense_id': expenseId},
      method: HttpMethod.delete,
    );
  }

  /// Fetches a single expense with its shares. Throws [NotFoundException] if
  /// the expense is soft-deleted or does not exist.
  Future<Expense> fetchExpense(String expenseId) async {
    final row = await supabase
        .from('expenses')
        .select('*, expense_shares(*)')
        .eq('id', expenseId)
        .single();

    if (row['deleted_at'] != null) {
      throw NotFoundException('Expense $expenseId has been deleted.');
    }

    return Expense.fromJson(row);
  }
}

class NotFoundException implements Exception {
  final String message;
  const NotFoundException(this.message);

  @override
  String toString() => 'NotFoundException: $message';
}
