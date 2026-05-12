import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/theme.dart';
import '../../core/utils/tag_colour.dart';
import '../../core/utils/tag_icon.dart';
import '../../core/widgets/v2_empty_state.dart';
import '../../core/widgets/v2_error_state.dart';
import '../../core/widgets/v2_skeleton.dart';
import '../../providers/home_provider.dart';

// ── Formatters ────────────────────────────────────────────────────────────────

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v.abs());

// ── All Tags Screen ───────────────────────────────────────────────────────────

class AllTagsScreen extends ConsumerWidget {
  const AllTagsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeDataProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: const Text(
          'Tags',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        centerTitle: false,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/expense/new'),
        child: const Icon(Icons.add_rounded),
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
                    color: AppColors.generalText.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
          ],
        ),
        error: (e, _) => V2ErrorState(
          title: "Couldn't load your tags",
          onRetry: () => ref.refresh(homeDataProvider),
        ),
        data: (data) {
          final tags = data.tagBalances; // already sorted by absBalance desc

          if (tags.isEmpty) {
            return V2EmptyState(
              icon: Icons.label_outline_rounded,
              title: 'No tags yet',
              subtitle: 'Tags help you group expenses by category',
            );
          }

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(homeDataProvider.future),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: tags.length,
              itemBuilder: (ctx, i) => _TagTile(tagBalance: tags[i]),
            ),
          );
        },
      ),
    );
  }
}

// ── Tag tile ──────────────────────────────────────────────────────────────────

class _TagTile extends StatelessWidget {
  const _TagTile({required this.tagBalance});
  final TagBalance tagBalance;

  @override
  Widget build(BuildContext context) {
    final tagColor = colourForTag(tagBalance.tagName);
    final icon = iconForTag(tagBalance.tagName);
    final amountColor =
        tagBalance.theyOweMe ? AppColors.positive : AppColors.negative;
    final directionLabel = tagBalance.theyOweMe ? 'owed to you' : 'you owe';

    return InkWell(
      onTap: () => context.push('/tag/${tagBalance.tagId}'),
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
                  color: tagColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: tagColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tagBalance.tagName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.generalText,
                  ),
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
                      color: AppColors.generalText.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _fmt(tagBalance.absBalance),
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
