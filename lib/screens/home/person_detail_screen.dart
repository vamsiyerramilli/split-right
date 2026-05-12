import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../models/balance_summary.dart';
import '../../models/ledger_entry.dart';
import '../../models/settlement_context.dart';
import '../../providers/contact_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);
const _primary = Color(0xFF61428A);

class PersonDetailScreen extends ConsumerWidget {
  const PersonDetailScreen({super.key, required this.personId});
  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final homeAsync = ref.watch(homeDataProvider);
    final ledgerAsync = ref.watch(contactLedgerProvider(personId));
    final myId = supabase.auth.currentUser?.id ?? '';

    // Find display name and balance
    final contact = contacts.where((c) => c.id == personId).firstOrNull;
    final displayName = contact?.resolvedName ?? 'Unknown';

    final BalanceSummary? balance = homeAsync.valueOrNull?.balances
        .where((b) => b.contactId == personId || b.userId == personId)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(displayName),
        centerTitle: false,
      ),
      body: Column(
        children: [
          // Balance header
          _BalanceHeader(
            balance: balance,
            displayName: displayName,
            onSettle: balance != null && balance.absBalance >= 0.01
                ? () => context.push(
                      '/settle',
                      extra: SettlementContext(balance: balance),
                    )
                : null,
          ),

          // Transaction history
          Expanded(
            child: ledgerAsync.when(
              loading: () => const _PersonDetailSkeleton(),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_rounded, size: 48, color: Color(0xFFD45248)),
                      const SizedBox(height: 12),
                      Text('Failed to load', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () => ref.refresh(contactLedgerProvider(personId)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (entries) {
                final reversedShareIds = entries
                    .where((e) => e.entryType == 'expense_reversal' && e.expenseShareId != null)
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
                  return const _EmptyHistory();
                }

                final groups = _groupByDate(visible);
                final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

                final items = <Object>[];
                for (final date in dates) {
                  items.add(date);
                  items.addAll(groups[date]!);
                }

                return RefreshIndicator(
                  color: _primary,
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
                      return _EntryTile(entry: item as LedgerEntry, myId: myId);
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

  static Map<DateTime, List<LedgerEntry>> _groupByDate(List<LedgerEntry> entries) {
    final groups = <DateTime, List<LedgerEntry>>{};
    for (final e in entries) {
      final day = DateTime(e.recordedAt.year, e.recordedAt.month, e.recordedAt.day);
      groups.putIfAbsent(day, () => []).add(e);
    }
    return groups;
  }
}

// ── Balance header ────────────────────────────────────────────────────────────

class _BalanceHeader extends StatelessWidget {
  const _BalanceHeader({
    required this.balance,
    required this.displayName,
    this.onSettle,
  });
  final BalanceSummary? balance;
  final String displayName;
  final VoidCallback? onSettle;

  @override
  Widget build(BuildContext context) {
    if (balance == null || balance!.absBalance < 0.01) {
      return Container(
        width: double.infinity,
        color: AppColors.highlights,
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF5A9E5D), size: 32),
            const SizedBox(height: 6),
            const Text(
              'All settled up',
              style: TextStyle(color: Color(0xFF5A9E5D), fontWeight: FontWeight.w500),
            ),
            Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF5A9E5D), fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    final b = balance!;
    final directionLabel = b.theyOweMe ? 'owes you' : 'You owe';

    return Container(
      width: double.infinity,
      color: AppColors.highlights,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        children: [
          Text(
            b.theyOweMe ? displayName : directionLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.generalText, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          Text(
            b.theyOweMe ? directionLabel : displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.generalText, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            _fmt(b.absBalance),
            style: const TextStyle(
              color: Color(0xFF1A1A1A),
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: onSettle,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF61428A),
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            child: const Text('Settle up'),
          ),
        ],
      ),
    );
  }
}

// ── Date header ───────────────────────────────────────────────────────────────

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

// ── Entry tile ────────────────────────────────────────────────────────────────

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.myId});
  final LedgerEntry entry;
  final String myId;

  @override
  Widget build(BuildContext context) {
    // Settlements/write-offs are displayed neutrally — their from/to direction
    // is inverted vs expense_splits so iOwe logic does not apply to them.
    if (entry.isSettlement || entry.isWriteOff) {
      final icon = entry.isWriteOff
          ? Icons.do_not_disturb_rounded
          : Icons.handshake_rounded;
      final title = entry.isWriteOff
          ? (entry.note ?? 'Write-off')
          : (entry.note ?? 'Settlement');
      return ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.grey.shade100,
          child: Icon(icon, color: Colors.grey.shade600, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(
          entry.isWriteOff ? 'Forgiven' : 'Settled',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        trailing: Text(
          _fmt(entry.amount),
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
              fontSize: 15),
        ),
      );
    }

    final iOwe = entry.fromUserId == myId;
    final color = iOwe ? Color(0xFFD45248) : Color(0xFF5A9E5D);
    final sign = iOwe ? '−' : '+';
    final title = entry.expenseTitle ?? 'Expense';

    return ListTile(
      onTap: entry.expenseId != null
          ? () => context.push('/expense/${entry.expenseId}')
          : null,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.1),
        child: Icon(Icons.receipt_rounded, color: color, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(
        iOwe ? 'You owe' : 'Owed to you',
        style: TextStyle(fontSize: 12, color: color),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$sign ${_fmt(entry.amount)}',
            style:
                TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 15),
          ),
          if (entry.expenseId != null)
            const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_rounded, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text('No transactions yet',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ── Person detail skeleton ────────────────────────────────────────────────────

class _PersonDetailSkeleton extends StatelessWidget {
  const _PersonDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        // 3 list tile skeletons
        ...List.generate(
          3,
          (_) => const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Skeleton(width: 40, height: 40, borderRadius: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Skeleton(width: 160, height: 14),
                ),
                SizedBox(width: 12),
                Skeleton(width: 70, height: 14),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
