import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/utils/tag_colour.dart';
import '../../core/utils/tag_icon.dart';
import '../../core/widgets/glass_container.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../models/balance_summary.dart';
import '../../models/expense.dart';
import '../../models/settlement_context.dart';
import '../../models/tag_member_balance.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_prefill_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';
import '../../repositories/tags_repository.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

class TagDetailScreen extends ConsumerWidget {
  const TagDetailScreen({super.key, required this.tagId});
  final String tagId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeDataProvider);
    final memberBalancesAsync = ref.watch(tagMemberBalancesProvider(tagId));
    final expensesAsync = ref.watch(tagExpensesProvider(tagId));

    final tagBalance = homeAsync.valueOrNull?.tagBalances
        .where((t) => t.tagId == tagId)
        .firstOrNull;
    final tagName = tagBalance?.tagName ?? 'Tag';
    final tagColor = colourForTag(tagName);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(tagName, overflow: TextOverflow.ellipsis),
        centerTitle: false,
        backgroundColor: AppColors.surface,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () {
          ref.read(expensePrefillProvider.notifier).state =
              ExpensePrefill(prefillTagId: tagId);
          context.push('/expense/new');
        },
        child: const Icon(Icons.add_rounded),
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          await Future.wait([
            ref.refresh(homeDataProvider.future),
            ref.refresh(tagMemberBalancesProvider(tagId).future),
            ref.refresh(tagExpensesProvider(tagId).future),
          ]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            // ── Balance card ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _TagBalanceCard(
                tagBalance: tagBalance,
                tagName: tagName,
                tagColor: tagColor,
              ),
            ),

            const SizedBox(height: 16),

            // ── Members section ───────────────────────────────────────────
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Members',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.generalText,
                ),
              ),
            ),

            memberBalancesAsync.when(
              loading: () => const V2SkeletonList(count: 3),
              error: (e, _) => V2ErrorState(
                title: "Couldn't load members",
                onRetry: () =>
                    ref.refresh(tagMemberBalancesProvider(tagId)),
              ),
              data: (members) => members.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Text(
                        'All settled up',
                        style: TextStyle(
                          color: AppColors.positive,
                          fontSize: 14,
                        ),
                      ),
                    )
                  : Column(
                      children: members
                          .map((m) => _MemberTile(
                                member: m,
                                onTap: () => context.push(
                                  '/settle',
                                  extra: SettlementContext(
                                    balance: BalanceSummary(
                                      contactId: m.contactId,
                                      userId: m.userId,
                                      displayName: m.displayName,
                                      netBalance: m.netBalance,
                                    ),
                                    tagId: tagId,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
            ),

            // ── Simplified settlement card ─────────────────────────────────
            _SimplifiedSettlementCard(tagId: tagId),

            const SizedBox(height: 16),

            // ── Expenses section ──────────────────────────────────────────
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Expenses',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.generalText,
                ),
              ),
            ),

            expensesAsync.when(
              loading: () => const V2SkeletonList(count: 3),
              error: (e, _) => V2ErrorState(
                title: "Couldn't load expenses",
                onRetry: () => ref.refresh(tagExpensesProvider(tagId)),
              ),
              data: (expenses) => expenses.isEmpty
                  ? const V2EmptyState(
                      icon: Icons.receipt_rounded,
                      title: 'No expenses for this tag yet',
                    )
                  : Column(
                      children: expenses
                          .map((e) => _ExpenseRow(expense: e))
                          .toList(),
                    ),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}

// ── Tag balance card ───────────────────────────────────────────────────────────

class _TagBalanceCard extends StatelessWidget {
  const _TagBalanceCard({
    required this.tagBalance,
    required this.tagName,
    required this.tagColor,
  });
  final TagBalance? tagBalance;
  final String tagName;
  final Color tagColor;

  @override
  Widget build(BuildContext context) {
    // State B — all settled
    if (tagBalance == null || tagBalance!.absBalance < 0.01) {
      return GlassContainer(
        borderRadius: 16,
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(iconForTag(tagName), size: 24, color: tagColor),
            const SizedBox(width: 10),
            const Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.positive,
              size: 24,
            ),
            const SizedBox(width: 8),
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
    final b = tagBalance!;
    final directionLabel = b.theyOweMe ? 'Net owed to you' : 'Net you owe';

    return GlassContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Tag icon
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tagColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(iconForTag(tagName), size: 20, color: tagColor),
          ),
          const SizedBox(width: 10),

          // Tag name + direction label
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tagName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.generalText,
                  ),
                ),
                Text(
                  directionLabel,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.generalText.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Amount in tag colour
          Text(
            _fmt(b.absBalance),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: tagColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Member tile ────────────────────────────────────────────────────────────────

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.onTap});
  final TagMemberBalance member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = member.theyOweMe ? AppColors.positive : AppColors.negative;
    final label = member.theyOweMe ? 'owes you' : 'you owe';

    return SizedBox(
      height: 64,
      child: ListTile(
        onTap: onTap,
        leading: MonogramAvatar(displayName: member.displayName, size: 44),
        title: Text(
          member.displayName,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.generalText,
          ),
        ),
        subtitle: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: AppColors.generalText.withValues(alpha: 0.6),
          ),
        ),
        trailing: Text(
          _fmt(member.absBalance),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}

