import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../models/balance_summary.dart';
import '../../models/expense.dart';
import '../../models/settlement_context.dart';
import '../../models/tag_member_balance.dart';
import '../../providers/contact_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';
import '../../repositories/tags_repository.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);
const _primary = Color(0xFF61428A);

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

    return Scaffold(
      appBar: AppBar(title: Text(tagName), centerTitle: false),
      body: RefreshIndicator(
        color: _primary,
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
            _TagBalanceHeader(tagBalance: tagBalance, tagName: tagName),

            _SectionHeader('Members'),
            memberBalancesAsync.when(
              loading: () => const _Loader(),
              error: (e, _) => _ErrorRow('$e'),
              data: (members) => members.isEmpty
                  ? const _EmptyRow('All settled up')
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

            _SimplifiedSettlementCard(tagId: tagId),

            _SectionHeader('Expenses'),
            expensesAsync.when(
              loading: () => const _Loader(),
              error: (e, _) => _ErrorRow('$e'),
              data: (expenses) => expenses.isEmpty
                  ? const _EmptyRow('No expenses yet')
                  : Column(
                      children: expenses
                          .map((e) => _ExpenseRow(expense: e))
                          .toList(),
                    ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

// ── Balance header ─────────────────────────────────────────────────────────────

class _TagBalanceHeader extends StatelessWidget {
  const _TagBalanceHeader({required this.tagBalance, required this.tagName});
  final TagBalance? tagBalance;
  final String tagName;

  @override
  Widget build(BuildContext context) {
    if (tagBalance == null || tagBalance!.absBalance < 0.01) {
      return Container(
        width: double.infinity,
        color: AppColors.highlights,
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Icon(Icons.check_circle_outline,
                color: Color(0xFF5A9E5D), size: 32),
            const SizedBox(height: 6),
            Text(
              'All settled up in $tagName',
              style: TextStyle(
                  color: Color(0xFF5A9E5D), fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
    }

    final b = tagBalance!;
    final labelColor =
        b.theyOweMe ? Color(0xFF5A9E5D) : Color(0xFFD45248);
    final message = b.theyOweMe ? 'Net owed to you' : 'Net you owe';

    return Container(
      width: double.infinity,
      color: AppColors.highlights,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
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

// ── Member tile ────────────────────────────────────────────────────────────────

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.onTap});
  final TagMemberBalance member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color =
        member.theyOweMe ? Color(0xFF5A9E5D) : Color(0xFFD45248);
    final label = member.theyOweMe ? 'owes you' : 'you owe';

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: AppColors.highlights,
        child: Text(
          member.displayName.isNotEmpty
              ? member.displayName[0].toUpperCase()
              : '?',
          style: const TextStyle(
              color: AppColors.primary, fontWeight: FontWeight.bold),
        ),
      ),
      title:
          Text(member.displayName, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle:
          Text(label, style: TextStyle(fontSize: 12, color: color)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _fmt(member.absBalance),
            style: TextStyle(
                fontWeight: FontWeight.bold, color: color, fontSize: 15),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
        ],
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
          const SnackBar(content: Text('Nothing left to settle in this tag')),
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
      margin: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE0D8D0)),
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.auto_fix_high_outlined, color: _primary, size: 28),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Simplified Settlement',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15)),
                  SizedBox(height: 2),
                  Text('Settle everyone with the fewest transfers',
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _primary),
                  )
                : TextButton(
                    onPressed: _suggest,
                    child: const Text('View',
                        style: TextStyle(color: _primary)),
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
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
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
                Icon(Icons.auto_fix_high_outlined, color: _primary),
                SizedBox(width: 8),
                Text('Suggested Settlement',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 17)),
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
              leading: const Icon(Icons.arrow_forward, color: _primary),
              title: Text('$fromName pays $toName',
                  style: const TextStyle(fontWeight: FontWeight.w500)),
              trailing: Text(_fmt(amount),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15)),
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

// ── Expense row ───────────────────────────────────────────────────────────────

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.expense});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM');
    return ListTile(
      onTap: () => context.push('/expense/${expense.id}'),
      leading: CircleAvatar(
        backgroundColor: AppColors.highlights,
        child: const Icon(Icons.receipt_outlined, color: AppColors.primary, size: 20),
      ),
      title: Text(expense.title,
          style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(dateFmt.format(expense.expenseDate),
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _fmt(expense.totalAmount),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
        ],
      ),
    );
  }
}

// ── Shared helpers ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade500,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _Loader extends StatelessWidget {
  const _Loader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Center(child: CircularProgressIndicator(color: _primary)),
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text('Error: $message',
          style: const TextStyle(color: Color(0xFFD45248))),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(message,
          style: TextStyle(color: Colors.grey.shade500)),
    );
  }
}
