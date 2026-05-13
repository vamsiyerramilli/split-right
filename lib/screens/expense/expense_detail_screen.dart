import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_buttons.dart';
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
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final tags = ref.watch(tagsProvider).valueOrNull ?? [];

    return expenseAsync.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(title: const Text('Expense')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_rounded,
                    size: 48, color: AppColors.negative),
                const SizedBox(height: 12),
                Text('Failed to load',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('$e',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.generalText.withValues(alpha: 0.6))),
                const SizedBox(height: 20),
                V2PrimaryButton(
                  label: 'Go back',
                  onPressed: () => context.pop(),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (expense) {
        final currentUserId = supabase.auth.currentUser?.id;

        Future<void> handleDelete() async {
          final confirmed = await showModalBottomSheet<bool>(
            context: context,
            backgroundColor: Colors.transparent,
            builder: (ctx) => Container(
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Delete expense?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.generalText,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This cannot be undone.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.generalText.withValues(alpha: 0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  V2DestructiveButton(
                    label: 'Delete',
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                  const SizedBox(height: 12),
                  V2TextButton(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(ctx).pop(false),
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

        final tag = tags.cast<Tag?>().firstWhere(
          (t) => t?.id == expense.tagId,
          orElse: () => null,
        );

        return Scaffold(
          backgroundColor: AppColors.surface,
          appBar: AppBar(
            title: Text(expense.title),
            centerTitle: false,
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_rounded),
                tooltip: 'Edit',
                onPressed: () => context.push('/expense/${expense.id}/edit'),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: 'Delete',
                onPressed: handleDelete,
              ),
            ],
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Hero header ─────────────────────────────────────────────
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.highlights, AppColors.primary],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                  child: Column(
                    children: [
                      Text(
                        _fmtAmount(expense.totalAmount),
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _dateFmt.format(expense.expenseDate),
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Paid by ',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                          Text(
                            resolvePaidByLabel(),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ── Body ────────────────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Split breakdown
                      const Text(
                        'Split breakdown',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 10),

                      ...expense.shares.map((share) {
                        final label = resolveShareLabel(share);
                        final isMe = share.userId == currentUserId;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isMe
                                ? AppColors.highlights
                                : AppColors.surfaceElevated,
                            border: Border.all(
                              color: isMe
                                  ? AppColors.primary.withValues(alpha: 0.4)
                                  : AppColors.border,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              MonogramAvatar(displayName: label, size: 34),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: isMe
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: AppColors.generalText,
                                      ),
                                    ),
                                    if (share.sharePercentage != null)
                                      Text(
                                        '${share.sharePercentage!.toStringAsFixed(1)}%',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.generalText
                                              .withValues(alpha: 0.5),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                _fmtAmount(share.shareAmount),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: isMe
                                      ? AppColors.primary
                                      : AppColors.generalText,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),

                      // Tag
                      if (tag != null) ...[
                        const SizedBox(height: 20),
                        const Text(
                          'Tag',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        V2TagChip(tagName: tag.name),
                      ],

                      // Notes
                      if ((expense.notes ?? '').isNotEmpty) ...[
                        const SizedBox(height: 20),
                        const Text(
                          'Notes',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            expense.notes!,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.generalText,
                            ),
                          ),
                        ),
                      ],
                    ],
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
