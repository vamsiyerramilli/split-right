import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../models/expense_share.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_provider.dart';
import '../../models/contact.dart';
import '../../models/tag.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';

const _primary = Color(0xFF61428A);

final _currencyFmt =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹');
final _dateFmt = DateFormat('d MMM yyyy');

String _fmtAmount(double amount) => _currencyFmt.format(amount);

class ExpenseDetailScreen extends ConsumerWidget {
  const ExpenseDetailScreen({super.key, required this.expenseId});

  final String expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenseAsync = ref.watch(expenseDetailProvider(expenseId));
    final contactsAsync = ref.watch(contactsProvider);
    final contacts = contactsAsync.valueOrNull ?? [];
    final tags = ref.watch(tagsProvider).valueOrNull ?? [];

    return expenseAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Expense')),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Expense')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Color(0xFFD45248)),
                const SizedBox(height: 12),
                Text('Failed to load', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('$e', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => context.pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Go back'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (expense) {
        final currentUserId = supabase.auth.currentUser?.id;

        Future<void> handleDelete() async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Delete expense?'),
              content: Text(
                  'Delete "${expense.title}"? This cannot be undone.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style:
                      TextButton.styleFrom(foregroundColor: Color(0xFFD45248)),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );

          if (confirmed != true) return;

          try {
            final repo = ref.read(expensesRepositoryProvider);
            await repo.deleteExpense(expense.id);
            ref.invalidate(homeDataProvider);
            ref.invalidate(ledgerEntriesProvider);
            ref.invalidate(contactLedgerProvider);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Expense deleted')),
              );
              context.go('/');
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error: $e')),
              );
            }
          }
        }

        String resolveShareLabel(ExpenseShare share) {
          if (share.userId != null) {
            if (share.userId == currentUserId) return 'You';
            // Try to find in contacts by linked_user_id
            final contact = contacts.cast<Contact?>().firstWhere(
              (c) => c?.linkedUserId == share.userId,
              orElse: () => null,
            );
            return contact?.resolvedName ?? 'User';
          } else if (share.contactId != null) {
            final contact = contacts.cast<Contact?>().firstWhere(
              (c) => c?.id == share.contactId,
              orElse: () => null,
            );
            return contact?.resolvedName ?? 'Contact';
          }
          return 'Unknown';
        }

        String resolvePaidByLabel() {
          if (expense.paidByUserId != null) {
            if (expense.paidByUserId == currentUserId) return 'You';
            final contact = contacts.cast<Contact?>().firstWhere(
              (c) => c?.linkedUserId == expense.paidByUserId,
              orElse: () => null,
            );
            return contact?.resolvedName ?? 'Someone';
          }
          if (expense.paidByContactId != null) {
            final contact = contacts.cast<Contact?>().firstWhere(
              (c) => c?.id == expense.paidByContactId,
              orElse: () => null,
            );
            return contact?.resolvedName ?? 'Contact';
          }
          return 'Unknown';
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(expense.title),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Edit',
                onPressed: () =>
                    context.push('/expense/${expense.id}/edit'),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Delete',
                onPressed: handleDelete,
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header card
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          _fmtAmount(expense.totalAmount),
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: _primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _dateFmt.format(expense.expenseDate),
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        RichText(
                          text: TextSpan(
                            style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 14),
                            children: [
                              const TextSpan(text: 'Paid by '),
                              TextSpan(
                                text: resolvePaidByLabel(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Split breakdown
                const Text(
                  'Split breakdown',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),

                ...expense.shares.map((share) {
                  final label = resolveShareLabel(share);
                  final isCurrentUser = share.userId == currentUserId;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: isCurrentUser
                          ? _primary.withValues(alpha: 0.08)
                          : null,
                      border: Border.all(
                        color: isCurrentUser
                            ? _primary.withValues(alpha: 0.4)
                            : Colors.grey.shade200,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor:
                              isCurrentUser ? _primary : Colors.grey.shade200,
                          child: Text(
                            label.isNotEmpty
                                ? label[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: isCurrentUser
                                  ? Colors.white
                                  : Colors.grey.shade700,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                style: TextStyle(
                                  fontWeight: isCurrentUser
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              if (share.sharePercentage != null)
                                Text(
                                  '${share.sharePercentage!.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          _fmtAmount(share.shareAmount),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isCurrentUser ? _primary : null,
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // Notes
                if ((expense.notes ?? '').isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Text(
                    'Notes',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border: Border.all(color: Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(expense.notes!,
                        style: const TextStyle(fontSize: 14)),
                  ),
                ],

                // Tag
                if (expense.tagId != null) ...[
                  const SizedBox(height: 16),
                  Chip(
                    avatar: const Icon(Icons.label_outline,
                        size: 16, color: _primary),
                    label: Text(
                      (tags.cast<Tag?>().firstWhere(
                            (t) => t?.id == expense.tagId,
                            orElse: () => null,
                          )?.name) ??
                          '…',
                      style: const TextStyle(fontSize: 12),
                    ),
                    backgroundColor: _primary.withValues(alpha: 0.1),
                  ),
                ],

                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }
}
