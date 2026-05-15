import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/swipe_to_settle.dart';
import '../../core/widgets/v2_bottom_sheet.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../models/balance_summary.dart';
import '../../models/settlement_context.dart';
import '../../providers/expense_prefill_provider.dart';
import '../../providers/home_provider.dart';

// ── Formatters ────────────────────────────────────────────────────────────────

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v.abs());

// ── All People Screen ─────────────────────────────────────────────────────────

class AllPeopleScreen extends ConsumerStatefulWidget {
  const AllPeopleScreen({super.key});

  @override
  ConsumerState<AllPeopleScreen> createState() => _AllPeopleScreenState();
}

class _AllPeopleScreenState extends ConsumerState<AllPeopleScreen> {
  bool _showSettled = false;

  @override
  Widget build(BuildContext context) {
    final homeAsync = ref.watch(homeDataProvider);

    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text(
          'People',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        centerTitle: false,
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: null,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/expense/new'),
        child: Icon(Icons.add_rounded),
      ),
      body: homeAsync.when(
        loading: () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const V2SkeletonList(count: 4),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  'Loading your balances...',
                  style: TextStyle(
                    fontSize: 14,
                    color: context.appTextColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ],
        ),
        error: (e, _) => V2ErrorState(
          title: "Couldn't load your balances",
          onRetry: () => ref.refresh(homeDataProvider),
        ),
        data: (data) {
          final outstanding = data.balances; // already sorted by absBalance desc
          final settled = data.settledBalances;

          if (outstanding.isEmpty && settled.isEmpty) {
            return V2EmptyState(
              icon: Icons.person_outline_rounded,
              title: 'No contacts yet',
              subtitle: 'Add contacts to start splitting expenses',
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(homeDataProvider.future),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // ── Outstanding people ─────────────────────────────────────
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _PersonTile(balance: outstanding[i]),
                    childCount: outstanding.length,
                  ),
                ),

                // ── Settled sub-row ────────────────────────────────────────
                if (settled.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _showSettled = !_showSettled),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        child: Row(
                          children: [
                            Text(
                              'Settled (${settled.length})',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: context.appTextColor
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _showSettled
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color:
                                  context.appTextColor.withValues(alpha: 0.6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeInOutCubic,
                      child: _showSettled
                          ? Column(
                              children: settled
                                  .map((b) => _PersonTile(
                                        balance: b,
                                        isSettled: true,
                                      ))
                                  .toList(),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],

                SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Person tile ───────────────────────────────────────────────────────────────

class _PersonTile extends ConsumerWidget {
  const _PersonTile({required this.balance, this.isSettled = false});
  final BalanceSummary balance;
  final bool isSettled;

  void _showActionSheet(BuildContext ctx, WidgetRef ref) {
    HapticFeedback.selectionClick();
    final id = balance.contactId ?? balance.userId;
    showV2BottomSheet<void>(
      context: ctx,
      heightFraction: 0.36,
      builder: (_) => Column(
        children: [
          _SheetItem(
            icon: Icons.edit_outlined,
            label: 'Edit contact',
            onTap: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              if (id != null) ctx.push('/contacts/$id/edit');
            },
          ),
          _SheetItem(
            icon: Icons.handshake_outlined,
            label: 'Settle now',
            onTap: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              ctx.push('/settle', extra: SettlementContext(balance: balance));
            },
          ),
          _SheetItem(
            icon: Icons.add_circle_outline,
            label: 'Record new expense',
            onTap: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              ref.read(expensePrefillProvider.notifier).state =
                  ExpensePrefill(prefillPersonId: id);
              ctx.push('/expense/new');
            },
          ),
          _SheetCancel(onTap: () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = balance.contactId ?? balance.userId;
    final name = balance.displayName;

    if (isSettled) {
      return InkWell(
        onTap: id != null ? () => context.push('/person/$id') : null,
        onLongPress: () => _showActionSheet(context, ref),
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                MonogramAvatar(displayName: name, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: context.appTextColor.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.appPositiveLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Settled',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.positive,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final amountColor =
        balance.theyOweMe ? AppColors.positive : AppColors.negative;
    final directionLabel = balance.theyOweMe ? 'owes you' : 'you owe';
    final metaLine = _metaLine(balance, context);

    final tile = InkWell(
      onTap: id != null ? () => context.push('/person/$id') : null,
      onLongPress: () => _showActionSheet(context, ref),
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MonogramAvatar(displayName: name, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: context.appTextColor,
                      ),
                    ),
                    if (metaLine != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        metaLine.text,
                        style: TextStyle(fontSize: 12, color: metaLine.color),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    directionLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appTextColor.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _fmt(balance.absBalance),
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

    return SwipeToSettle(
      onSettle: () =>
          context.push('/settle', extra: SettlementContext(balance: balance)),
      child: tile,
    );
  }

  _MetaLine? _metaLine(BalanceSummary balance, BuildContext context) {
    if (balance.oldestShareDate == null) return null;
    final days = DateTime.now().difference(balance.oldestShareDate!).inDays;
    if (days >= 30) {
      return _MetaLine('Overdue for 30+ days', AppColors.negative);
    }
    if (days >= 7) {
      return _MetaLine('Overdue for ${days}d', AppColors.overdueAmber);
    }
    return _MetaLine('${days}d', context.appTextColor.withValues(alpha: 0.6));
  }
}

class _MetaLine {
  const _MetaLine(this.text, this.color);
  final String text;
  final Color color;
}

// ── Action sheet helpers ──────────────────────────────────────────────────────

class _SheetItem extends StatelessWidget {
  const _SheetItem(
      {required this.icon,
      required this.label,
      required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.appTextColor;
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