// ── Simplified settlement card ─────────────────────────────────────────────────

class _SimplifiedSettlementCard extends ConsumerStatefulWidget {
  const _SimplifiedSettlementCard({required this.tagId});
  final String tagId;

  @override
  ConsumerState<_SimplifiedSettlementCard> createState() =>
      _SimplifiedSettlementCardState();
}

class _SimplifiedSettlementCardState
    extends ConsumerState<_SimplifiedSettlementCard> {
  bool _loading = false;

  Future<void> _suggest() async {
    setState(() => _loading = true);
    try {
      final transfers =
          await TagsRepository().suggestSettlement(widget.tagId);
      if (!mounted) return;

      if (transfers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Nothing left to settle in this tag')),
        );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => _SettlementSheet(
          transfers: transfers,
          tagId: widget.tagId,
          onConfirmed: () {
            ref.invalidate(sharesWithContextProvider);
            ref.invalidate(homeDataProvider);
            ref.invalidate(ledgerEntriesProvider);
            ref.invalidate(tagMemberBalancesProvider(widget.tagId));
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.auto_fix_high_rounded,
                color: AppColors.primary, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Simplified Settlement',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: AppColors.generalText,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Settle everyone with the fewest transfers',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.generalText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.primary),
                  )
                : TextButton(
                    onPressed: _suggest,
                    child: const Text(
                      'View',
                      style: TextStyle(color: AppColors.primary),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

// ── Settlement bottom sheet ────────────────────────────────────────────────────

class _SettlementSheet extends ConsumerStatefulWidget {
  const _SettlementSheet({
    required this.transfers,
    required this.tagId,
    required this.onConfirmed,
  });
  final List<Map<String, dynamic>> transfers;
  final String tagId;
  final VoidCallback onConfirmed;

  @override
  ConsumerState<_SettlementSheet> createState() => _SettlementSheetState();
}

class _SettlementSheetState extends ConsumerState<_SettlementSheet> {
  bool _confirming = false;

  String _resolveName(
    String? userId,
    String? contactId,
    String myId,
    Map<String, String?> contactNames,
    Map<String, String?> userContactNames,
  ) {
    if (userId == myId) return 'You';
    if (userId != null) return userContactNames[userId] ?? 'Unknown user';
    if (contactId != null) return contactNames[contactId] ?? 'Unknown';
    return 'Unknown';
  }

  Future<void> _confirm() async {
    setState(() => _confirming = true);
    try {
      await TagsRepository()
          .confirmSettlement(widget.transfers, widget.tagId);
      widget.onConfirmed();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settlements recorded!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final myId = supabase.auth.currentUser?.id ?? '';

    final contactNames = {for (final c in contacts) c.id: c.resolvedName};
    final userContactNames = {
      for (final c in contacts)
        if (c.linkedUserId != null) c.linkedUserId!: c.resolvedName,
    };

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(Icons.auto_fix_high_rounded, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  'Suggested Settlement',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: AppColors.generalText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ...widget.transfers.map((t) {
            final fromName = _resolveName(
              t['from_user_id'] as String?,
              t['from_contact_id'] as String?,
              myId,
              contactNames,
              userContactNames,
            );
            final toName = _resolveName(
              t['to_user_id'] as String?,
              t['to_contact_id'] as String?,
              myId,
              contactNames,
              userContactNames,
            );
            final amount = (t['amount'] as num).toDouble();

            return ListTile(
              leading:
                  const Icon(Icons.arrow_forward, color: AppColors.primary),
              title: Text(
                '$fromName pays $toName',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              trailing: Text(
                _fmt(amount),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15),
              ),
            );
          }),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _confirming ? null : _confirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textOnDark,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _confirming
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2),
                          )
                        : const Text('Confirm & settle'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Expense row ────────────────────────────────────────────────────────────────

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.expense});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM');
    return SizedBox(
      height: 64,
      child: ListTile(
        onTap: () => context.push('/expense/${expense.id}'),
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
          child: const Icon(Icons.receipt_rounded,
              color: AppColors.primary, size: 22),
        ),
        title: Text(
          expense.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.generalText,
          ),
        ),
        subtitle: Text(
          dateFmt.format(expense.expenseDate),
          style: TextStyle(
            fontSize: 12,
            color: AppColors.generalText.withValues(alpha: 0.6),
          ),
        ),
        trailing: Text(
          _fmt(expense.totalAmount),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.generalText,
          ),
        ),
      ),
    );
  }
}
