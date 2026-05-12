import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/skeleton.dart';
import '../../models/balance_summary.dart';
import '../../providers/home_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

const _primary = Color(0xFF61428A);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _showAllPeople = false;
  bool _showAllTags = false;
  bool _showSettled = false;

  @override
  Widget build(BuildContext context) {
    final homeAsync = ref.watch(homeDataProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SplitRight', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
      ),
      body: homeAsync.when(
        loading: () => const _HomeScreenSkeleton(),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_rounded, size: 48, color: Color(0xFFD45248)),
                const SizedBox(height: 12),
                Text('Failed to load balances', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text('$e', textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () => ref.refresh(homeDataProvider),
                  style: ElevatedButton.styleFrom(backgroundColor: _primary, foregroundColor: Colors.white),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (data) => RefreshIndicator(
          color: _primary,
          onRefresh: () => ref.refresh(homeDataProvider.future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _SummaryCards(data: data)),
              if (data.isAllSettled)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _AllSettledState(),
                )
              else ...[
                // ── People section ──────────────────────────────────────────
                if (data.balances.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                      child: Text(
                        'People',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(color: AppColors.generalText, letterSpacing: 0.5),
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _BalanceTile(balance: data.balances[i]),
                      childCount: _showAllPeople
                          ? data.balances.length
                          : data.balances.length.clamp(0, 8),
                    ),
                  ),
                  if (data.balances.length > 8)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(fontSize: 13),
                            ),
                            onPressed: () => setState(() => _showAllPeople = !_showAllPeople),
                            child: Text(_showAllPeople
                                ? 'Show less'
                                : 'Show all (${data.balances.length})'),
                          ),
                        ),
                      ),
                    ),
                ],

                // ── Settled section ─────────────────────────────────────────
                if (data.settledBalances.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: InkWell(
                      onTap: () => setState(() => _showSettled = !_showSettled),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                        child: Row(
                          children: [
                            Text(
                              'Settled (${data.settledBalances.length})',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(color: AppColors.generalText, letterSpacing: 0.5),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _showSettled
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              size: 18,
                              color: AppColors.generalText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_showSettled)
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => _BalanceTile(
                          balance: data.settledBalances[i],
                          isSettled: true,
                        ),
                        childCount: data.settledBalances.length,
                      ),
                    ),
                ],

                // ── Tags section ────────────────────────────────────────────
                if (data.tagBalances.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                      child: Text(
                        'Tags',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(color: AppColors.generalText, letterSpacing: 0.5),
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _TagBalanceTile(tagBalance: data.tagBalances[i]),
                      childCount: _showAllTags
                          ? data.tagBalances.length
                          : data.tagBalances.length.clamp(0, 4),
                    ),
                  ),
                  if (data.tagBalances.length > 4)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(fontSize: 13),
                            ),
                            onPressed: () => setState(() => _showAllTags = !_showAllTags),
                            child: Text(_showAllTags ? 'Show less' : 'Show all'),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Summary cards ─────────────────────────────────────────────────────────────

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.data});
  final HomeData data;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final gap = w * 0.075;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gap, vertical: 16),
      child: Row(
        children: [
          Expanded(child: _SummaryCard(label: 'Net balance', amount: data.totalNet)),
          SizedBox(width: gap),
          Expanded(child: _SummaryCard(label: 'You owe', amount: data.totalIOwe)),
          SizedBox(width: gap),
          Expanded(child: _SummaryCard(label: 'Owed to you', amount: data.totalOwedToMe)),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.amount});
  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.highlights, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.highlights.withValues(alpha: 0.6),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.generalText),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _fmt(amount.abs()),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.generalText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Shared icon widget ────────────────────────────────────────────────────────

class _TileIcon extends StatelessWidget {
  const _TileIcon({required this.child, this.faded = false});
  final Widget child;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: faded
            ? AppColors.highlights.withValues(alpha: 0.4)
            : AppColors.highlights,
        shape: BoxShape.circle,
        border: Border.all(
          color: faded
              ? AppColors.primary.withValues(alpha: 0.25)
              : AppColors.primary,
          width: 1,
        ),
      ),
      child: Center(child: child),
    );
  }
}

