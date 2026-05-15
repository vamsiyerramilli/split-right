import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/theme.dart';
import '../../core/utils/tag_colour.dart';
import '../../core/utils/tag_icon.dart';
import '../../core/widgets/edit_tag_name_sheet.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/summary_pill.dart';
import '../../core/widgets/swipe_to_settle.dart';
import '../../core/widgets/v2_bottom_sheet.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_section_header.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../models/balance_summary.dart';
import '../../models/settlement_context.dart';
import '../../providers/expense_prefill_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/shell_provider.dart';
import '../../repositories/tags_repository.dart';

// ── Formatters ────────────────────────────────────────────────────────────────

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v.abs());

// Compact format for summary pills — rounds decimals, uses K/L suffixes.
String _compact(double v) {
  final abs = v.abs();
  if (abs >= 100000) return '₹${(abs / 100000).toStringAsFixed(1)}L';
  if (abs >= 1000) return '₹${(abs / 1000).toStringAsFixed(1)}K';
  return '₹${abs.round()}';
}

// ── Filter enum ───────────────────────────────────────────────────────────────

enum _HomeFilter { youOwe, owedToYou }

// ── Home Screen ───────────────────────────────────────────────────────────────

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeFilter? _activeFilter;
  bool _showSettled = false;
  bool _showSettledTags = false;
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _toggleFilter(_HomeFilter filter) {
    setState(() {
      _activeFilter = _activeFilter == filter ? null : filter;
    });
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
    final homeAsync = ref.watch(homeDataProvider);

    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: Text(
          'SplitRight',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.primary),
        ),
        centerTitle: false,
      ),
      body: homeAsync.when(
        loading: () => const _LoadingBody(),
        error: (e, _) => V2ErrorState(
          title: "Couldn't load your balances",
          onRetry: () => ref.refresh(homeDataProvider),
        ),
        data: (data) => _HomeBody(
          data: data,
          activeFilter: _activeFilter,
          showSettled: _showSettled,
          showSettledTags: _showSettledTags,
          onToggleFilter: _toggleFilter,
          onToggleSettled: () => setState(() => _showSettled = !_showSettled),
          onToggleSettledTags: () => setState(() => _showSettledTags = !_showSettledTags),
          onRefresh: () => ref.refresh(homeDataProvider.future),
          scrollController: _scrollCtrl,
        ),
      ),
    );
  }
}

// ── Loading body ──────────────────────────────────────────────────────────────

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    return Column(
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
    );
  }
}

// ── Home body ─────────────────────────────────────────────────────────────────

class _HomeBody extends StatelessWidget {
  const _HomeBody({
    required this.data,
    required this.activeFilter,
    required this.showSettled,
    required this.showSettledTags,
    required this.onToggleFilter,
    required this.onToggleSettled,
    required this.onToggleSettledTags,
    required this.onRefresh,
    required this.scrollController,
  });

  final HomeData data;
  final _HomeFilter? activeFilter;
  final bool showSettled;
  final bool showSettledTags;
  final ValueChanged<_HomeFilter> onToggleFilter;
  final VoidCallback onToggleSettled;
  final VoidCallback onToggleSettledTags;
  final Future<void> Function() onRefresh;
  final ScrollController scrollController;

  /// Whether the tags section should appear first (§13.1).
  bool get _tagsFirst => data.tagBalances.any((t) => t.netBalance.abs() >= 0.01);

  List<BalanceSummary> get _filteredPeople {
    if (activeFilter == null) return data.balances;
    if (activeFilter == _HomeFilter.youOwe) {
      return data.balances.where((b) => b.iOweThem).toList();
    }
    return data.balances.where((b) => b.theyOweMe).toList();
  }

  List<TagBalance> get _filteredTags {
    if (activeFilter == null) return data.tagBalances;
    if (activeFilter == _HomeFilter.youOwe) {
      return data.tagBalances.where((t) => !t.theyOweMe).toList();
    }
    return data.tagBalances.where((t) => t.theyOweMe).toList();
  }

