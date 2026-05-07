import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../models/ledger_entry.dart';
import '../../providers/ledger_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);
const _primary = Color(0xFFFF850F);

class LedgerScreen extends ConsumerWidget {
  const LedgerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledgerAsync = ref.watch(ledgerEntriesProvider);
    final myId = supabase.auth.currentUser?.id ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ledger', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
      ),
      body: ledgerAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _primary)),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text('Failed to load', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => ref.refresh(ledgerEntriesProvider),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _primary, foregroundColor: Colors.white),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (entries) {
          // Match reversals to their originals via expense_share_id.
          // This correctly handles both delete (all splits reversed → disappear)
          // and edit (old splits reversed + new splits added → only new splits show).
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
            return const _EmptyLedger();
          }

          final groups = _groupByDate(visible);
          final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

          // Build a flat list: [header, entry, entry, ..., header, entry, ...]
          final items = <Object>[];
          for (final date in dates) {
            items.add(date);
            items.addAll(groups[date]!);
          }

          return RefreshIndicator(
            color: _primary,
            onRefresh: () => ref.refresh(ledgerEntriesProvider.future),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                if (item is DateTime) return _DateHeader(date: item);
                return _LedgerEntryTile(entry: item as LedgerEntry, myId: myId);
              },
            ),
          );
        },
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
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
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

class _LedgerEntryTile extends StatelessWidget {
  const _LedgerEntryTile({required this.entry, required this.myId});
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

class _EmptyLedger extends StatelessWidget {
  const _EmptyLedger();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.receipt_long_outlined, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text('No transactions yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Add an expense to get started',
              style: TextStyle(color: Colors.grey.shade600)),
        ],
      ),
    );
  }
}