// ── Balance tile ──────────────────────────────────────────────────────────────

class _BalanceTile extends StatelessWidget {
  const _BalanceTile({required this.balance, this.isSettled = false});
  final BalanceSummary balance;
  final bool isSettled;

  @override
  Widget build(BuildContext context) {
    final name = balance.displayName;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final id = balance.contactId ?? balance.userId;

    if (isSettled) {
      return InkWell(
        onTap: id != null ? () => context.push('/person/$id') : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              _TileIcon(
                faded: true,
                child: Text(initial,
                    style: TextStyle(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    )),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppColors.generalText.withValues(alpha: 0.5))),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade300, size: 18),
            ],
          ),
        ),
      );
    }

    final color = balance.theyOweMe ? AppColors.positive : AppColors.negative;
    final label = balance.theyOweMe ? 'owes you' : 'you owe';
    final days = balance.oldestShareDate != null
        ? '${DateTime.now().difference(balance.oldestShareDate!).inDays}d'
        : null;

    return InkWell(
      onTap: id != null ? () => context.push('/person/$id') : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _TileIcon(
              child: Text(initial,
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: AppColors.generalText,
                          fontSize: 16)),
                  if (days != null)
                    Text(days,
                        style: TextStyle(fontSize: 12, color: color)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        color: color)),
                Text(_fmt(balance.absBalance),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ],
            ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 18),
          ],
        ),
      ),
    );
  }
}

// ── Tag balance tile ──────────────────────────────────────────────────────────

class _TagBalanceTile extends StatelessWidget {
  const _TagBalanceTile({required this.tagBalance});
  final TagBalance tagBalance;

  @override
  Widget build(BuildContext context) {
    final color = tagBalance.theyOweMe ? AppColors.positive : AppColors.negative;
    final label = tagBalance.theyOweMe ? 'net owed to you' : 'net you owe';

    return InkWell(
      onTap: () => context.push('/tag/${tagBalance.tagId}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const _TileIcon(
              child: Icon(Icons.label_rounded, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(tagBalance.tagName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      color: AppColors.generalText,
                      fontSize: 16)),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: TextStyle(fontSize: 12, color: color)),
                Text(_fmt(tagBalance.absBalance),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ],
            ),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 18),
          ],
        ),
      ),
    );
  }
}

// ── All settled state ─────────────────────────────────────────────────────────

class _AllSettledState extends StatelessWidget {
  const _AllSettledState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_rounded, size: 56, color: Color(0xFF5A9E5D)),
          const SizedBox(height: 12),
          Text(
            "You're all settled up",
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Add an expense to track a split',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.push('/expense/new'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Add expense'),
          ),
        ],
      ),
    );
  }
}

// ── Home screen skeleton ──────────────────────────────────────────────────────

class _HomeScreenSkeleton extends StatelessWidget {
  const _HomeScreenSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        // Balance summary card skeleton
        const Padding(
          padding: EdgeInsets.all(16),
          child: Skeleton(height: 120, width: double.infinity, borderRadius: 16),
        ),
        // PEOPLE section header skeleton
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Skeleton(width: 80, height: 12),
        ),
        // 3 list tile skeletons
        ..._buildListTileSkeletons(3),
        // TAGS section header skeleton
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Skeleton(width: 80, height: 12),
        ),
        // 2 list tile skeletons
        ..._buildListTileSkeletons(2),
      ],
    );
  }

  static List<Widget> _buildListTileSkeletons(int count) {
    return List.generate(
      count,
      (_) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Skeleton(width: 40, height: 40, borderRadius: 20),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Skeleton(width: 140, height: 14),
                  SizedBox(height: 6),
                  Skeleton(width: 80, height: 11),
                ],
              ),
            ),
            SizedBox(width: 12),
            Skeleton(width: 60, height: 14),
          ],
        ),
      ),
    );
  }
}
