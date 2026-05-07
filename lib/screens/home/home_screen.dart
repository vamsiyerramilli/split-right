import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/skeleton.dart';
import '../../models/balance_summary.dart';
import '../../providers/home_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

const _primary = Color(0xFFFF850F);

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
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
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
                            ?.copyWith(color: Colors.grey.shade600, letterSpacing: 0.5),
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
                              foregroundColor: Colors.grey.shade600,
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
                                  ?.copyWith(color: Colors.grey.shade600, letterSpacing: 0.5),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _showSettled
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                              size: 18,
                              color: Colors.grey.shade600,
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
                            ?.copyWith(color: Colors.grey.shade600, letterSpacing: 0.5),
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
                              foregroundColor: Colors.grey.shade600,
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

class _SummaryCards extends StatefulWidget {
  const _SummaryCards({required this.data});
  final HomeData data;

  @override
  State<_SummaryCards> createState() => _SummaryCardsState();
}

class _SummaryCardsState extends State<_SummaryCards> {
  int _page = 0;
  final _controller = PageController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cards = [
      _CardData(
        label: 'Net balance',
        amount: widget.data.totalNet,
        forceColor: widget.data.totalNet == 0
            ? Colors.white
            : widget.data.totalNet > 0
                ? Colors.green.shade100
                : Colors.red.shade100,
        amountColor: widget.data.totalNet == 0
            ? Colors.white
            : widget.data.totalNet > 0
                ? Colors.green.shade200
                : Colors.red.shade200,
      ),
      _CardData(
        label: 'You owe',
        amount: widget.data.totalIOwe,
        forceColor: Colors.red.shade100,
        amountColor: Colors.red.shade200,
      ),
      _CardData(
        label: 'Owed to you',
        amount: widget.data.totalOwedToMe,
        forceColor: Colors.green.shade100,
        amountColor: Colors.green.shade200,
      ),
    ];

    return Container(
      color: _primary,
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 20),
      child: Column(
        children: [
          SizedBox(
            height: 120,
            child: PageView.builder(
              controller: _controller,
              itemCount: cards.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => _SummaryCard(data: cards[i]),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              cards.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _page == i ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: _page == i ? 1 : 0.4),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardData {
  _CardData({required this.label, required this.amount, required this.forceColor, required this.amountColor});
  final String label;
  final double amount;
  final Color forceColor;
  final Color amountColor;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.data});
  final _CardData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            data.label,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Text(
            _fmt(data.amount.abs()),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 38,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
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

    if (isSettled) {
      return ListTile(
        onTap: () {
          final id = balance.contactId ?? balance.userId;
          if (id != null) context.push('/person/$id');
        },
        leading: CircleAvatar(
          backgroundColor: Colors.grey.shade200,
          child: Text(initial, style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
        ),
        title: Text(name, style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey.shade600)),
        subtitle: Text('settled', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _fmt(0),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey.shade500),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: Colors.grey.shade400),
          ],
        ),
      );
    }

    final color = balance.theyOweMe ? Colors.green.shade700 : Colors.red.shade700;
    final label = balance.theyOweMe ? 'owes you' : 'you owe';

    String subtitleText = label;
    if (balance.oldestShareDate != null) {
      final days = DateTime.now().difference(balance.oldestShareDate!).inDays;
      subtitleText = '$label · ${days}d';
    }

    return ListTile(
      onTap: () {
        final id = balance.contactId ?? balance.userId;
        if (id != null) context.push('/person/$id');
      },
      leading: CircleAvatar(
        backgroundColor: _primary.withValues(alpha: 0.15),
        child: Text(initial, style: const TextStyle(color: _primary, fontWeight: FontWeight.bold)),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(subtitleText, style: TextStyle(fontSize: 12, color: color)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _fmt(balance.absBalance),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: Colors.grey),
        ],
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
    final color = tagBalance.theyOweMe ? Colors.green.shade700 : Colors.red.shade700;
    final label = tagBalance.theyOweMe ? 'net owed to you' : 'net you owe';

    return ListTile(
      onTap: () => context.push('/tag/${tagBalance.tagId}'),
      leading: CircleAvatar(
        backgroundColor: _primary.withValues(alpha: 0.15),
        child: const Icon(Icons.label_outline, color: _primary, size: 20),
      ),
      title: Text(tagBalance.tagName, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(label, style: TextStyle(fontSize: 12, color: color)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _fmt(tagBalance.absBalance),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
          ),
          const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
        ],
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
          Icon(Icons.check_circle_outline, size: 56, color: Colors.green.shade400),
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
