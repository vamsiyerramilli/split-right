import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../models/balance_summary.dart';
import '../../models/ledger_entry.dart';
import '../../providers/contact_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);
const _primary = Color(0xFFFF850F);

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
          _BalanceHeader(balance: balance, displayName: displayName),

          // Transaction history
          Expanded(
            child: ledgerAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: _primary)),
              error: (e, _) => Center(child: Text('Error: $e')),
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
  const _BalanceHeader({required this.balance, required this.displayName});
  final BalanceSummary? balance;
  final String displayName;

  @override
  Widget build(BuildContext context) {
    if (balance == null || balance!.absBalance < 0.01) {
      return Container(
        width: double.infinity,
        color: Colors.green.shade50,
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.green.shade600, size: 32),
            const SizedBox(height: 6),
            Text(
              'All settled up with $displayName',
              style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    final b = balance!;
    final labelColor = b.theyOweMe ? Colors.green.shade700 : Colors.red.shade700;
    final message = b.theyOweMe
        ? '$displayName owes you'
        : 'You owe $displayName';

    return Container(
      width: double.infinity,
      color: const Color(0xFFFFF8F0),
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Text(message, style: TextStyle(color: labelColor, fontSize: 14)),
          const SizedBox(height: 6),
          Text(
            _fmt(b.absBalance),
            style: const TextStyle(
              color: Color(0xFF1A1A1A),
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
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
    final iOwe = entry.fromUserId == myId;
    final color = iOwe ? Colors.red.shade700 : Colors.green.shade700;
    final sign = iOwe ? '−' : '+';

    final String title;
    final IconData icon;
    if (entry.isSettlement) {
      title = entry.note ?? 'Settlement';
      icon = Icons.handshake_outlined;
    } else if (entry.isWriteOff) {
      title = entry.note ?? 'Write-off';
      icon = Icons.do_not_disturb_outlined;
    } else {
      title = entry.expenseTitle ?? 'Expense';
      icon = Icons.receipt_outlined;
    }

    return ListTile(
      onTap: entry.expenseId != null
          ? () => context.push('/expense/${entry.expenseId}')
          : null,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.1),
        child: Icon(icon, color: color, size: 20),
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
            style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 15),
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
          Icon(Icons.receipt_long_outlined, size: 56, color: Colors.grey.shade400),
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
