import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/glass_container.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../models/balance_summary.dart';
import '../../models/ledger_entry.dart';
import '../../models/settlement_context.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_prefill_provider.dart';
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
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(
          displayName,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: false,
        backgroundColor: AppColors.surface,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            color: AppColors.generalText.withValues(alpha: 0.6),
            onPressed: () => context.push('/contacts/$personId/edit'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () {
          ref.read(expensePrefillProvider.notifier).state =
              ExpensePrefill(prefillPersonId: personId);
          context.push('/expense/new');
        },
        child: const Icon(Icons.add_rounded),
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
                        color: AppColors.generalText.withValues(alpha: 0.6),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        phoneNumber,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.generalText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: AppColors.border.withValues(alpha: 0.5),
                  ),
                ],
              ),
            ),
          ],

          // ── "Shared expenses" header ──────────────────────────────────────
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Shared expenses',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.generalText,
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
            const Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.positive,
              size: 28,
            ),
            const SizedBox(width: 10),
            const Text(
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
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.generalText,
                      ),
                    ),
                    Text(
                      bottomLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.generalText.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _fmt(b.absBalance),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppColors.generalText,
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

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.myId});
  final LedgerEntry entry;
  final String myId;

  @override
  Widget build(BuildContext context) {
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
              color: AppColors.highlights,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Icon(icon,
                color: AppColors.generalText.withValues(alpha: 0.6), size: 22),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.generalText,
            ),
          ),
          subtitle: Text(
            subLabel,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.generalText.withValues(alpha: 0.6),
            ),
          ),
          trailing: Text(
            _fmt(entry.amount),
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.generalText,
            ),
          ),
        ),
      );
    }

    // Expense tile
    final iOwe = entry.fromUserId == myId;
    final amountColor = iOwe ? AppColors.negative : AppColors.positive;
    final iconBgColor = iOwe ? AppColors.negativeLight : AppColors.positiveLight;
    final title = entry.expenseTitle ?? 'Expense';
    final directionLabel = iOwe ? 'You owe' : 'Owed to you';

    return SizedBox(
      height: 64,
      child: ListTile(
        onTap: entry.expenseId != null
            ? () => context.push('/expense/${entry.expenseId}')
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
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.generalText,
          ),
        ),
        subtitle: Text(
          directionLabel,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.generalText.withValues(alpha: 0.6),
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
