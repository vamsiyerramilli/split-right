import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../models/ledger_entry.dart';
import '../../providers/ledger_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);
const _primary = Color(0xFF61428A);

// One display row in the ledger — either an aggregated expense or a
// settlement/write-off.
class _LedgerRow {
  const _LedgerRow({
    required this.title,
    required this.amount,
    required this.iOwe,
    required this.date,
    required this.isSettlement,
    required this.isWriteOff,
    this.expenseId,
    this.tagName,
    this.note,
  });

  final String title;
  final double amount;
  final bool iOwe;
  final DateTime date;
  final bool isSettlement;
  final bool isWriteOff;
  final String? expenseId;
  final String? tagName;
  final String? note;
}

// Collapses ledger_entries into one row per expense (summing amounts) and
// keeps settlement / write-off entries as individual rows.
List<_LedgerRow> _buildRows(List<LedgerEntry> entries, String myId) {
  final reversedShareIds = entries
      .where((e) => e.entryType == 'expense_reversal' && e.expenseShareId != null)
      .map((e) => e.expenseShareId!)
      .toSet();

  // expense_id → accumulated row data
  final Map<String, ({String title, double amount, bool iOwe, DateTime date, String? tagName})> expMap = {};
  final List<_LedgerRow> nonExpense = [];

  for (final e in entries) {
    if (e.entryType == 'expense_reversal') continue;
    if (e.entryType == 'expense_split' &&
        e.expenseShareId != null &&
        reversedShareIds.contains(e.expenseShareId)) {
      continue;
    }

    if (e.entryType == 'expense_split' && e.expenseId != null) {
      final iOwe = e.fromUserId == myId;
      final existing = expMap[e.expenseId!];
      expMap[e.expenseId!] = (
        title: e.expenseTitle ?? 'Expense',
        amount: (existing?.amount ?? 0) + e.amount,
        iOwe: iOwe,
        date: existing?.date ?? e.recordedAt,
        tagName: e.expenseTagName ?? existing?.tagName,
      );
    } else if (e.isSettlement || e.isWriteOff) {
      nonExpense.add(_LedgerRow(
        title: e.note ?? (e.isWriteOff ? 'Write-off' : 'Settlement'),
        amount: e.amount,
        iOwe: false,
        date: e.recordedAt,
        isSettlement: e.isSettlement,
        isWriteOff: e.isWriteOff,
        note: e.note,
      ));
    }
  }

  final expenseRows = expMap.entries.map((kv) => _LedgerRow(
        title: kv.value.title,
        amount: kv.value.amount,
        iOwe: kv.value.iOwe,
        date: kv.value.date,
        isSettlement: false,
        isWriteOff: false,
        expenseId: kv.key,
        tagName: kv.value.tagName,
      ));

  return [...expenseRows, ...nonExpense]..sort((a, b) => b.date.compareTo(a.date));
}

