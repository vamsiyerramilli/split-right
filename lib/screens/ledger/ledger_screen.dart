import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/summary_pill.dart';
import '../../core/widgets/v2_bottom_sheet.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_filter_chip.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../core/widgets/v2_tag_chip.dart';
import '../../models/ledger_entry.dart';
import '../../providers/expense_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/shell_provider.dart';
import '../../repositories/ledger_repository.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

String _compact(double v) {
  final abs = v.abs();
  if (abs >= 100000) return '₹${(abs / 100000).toStringAsFixed(1)}L';
  if (abs >= 1000) return '₹${(abs / 1000).toStringAsFixed(1)}K';
  return '₹${abs.round()}';
}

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
    this.isExpenseSettled = false,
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
  final bool isExpenseSettled;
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

// ── Summary filter state ──────────────────────────────────────────────────────

enum _SummaryFilter { none, iOwe, owedToMe }

// ── Screen ────────────────────────────────────────────────────────────────────

class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  String? _selectedTag; // null = "All"
  _SummaryFilter _activeFilter = _SummaryFilter.none;
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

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
    ref.listen(tabResetSignalProvider, (prev, next) {
      if (prev == next) return;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
    final ledgerAsync = ref.watch(ledgerEntriesProvider);
    // Totals come from homeDataProvider (expense_shares.settled_amount) — the
    // same source as the home screen — so both screens always show the same numbers.
    final homeAsync = ref.watch(homeDataProvider);
    final sharesAsync = ref.watch(sharesWithContextProvider);
    final myId = supabase.auth.currentUser?.id ?? '';

    final settledExpenseIds = sharesAsync.valueOrNull == null
        ? const <String>{}
        : LedgerRepository.computeSettledExpenseIdsFromShares(
            sharesAsync.valueOrNull!, myId);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'SplitRight',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      body: ledgerAsync.when(
        loading: () => const V2SkeletonList(count: 5),
        error: (e, _) => V2ErrorState(
          title: "Couldn't load ledger",
          onRetry: () => ref.refresh(ledgerEntriesProvider),
        ),
        data: (entries) {
          final rawRows = _buildRows(entries, myId);
          final rows = rawRows.map((r) {
            if (r.expenseId != null && settledExpenseIds.contains(r.expenseId)) {
              return _LedgerRow(
                title: r.title,
                amount: r.amount,
                iOwe: r.iOwe,
                date: r.date,
                isSettlement: r.isSettlement,
                isWriteOff: r.isWriteOff,
                expenseId: r.expenseId,
                tagName: r.tagName,
                note: r.note,
                isExpenseSettled: true,
              );
            }
            return r;
          }).toList();

          if (rows.isEmpty) {
            return V2EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'No transactions yet',
              subtitle: 'Add an expense to get started',
              actionLabel: 'Add expense',
              onAction: () => context.push('/expense/new'),
            );
          }

          // Summary totals from homeDataProvider (share-based, FIFO-aware).
          final home = homeAsync.valueOrNull;
          final double youOweTotal = home?.totalIOwe ?? 0;
          final double owedToYouTotal = home?.totalOwedToMe ?? 0;
          final double netBalance = home?.totalNet ?? 0;

          final tagNames = rows
              .map((r) => r.tagName)
              .whereType<String>()
              .toSet()
              .toList()
            ..sort();

          // Apply tag filter first
          List<_LedgerRow> filteredRows = _selectedTag == null
              ? rows
              : rows.where((r) => r.tagName == _selectedTag).toList();

          // Apply summary pill filter on top of tag filter
          if (_activeFilter == _SummaryFilter.iOwe) {
            filteredRows = filteredRows.where((r) => r.iOwe).toList();
          } else if (_activeFilter == _SummaryFilter.owedToMe) {
            filteredRows = filteredRows
                .where((r) => !r.iOwe && !r.isSettlement && !r.isWriteOff)
                .toList();
          }

          return Column(
            children: [
              // ── Summary bar ──────────────────────────────────────────────
              _SummaryBar(
                netBalance: netBalance,
                youOweTotal: youOweTotal,
                owedToYouTotal: owedToYouTotal,
                activeFilter: _activeFilter,
                onFilterChanged: (f) => setState(() => _activeFilter = f),
              ),

              // ── Filter chips ─────────────────────────────────────────────
              if (tagNames.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    children: [
                      V2FilterChip(
                        label: 'All',
                        selected: _selectedTag == null,
                        onSelected: (_) =>
                            setState(() => _selectedTag = null),
                      ),
                      const SizedBox(width: 8),
                      ...tagNames.map((tag) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: V2TagChip(
                              tagName: tag,
                              selected: _selectedTag == tag,
                              onTap: () => setState(() =>
                                  _selectedTag = _selectedTag == tag ? null : tag),
                            ),
                          )),
                    ],
                  ),
                ),

              // ── List ─────────────────────────────────────────────────────
              Expanded(
                child: _buildList(filteredRows),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildList(List<_LedgerRow> filteredRows) {
    if (filteredRows.isEmpty) {
      return Center(
        child: Text(
          'No entries for this filter',
          style: TextStyle(
            fontSize: 14,
            color: context.appTextColor,
          ),
        ),
      );
    }

    final groups = _groupByMonth(filteredRows);
    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    final items = <Object>[];
    for (final date in dates) {
      items.add(date);
      items.addAll(groups[date]!);
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(ledgerEntriesProvider.future),
      child: ListView.builder(
        controller: _scrollCtrl,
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
}

// ── Summary bar ───────────────────────────────────────────────────────────────

class _SummaryBar extends StatelessWidget {
  const _SummaryBar({
    required this.netBalance,
    required this.youOweTotal,
    required this.owedToYouTotal,
    required this.activeFilter,
    required this.onFilterChanged,
  });

  final double netBalance;
  final double youOweTotal;
  final double owedToYouTotal;
  final _SummaryFilter activeFilter;
  final ValueChanged<_SummaryFilter> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final netColor = netBalance >= 0 ? AppColors.positive : AppColors.negative;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: SummaryPill(
              label: 'Net balance',
              amountText: _compact(netBalance.abs()),
              amountColor: netColor,
              selected: false,
              onTap: null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SummaryPill(
              label: 'You owe',
              amountText: _compact(youOweTotal),
              amountColor: AppColors.negative,
              selected: activeFilter == _SummaryFilter.iOwe,
              onTap: () => onFilterChanged(
                activeFilter == _SummaryFilter.iOwe
                    ? _SummaryFilter.none
                    : _SummaryFilter.iOwe,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SummaryPill(
              label: 'Owed to you',
              amountText: _compact(owedToYouTotal),
              amountColor: AppColors.positive,
              selected: activeFilter == _SummaryFilter.owedToMe,
              onTap: () => onFilterChanged(
                activeFilter == _SummaryFilter.owedToMe
                    ? _SummaryFilter.none
                    : _SummaryFilter.owedToMe,
              ),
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
    final label = (date.year == now.year && date.month == now.month)
        ? 'This month'
        : DateFormat('MMMM yyyy').format(date);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.appTextColor,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

// ── Icon container ────────────────────────────────────────────────────────────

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
        color: context.appHighlights,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary, width: 1),
      ),
      child: Center(child: Icon(icon, color: color, size: 20)),
    );
  }
}

// ── Row tile ──────────────────────────────────────────────────────────────────

class _RowTile extends ConsumerWidget {
  const _RowTile({required this.row});
  final _LedgerRow row;

  void _showExpenseActionSheet(BuildContext ctx, WidgetRef ref) {
    HapticFeedback.selectionClick();
    final expenseId = row.expenseId!;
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
      if (ctx.mounted) ctx.push('/expense/$newId/edit');
    } catch (e) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx)
            .showSnackBar(SnackBar(content: Text('Failed to duplicate: $e')));
      }
    }
  }

  void _showDeleteConfirm(
      BuildContext ctx, WidgetRef ref, String expenseId) {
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
    final isExpense = !row.isSettlement && !row.isWriteOff;
    final dimmed = isExpense && row.isExpenseSettled;

    final IconData icon;
    final Color iconColor;
    final String subtitle;
    final Color amountColor;
    final String amountText;

    if (isExpense) {
      icon = Icons.receipt_rounded;
      final baseColor = row.iOwe ? AppColors.negative : AppColors.positive;
      iconColor = dimmed ? baseColor.withValues(alpha: 0.4) : baseColor;
      subtitle = row.iOwe ? 'You owe' : 'Owed to you';
      amountColor = dimmed
          ? context.appTextColor.withValues(alpha: 0.4)
          : baseColor;
      final sign = row.iOwe ? '−' : '+';
      amountText = '$sign ${_fmt(row.amount)}';
    } else if (row.isWriteOff) {
      icon = Icons.do_not_disturb_rounded;
      iconColor = context.appTextColor;
      subtitle = 'Forgiven';
      amountColor = context.appTextColor;
      amountText = _fmt(row.amount);
    } else {
      // settlement
      icon = Icons.handshake_rounded;
      iconColor = context.appTextColor;
      subtitle = 'Settled';
      amountColor = context.appTextColor;
      amountText = _fmt(row.amount);
    }

    return InkWell(
      onTap: isExpense && row.expenseId != null
          ? () => context.push('/expense/${row.expenseId}')
          : null,
      onLongPress: isExpense && row.expenseId != null
          ? () => _showExpenseActionSheet(context, ref)
          : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left icon container
              _LedgerIcon(icon: icon, color: iconColor),
              const SizedBox(width: 12),

              // Center: title + subtitle row
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      row.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: context.appTextColor.withValues(
                            alpha: dimmed ? 0.45 : 1.0),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.appTextColor.withValues(
                                alpha: dimmed ? 0.35 : 0.6),
                          ),
                        ),
                        if (dimmed) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: context.appPositiveLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Settled',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.positive,
                              ),
                            ),
                          ),
                        ] else if (row.tagName != null) ...[
                          const SizedBox(width: 6),
                          V2TagChip(
                            tagName: row.tagName!,
                            showRemove: false,
                          ),
                        ],
                        if (!dimmed && row.tagName == null && row.note != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              row.note!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.appTextColor.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Right: date + amount
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormat('d MMM').format(row.date),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appTextColor.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    amountText,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: amountColor,
                    ),
                  ),
                ],
              ),
            ],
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
