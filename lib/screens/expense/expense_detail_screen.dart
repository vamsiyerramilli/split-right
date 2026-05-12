import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/glass_container.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_tag_chip.dart';
import '../../models/contact.dart';
import '../../models/expense_share.dart';
import '../../models/tag.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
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
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text('Expense'),
        ),
        body: const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text('Expense'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_rounded, size: 48, color: AppColors.negative),
                const SizedBox(height: 12),
                Text(
                  'Failed to load',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '$e',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.generalText.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => context.pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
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

        // ── Resolve helper functions ─────────────────────────────────────────

        String resolveShareLabel(ExpenseShare share) {
          if (share.userId != null) {
            if (share.userId == currentUserId) return 'You';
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

        // ── Delete handler ───────────────────────────────────────────────────

        Future<void> handleDelete() async {
          final confirmed = await showModalBottomSheet<bool>(
            context: context,
            backgroundColor: Colors.transparent,
            builder: (ctx) => Container(
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag handle
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Delete expense?',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.generalText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This can\'t be undone.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.generalText.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.heavyImpact();
                        Navigator.of(ctx).pop(true);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.negative,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Delete expense',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 18,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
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

        // ── Tag name lookup ──────────────────────────────────────────────────
        final tagName = expense.tagId != null
            ? (tags.cast<Tag?>().firstWhere(
                    (t) => t?.id == expense.tagId,
                    orElse: () => null,
                  )?.name)
            : null;

        final paidByLabel = resolvePaidByLabel();

        // ── Screen ───────────────────────────────────────────────────────────
        return Scaffold(
          backgroundColor: AppColors.surface,
          appBar: AppBar(
            title: Text(
              expense.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.generalText,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            centerTitle: false,
            backgroundColor: AppColors.surface,
            elevation: 0,
            scrolledUnderElevation: 0,
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.edit_rounded,
                  color: AppColors.generalText,
                ),
                tooltip: 'Edit',
                onPressed: () => context.push('/expense/${expense.id}/edit'),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Total card ───────────────────────────────────────────────
                GlassContainer(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(20),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _fmtAmount(expense.totalAmount),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppColors.generalText,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _dateFmt.format(expense.expenseDate),
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.generalText.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Paid by $paidByLabel',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.generalText.withValues(alpha: 0.6),
                          ),
                        ),
                        if ((expense.notes ?? '').isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            expense.notes!,
                            style: TextStyle(
                              fontSize: 14,
                              color:
                                  AppColors.generalText.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // ── Tags row ─────────────────────────────────────────────────
                if (tagName != null) ...[
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        V2TagChip(tagName: tagName, showRemove: false),
                      ],
                    ),
                  ),
                ],

                // ── Split section ─────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 4),
                  child: Text(
                    'Split',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                      color: AppColors.generalText.withValues(alpha: 0.7),
                    ),
                  ),
                ),

                ...expense.shares.map((share) {
                  final label = resolveShareLabel(share);
                  final outstanding = share.outstanding;
                  final isSettled = outstanding <= 0.009;

                  final statusLabel = isSettled ? 'Settled' : 'Outstanding';
                  final statusColor =
                      isSettled ? AppColors.positive : AppColors.negative;

                  return Container(
                    height: 64,
                    margin: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: [
                        MonogramAvatar(displayName: label, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: AppColors.generalText,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _fmtAmount(share.shareAmount),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: AppColors.generalText,
                              ),
                            ),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 12,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 16),

                // ── Delete button ─────────────────────────────────────────────
                Center(
                  child: TextButton(
                    onPressed: handleDelete,
                    child: const Text(
                      'Delete expense',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppColors.negative,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