class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  String? _selectedTag; // null = "All"

  static Map<DateTime, List<_LedgerRow>> _groupByMonth(List<_LedgerRow> rows) {
    final groups = <DateTime, List<_LedgerRow>>{};
    for (final r in rows) {
      final month = DateTime(r.date.year, r.date.month);
      groups.putIfAbsent(month, () => []).add(r);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final ledgerAsync = ref.watch(ledgerEntriesProvider);
    final myId = supabase.auth.currentUser?.id ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ledger', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
      ),
      body: ledgerAsync.when(
        loading: () => const _LedgerSkeleton(),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Color(0xFFD45248)),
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
          final rows = _buildRows(entries, myId);

          if (rows.isEmpty) {
            return const _EmptyLedger();
          }

          final tagNames = rows
              .map((r) => r.tagName)
              .whereType<String>()
              .toSet()
              .toList()
            ..sort();

          final filteredRows = _selectedTag == null
              ? rows
              : rows.where((r) => r.tagName == _selectedTag).toList();

          Widget listContent;
          if (filteredRows.isEmpty) {
            listContent = const Center(child: Text('No entries for this tag'));
          } else {
            final groups = _groupByMonth(filteredRows);
            final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

            final items = <Object>[];
            for (final date in dates) {
              items.add(date);
              items.addAll(groups[date]!);
            }

            listContent = RefreshIndicator(
              color: _primary,
              onRefresh: () => ref.refresh(ledgerEntriesProvider.future),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  if (item is DateTime) return _DateHeader(date: item);
                  return _RowTile(row: item as _LedgerRow);
                },
              ),
            );
          }

          return Column(
            children: [
              if (tagNames.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    children: [
                      FilterChip(
                        label: Text(
                          'All',
                          style: TextStyle(
                            color: _selectedTag == null
                                ? AppColors.textOnDark
                                : AppColors.generalText,
                            fontSize: 14,
                          ),
                        ),
                        selected: _selectedTag == null,
                        onSelected: (_) =>
                            setState(() => _selectedTag = null),
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.highlights,
                        checkmarkColor: AppColors.textOnDark,
                        showCheckmark: false,
                        labelPadding:
                            const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 0),
                      ),
                      const SizedBox(width: 8),
                      ...tagNames.map((tag) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(
                                tag,
                                style: TextStyle(
                                  color: _selectedTag == tag
                                      ? AppColors.textOnDark
                                      : AppColors.generalText,
                                  fontSize: 14,
                                ),
                              ),
                              selected: _selectedTag == tag,
                              onSelected: (_) =>
                                  setState(() => _selectedTag = tag),
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.highlights,
                              checkmarkColor: AppColors.textOnDark,
                              showCheckmark: false,
                              labelPadding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 0),
                            ),
                          )),
                    ],
                  ),
                ),
              Expanded(child: listContent),
            ],
          );
        },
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
    final label = (date.year == now.year && date.month == now.month)
        ? 'This month'
        : DateFormat('MMMM yyyy').format(date);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.generalText,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ── Row tile ──────────────────────────────────────────────────────────────────

class _LedgerIcon extends StatelessWidget {
  const _LedgerIcon({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.highlights,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primary, width: 1),
      ),
      child: Center(child: Icon(icon, color: color, size: 20)),
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.row});
  final _LedgerRow row;

  @override
  Widget build(BuildContext context) {
    if (row.isSettlement || row.isWriteOff) {
      return InkWell(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _LedgerIcon(
                icon: row.isWriteOff
                    ? Icons.do_not_disturb_outlined
                    : Icons.handshake_outlined,
                color: AppColors.generalText,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(row.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                            color: AppColors.generalText)),
                    Text(
                      row.isWriteOff ? 'Forgiven' : 'Settled',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.generalText),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(DateFormat('d MMM').format(row.date),
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.generalText)),
                  Text(_fmt(row.amount),
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.generalText)),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final color = row.iOwe ? AppColors.negative : AppColors.positive;
    final sign = row.iOwe ? '−' : '+';

    return InkWell(
      onTap: row.expenseId != null
          ? () => context.push('/expense/${row.expenseId}')
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _LedgerIcon(
              icon: Icons.receipt_outlined,
              color: color,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(row.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                          color: AppColors.generalText)),
                  Text(
                    [
                      row.iOwe ? 'You owe' : 'Owed to you',
                      if (row.tagName != null) row.tagName!,
                    ].join(' · '),
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(DateFormat('d MMM').format(row.date),
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.generalText)),
                Text('$sign ${_fmt(row.amount)}',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ],
            ),
          ],
        ),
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
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Add an expense to get started',
              style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.push('/expense/new'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Add expense'),
          ),
        ],
      ),
    );
  }
}

// ── Ledger skeleton ───────────────────────────────────────────────────────────

class _LedgerSkeleton extends StatelessWidget {
  const _LedgerSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        // Date header skeleton
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Skeleton(width: 80, height: 11),
        ),
        // 4 list tile skeletons
        ...List.generate(
          4,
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
