import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/glass_container.dart';
import '../../core/widgets/v2_bottom_sheet.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../models/balance_summary.dart';
import '../../models/ledger_entry.dart';
import '../../models/settlement_context.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_prefill_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

class PersonDetailScreen extends ConsumerWidget {
  const PersonDetailScreen({super.key, required this.personId});
  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final homeAsync = ref.watch(homeDataProvider);
    final ledgerAsync = ref.watch(contactLedgerProvider(personId));
    final myId = supabase.auth.currentUser?.id ?? '';

    final contact = contacts.where((c) => c.id == personId).firstOrNull;
    final displayName = contact?.resolvedName ?? 'Unknown';
    final phoneNumber = contact?.phoneNumber;

    final BalanceSummary? balance = homeAsync.valueOrNull?.balances
        .where((b) => b.contactId == personId || b.userId == personId)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          displayName,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(Icons.edit_rounded),
            color: context.appTextColor.withValues(alpha: 0.6),
            onPressed: () => context.push('/contacts/$personId/edit'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () {
          ref.read(expensePrefillProvider.notifier).state =
              ExpensePrefill(prefillPersonId: personId);
          context.push('/expense/new');
        },
        child: Icon(Icons.add_rounded),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Balance card (pinned above list) ──────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _BalanceCard(
              balance: balance,
              displayName: displayName,
              onSettle: balance != null && balance.absBalance >= 0.01
                  ? () => context.push(
                        '/settle',
                        extra: SettlementContext(balance: balance),
                      )
                  : null,
            ),
          ),

          // ── Contact info row ──────────────────────────────────────────────
          if (phoneNumber != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.phone_rounded,
                        size: 18,
                        color: context.appTextColor.withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        phoneNumber,
                        style: TextStyle(
                          fontSize: 14,
                          color: context.appTextColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: context.appBorder.withValues(alpha: 0.5),
                  ),
                ],
              ),
            ),
          ],

          // ── "Shared expenses" header ──────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Shared expenses',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: context.appTextColor,
              ),
            ),
          ),

          // ── Transaction history ───────────────────────────────────────────
          Expanded(
            child: ledgerAsync.when(
              loading: () => const V2SkeletonList(count: 3),
              error: (e, _) => V2ErrorState(
                title: "Couldn't load expenses",
                onRetry: () => ref.refresh(contactLedgerProvider(personId)),
              ),
              data: (entries) {
                final reversedShareIds = entries
                    .where((e) =>
                        e.entryType == 'expense_reversal' &&
                        e.expenseShareId != null)
                    .map((e) => e.expenseShareId!)
                    .toSet();
                final visible = entries.where((e) {
                  if (e.entryType == 'expense_reversal') return false;
                  if (e.entryType == 'expense_split' &&
                      e.expenseShareId != null &&
                      reversedShareIds.contains(e.expenseShareId)) {
                    return false;
                  }
                  return true;
                }).toList();

                if (visible.isEmpty) {
                  return const V2EmptyState(
                    icon: Icons.receipt_rounded,
                    title: 'No shared expenses yet',
                  );
                }

                final groups = _groupByDate(visible);
                final dates = groups.keys.toList()
                  ..sort((a, b) => b.compareTo(a));

                final items = <Object>[];
                for (final date in dates) {
                  items.add(date);
                  items.addAll(groups[date]!);
                }

                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async {
                    await Future.wait([
                      ref.refresh(contactLedgerProvider(personId).future),
                      ref.refresh(homeDataProvider.future),
                    ]);
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final item = items[i];
                      if (item is DateTime) return _DateHeader(date: item);
                      return _EntryTile(
                          entry: item as LedgerEntry, myId: myId);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static Map<DateTime, List<LedgerEntry>> _groupByDate(
      List<LedgerEntry> entries) {
    final groups = <DateTime, List<LedgerEntry>>{};
    for (final e in entries) {
      final day =
          DateTime(e.recordedAt.year, e.recordedAt.month, e.recordedAt.day);
      groups.putIfAbsent(day, () => []).add(e);
    }
    return groups;
  }
}

// ── Balance card ──────────────────────────────────────────────────────────────

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.displayName,
    this.onSettle,
  });
  final BalanceSummary? balance;
  final String displayName;
  final VoidCallback? onSettle;

  @override
  Widget build(BuildContext context) {
    // State B — all settled
    if (balance == null || balance!.absBalance < 0.01) {
      return GlassContainer(
        borderRadius: 16,
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.positive,
              size: 28,
            ),
            const SizedBox(width: 10),
            Text(
              'All settled up',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppColors.positive,
              ),
            ),
          ],
        ),
      );
    }

    // State A — outstanding balance
    final b = balance!;
    final String topLabel = b.theyOweMe ? displayName : 'You owe';
    final String bottomLabel = b.theyOweMe ? 'owes you' : displayName;

    return GlassContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Name + direction (left) vs amount (right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: context.appTextColor,
                      ),
                    ),
                    Text(
                      bottomLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.appTextColor.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _fmt(b.absBalance),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: context.appTextColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Settle up button (full width)
          V2PrimaryButton(label: 'Settle up', onPressed: onSettle),
        ],
      ),
    );
  }
}