  @override
  Widget build(BuildContext context) {
    final noContacts = data.balances.isEmpty &&
        data.settledBalances.isEmpty &&
        data.tagBalances.isEmpty &&
        data.settledTagBalances.isEmpty;

    final filteredPeople = _filteredPeople;
    final filteredTags = _filteredTags;
    final isFiltered = activeFilter != null;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: CustomScrollView(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // ── Summary pills ────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: SummaryPill(
                      label: 'Net balance',
                      amountText: _compact(data.totalNet),
                      selected: false,
                      amountColor: data.totalNet >= 0
                          ? AppColors.positive
                          : AppColors.negative,
                      onTap: () {
                        // Tapping Net clears active filter
                        if (activeFilter != null) {
                          onToggleFilter(activeFilter!); // toggle off current
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SummaryPill(
                      label: 'You owe',
                      amountText: _compact(data.totalIOwe),
                      selected: activeFilter == _HomeFilter.youOwe,
                      amountColor: AppColors.negative,
                      onTap: () => onToggleFilter(_HomeFilter.youOwe),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SummaryPill(
                      label: 'Owed to you',
                      amountText: _compact(data.totalOwedToMe),
                      selected: activeFilter == _HomeFilter.owedToYou,
                      amountColor: AppColors.positive,
                      onTap: () => onToggleFilter(_HomeFilter.owedToYou),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── All-settled banner ───────────────────────────────────────────
          if (data.isAllSettled)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                height: 52,
                decoration: BoxDecoration(
                  color: context.appPositiveLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 24,
                      color: AppColors.positive,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'All settled up!',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.positive,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── No contacts empty state ──────────────────────────────────────
          if (noContacts) ...[
            SliverToBoxAdapter(
              child: V2SectionHeader(label: 'People'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: _DashedPlaceholderTile(label: 'No contacts yet'),
              ),
            ),
            SliverToBoxAdapter(
              child: V2SectionHeader(label: 'Tags'),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: _DashedPlaceholderTile(label: 'No tags yet'),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Center(
                  child: Text(
                    'Add people to split expenses',
                    style: TextStyle(
                      fontSize: 14,
                      color: context.appTextColor,
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            // ── Dynamic section order ────────────────────────────────────
            if (_tagsFirst) ...[
              ..._buildTagsSection(context, filteredTags, isFiltered, data.settledTagBalances),
              ..._buildPeopleSection(
                  context, filteredPeople, isFiltered, data.settledBalances),
            ] else ...[
              ..._buildPeopleSection(
                  context, filteredPeople, isFiltered, data.settledBalances),
              ..._buildTagsSection(context, filteredTags, isFiltered, data.settledTagBalances),
            ],
          ],

          SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }

  // ── People section ──────────────────────────────────────────────────────────

  List<Widget> _buildPeopleSection(
    BuildContext context,
    List<BalanceSummary> people,
    bool isFiltered,
    List<BalanceSummary> settledPeople,
  ) {
    final show3 = people.take(3).toList();
    final hasMore = people.length > 3;
    final visibleSettled = isFiltered ? <BalanceSummary>[] : settledPeople;

    return [
      SliverToBoxAdapter(
        child: V2SectionHeader(label: 'People'),
      ),
      if (people.isEmpty && !isFiltered && settledPeople.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: _DashedPlaceholderTile(label: 'No contacts yet'),
          ),
        )
      else ...[
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (ctx, i) => _PersonTile(balance: show3[i]),
            childCount: show3.length,
          ),
        ),
        if (hasMore)
          SliverToBoxAdapter(
            child: _SeeAllRow(
              label: 'See all (${people.length})',
              onTap: () => context.push('/people/all'),
            ),
          ),
        // ── Settled sub-row ────────────────────────────────────────────
        if (visibleSettled.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: GestureDetector(
              onTap: onToggleSettled,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Text(
                      'Settled (${visibleSettled.length})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: context.appTextColor.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      showSettled
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: context.appTextColor.withValues(alpha: 0.6),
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
              child: showSettled
                  ? Column(
                      children: visibleSettled
                          .map((b) => _PersonTile(balance: b, isSettled: true))
                          .toList(),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    ];
  }

  // ── Tags section ────────────────────────────────────────────────────────────

  List<Widget> _buildTagsSection(
    BuildContext context,
    List<TagBalance> tags,
    bool isFiltered,
    List<TagBalance> settledTags,
  ) {
    final show3 = tags.take(3).toList();
    final hasMore = tags.length > 3;
    final visibleSettled = isFiltered ? <TagBalance>[] : settledTags;

    return [
      SliverToBoxAdapter(
        child: V2SectionHeader(label: 'Tags'),
      ),
      if (tags.isEmpty && visibleSettled.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: _DashedPlaceholderTile(label: 'No tags yet'),
          ),
        )
      else ...[
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (ctx, i) => _TagTile(tagBalance: show3[i]),
            childCount: show3.length,
          ),
        ),
        if (hasMore)
          SliverToBoxAdapter(
            child: _SeeAllRow(
              label: 'See all (${tags.length})',
              onTap: () => context.push('/tags/all'),
            ),
          ),
        if (visibleSettled.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: GestureDetector(
              onTap: onToggleSettledTags,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Text(
                      'Settled (${visibleSettled.length})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: context.appTextColor.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      showSettledTags
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: context.appTextColor.withValues(alpha: 0.6),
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
              child: showSettledTags
                  ? Column(
                      children: visibleSettled
                          .map((t) => _TagTile(tagBalance: t, isSettled: true))
                          .toList(),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ],
    ];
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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

    // Outstanding tile — swipeable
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

// ── Tag tile ──────────────────────────────────────────────────────────────────

class _TagTile extends ConsumerWidget {
  const _TagTile({required this.tagBalance, this.isSettled = false});
  final TagBalance tagBalance;
  final bool isSettled;

  void _showActionSheet(BuildContext ctx, WidgetRef ref) {
    HapticFeedback.selectionClick();
    showV2BottomSheet<void>(
      context: ctx,
      builder: (_) => Column(
        children: [
          _SheetItem(
            icon: Icons.add_circle_outline,
            label: 'Record expense',
            onTap: () {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              ref.read(expensePrefillProvider.notifier).state =
                  ExpensePrefill(prefillTagId: tagBalance.tagId);
              ctx.push('/expense/new');
            },
          ),
          _SheetItem(
            icon: Icons.edit_outlined,
            label: 'Edit tag name',
            onTap: () async {
              Navigator.pop(ctx);
              HapticFeedback.mediumImpact();
              await Future.delayed(const Duration(milliseconds: 250));
              if (!ctx.mounted) return;
              final newName =
                  await showEditTagNameSheet(ctx, tagBalance.tagName);
              if (newName != null && newName.isNotEmpty) {
                await TagsRepository()
                    .updateTagName(tagBalance.tagId, newName);
                ref.invalidate(homeDataProvider);
                ref.invalidate(sharesWithContextProvider);
              }
            },
          ),
          _SheetCancel(onTap: () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tagColor = colourForTag(tagBalance.tagName);
    final icon = iconForTag(tagBalance.tagName);

    return InkWell(
      onTap: () => context.push('/tag/${tagBalance.tagId}'),
      onLongPress: () => _showActionSheet(context, ref),
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tagColor.withValues(alpha: isSettled ? 0.08 : 0.15),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20,
                    color: tagColor.withValues(alpha: isSettled ? 0.5 : 1.0)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tagBalance.tagName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: context.appTextColor.withValues(
                        alpha: isSettled ? 0.6 : 1.0),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (isSettled)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                )
              else
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      tagBalance.theyOweMe ? 'owed to you' : 'you owe',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appTextColor.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _fmt(tagBalance.absBalance),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: tagBalance.theyOweMe
                            ? AppColors.positive
                            : AppColors.negative,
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

// ── Action sheet item widgets ─────────────────────────────────────────────────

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

// ── "See all" row ─────────────────────────────────────────────────────────────

class _SeeAllRow extends StatelessWidget {
  const _SeeAllRow({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Dashed placeholder tile ───────────────────────────────────────────────────

class _DashedPlaceholderTile extends StatelessWidget {
  const _DashedPlaceholderTile({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(borderColor: context.appBorder),
      child: SizedBox(
        height: 64,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: context.appTextColor.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.borderColor});
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    const double dashWidth = 6;
    const double dashGap = 4;
    final paint = Paint()
      ..color = borderColor
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final radius = const Radius.circular(12);
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      radius,
    );
    final path = Path()..addRRect(rrect);
    final dashPath = _dashPath(path, dashWidth, dashGap);
    canvas.drawPath(dashPath, paint);
  }

  Path _dashPath(Path source, double dashWidth, double dashGap) {
    final metricsIterator = source.computeMetrics().iterator;
    final result = Path();
    while (metricsIterator.moveNext()) {
      final metric = metricsIterator.current;
      double dist = 0;
      while (dist < metric.length) {
        final end = (dist + dashWidth).clamp(0.0, metric.length);
        result.addPath(metric.extractPath(dist, end), Offset.zero);
        dist += dashWidth + dashGap;
      }
    }
    return result;
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