// ── Date header ────────────────────────────────────────────────────────────────

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final String label;
    if (date == today) {
      label = 'Today';
    } else if (date == yesterday) {
      label = 'Yesterday';
    } else {
      label = DateFormat('d MMM yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

// ── Entry tile ─────────────────────────────────────────────────────────────────

class _EntryTile extends ConsumerWidget {
  const _EntryTile({required this.entry, required this.myId});
  final LedgerEntry entry;
  final String myId;

  void _showExpenseActionSheet(BuildContext ctx, WidgetRef ref) {
    HapticFeedback.selectionClick();
    final expenseId = entry.expenseId!;
    showV2BottomSheet<void>(
      context: ctx,
      heightFraction: 0.38,
      builder: (_) => Column(
        children: [
          _SheetItem(
            icon: Icons.edit_outlined,
            label: 'Edit',
            onTap: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              ctx.push('/expense/$expenseId/edit');
            },
          ),
          _SheetItem(
            icon: Icons.copy_outlined,
            label: 'Duplicate',
            onTap: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              _duplicateExpense(ctx, ref, expenseId);
            },
          ),
          _SheetItem(
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            color: AppColors.negative,
            onTap: () {
              Navigator.pop(ctx);
              _showDeleteConfirm(ctx, ref, expenseId);
            },
          ),
          _SheetCancel(onTap: () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  Future<void> _duplicateExpense(
      BuildContext ctx, WidgetRef ref, String expenseId) async {
    try {
      final repo = ref.read(expensesRepositoryProvider);
      final expense = await repo.fetchExpense(expenseId);
      final newId = await repo.createExpense({
        if (expense.paidByUserId != null)
          'paid_by_user_id': expense.paidByUserId,
        if (expense.paidByContactId != null)
          'paid_by_contact_id': expense.paidByContactId,
        'title': expense.title,
        'total_amount': expense.totalAmount,
        'currency': expense.currency,
        'split_type': expense.splitType,
        'expense_date': DateTime.now().toIso8601String().substring(0, 10),
        'shares': expense.shares
            .map((s) => {
                  if (s.userId != null) 'user_id': s.userId,
                  if (s.contactId != null) 'contact_id': s.contactId,
                  'share_amount': s.shareAmount,
                })
            .toList(),
        if (expense.tagId != null) 'tag_id': expense.tagId,
        if (expense.notes != null) 'notes': expense.notes,
      });
      ref.invalidate(sharesWithContextProvider);
      ref.invalidate(homeDataProvider);
      ref.invalidate(ledgerEntriesProvider);
      ref.invalidate(contactLedgerProvider);
      if (ctx.mounted) ctx.push('/expense/$newId/edit');
    } catch (e) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx)
            .showSnackBar(SnackBar(content: Text('Failed to duplicate: $e')));
      }
    }
  }

  void _showDeleteConfirm(BuildContext ctx, WidgetRef ref, String expenseId) {
    showV2BottomSheet<void>(
      context: ctx,
      heightFraction: 0.30,
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(
              'Delete expense?',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ctx.appTextColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "This can't be undone.",
              style: TextStyle(
                fontSize: 14,
                color: ctx.appTextColor.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 20),
            _SheetItem(
              icon: Icons.delete_outline_rounded,
              label: 'Delete expense',
              color: AppColors.negative,
              onTap: () async {
                Navigator.pop(ctx);
                HapticFeedback.heavyImpact();
                try {
                  await ref
                      .read(expensesRepositoryProvider)
                      .deleteExpense(expenseId);
                  ref.invalidate(sharesWithContextProvider);
                  ref.invalidate(homeDataProvider);
                  ref.invalidate(ledgerEntriesProvider);
                  ref.invalidate(contactLedgerProvider);
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Expense deleted')));
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('Failed to delete: $e')));
                  }
                }
              },
            ),
            _SheetCancel(onTap: () => Navigator.pop(ctx)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Settlement / write-off tile — neutral styling
    if (entry.isSettlement || entry.isWriteOff) {
      final icon = entry.isWriteOff
          ? Icons.do_not_disturb_rounded
          : Icons.handshake_rounded;
      final title = entry.isWriteOff
          ? (entry.note ?? 'Write-off')
          : (entry.note ?? 'Settlement');
      final subLabel = entry.isWriteOff ? 'Forgiven' : 'Settled';

      return SizedBox(
        height: 64,
        child: ListTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.appHighlights,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.appBorder.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Icon(icon,
                color: context.appTextColor.withValues(alpha: 0.6), size: 22),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: context.appTextColor,
            ),
          ),
          subtitle: Text(
            subLabel,
            style: TextStyle(
              fontSize: 12,
              color: context.appTextColor.withValues(alpha: 0.6),
            ),
          ),
          trailing: Text(
            _fmt(entry.amount),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: context.appTextColor,
            ),
          ),
        ),
      );
    }

    // Expense tile
    final iOwe = entry.fromUserId == myId;
    final amountColor = iOwe ? AppColors.negative : AppColors.positive;
    final iconBgColor = iOwe ? context.appNegativeLight : context.appPositiveLight;
    final title = entry.expenseTitle ?? 'Expense';
    final directionLabel = iOwe ? 'You owe' : 'Owed to you';

    return SizedBox(
      height: 64,
      child: ListTile(
        onTap: entry.expenseId != null
            ? () => context.push('/expense/${entry.expenseId}')
            : null,
        onLongPress: entry.expenseId != null
            ? () => _showExpenseActionSheet(context, ref)
            : null,
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: iconBgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary, width: 1),
          ),
          child: Icon(Icons.receipt_rounded, color: amountColor, size: 22),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: context.appTextColor,
          ),
        ),
        subtitle: Text(
          directionLabel,
          style: TextStyle(
            fontSize: 12,
            color: context.appTextColor.withValues(alpha: 0.6),
          ),
        ),
        trailing: Text(
          _fmt(entry.amount),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: amountColor,
          ),
        ),
      ),
    );
  }
}

// ── Action sheet helpers ──────────────────────────────────────────────────────

class _SheetItem extends StatelessWidget {
  const _SheetItem(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.appTextColor;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: c),
            const SizedBox(width: 16),
            Text(label,
                style: TextStyle(
                    fontSize: 16, color: c, fontWeight: FontWeight.w400)),
          ],
        ),
      ),
    );
  }
}

class _SheetCancel extends StatelessWidget {
  const _SheetCancel({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Center(
          child: Text(
            'Cancel',
            style: TextStyle(
              fontSize: 16,
              color: context.appTextColor.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}
