import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/supabase/client.dart';
import '../models/balance_summary.dart';
import '../models/share_with_context.dart';
import '../providers/contact_provider.dart';
import '../repositories/ledger_repository.dart';

class TagBalance {
  const TagBalance({required this.tagId, required this.tagName, required this.netBalance});
  final String tagId;
  final String tagName;

  /// Positive = owed to me within this tag. Negative = I owe within this tag.
  final double netBalance;
  double get absBalance => netBalance.abs();
  bool get theyOweMe => netBalance > 0;
}

class HomeData {
  const HomeData({
    required this.balances,
    required this.tagBalances,
    required this.totalNet,
    required this.totalOwedToMe,
    required this.totalIOwe,
    this.settledBalances = const [],
  });

  final List<BalanceSummary> balances;
  final List<BalanceSummary> settledBalances;
  final List<TagBalance> tagBalances;
  final double totalOwedToMe;
  final double totalIOwe;
  final double totalNet;

  bool get isAllSettled => balances.isEmpty && tagBalances.isEmpty;
}

/// Cached share fetch — watched by homeDataProvider and tagMemberBalancesProvider.
final sharesWithContextProvider =
    FutureProvider<List<ShareWithContext>>((ref) async {
  return LedgerRepository().fetchMySharesWithContext();
});

final homeDataProvider = FutureProvider<HomeData>((ref) async {
  final contacts = await ref.watch(contactsProvider.future);
  final myId = supabase.auth.currentUser!.id;
  final shares = await ref.watch(sharesWithContextProvider.future);

  final balances =
      LedgerRepository.computeBalancesFromShares(shares, myId, contacts);
  final settledBalances =
      LedgerRepository.computeSettledBalancesFromShares(shares, myId, contacts);
  final tagNetMap = LedgerRepository.computeTagBalancesFromShares(shares, myId);

  // Fetch tag names for any tags with outstanding balance
  List<TagBalance> tagBalances = [];
  if (tagNetMap.isNotEmpty) {
    final tagIds = tagNetMap.keys.toList();
    final tagRows = await supabase
        .from('tags')
        .select('id, name')
        .inFilter('id', tagIds);
    final nameById = {
      for (final r in (tagRows as List).cast<Map<String, dynamic>>())
        r['id'] as String: r['name'] as String,
    };
    tagBalances = tagNetMap.entries
        .map((kv) => TagBalance(
              tagId: kv.key,
              tagName: nameById[kv.key] ?? kv.key,
              netBalance: kv.value,
            ))
        .toList()
      ..sort((a, b) => b.absBalance.compareTo(a.absBalance));
  }

  final owedToMe = balances.where((b) => b.theyOweMe).fold(0.0, (s, b) => s + b.netBalance);
  final iOwe = balances.where((b) => b.iOweThem).fold(0.0, (s, b) => s + b.absBalance);

  return HomeData(
    balances: balances,
    settledBalances: settledBalances,
    tagBalances: tagBalances,
    totalOwedToMe: owedToMe,
    totalIOwe: iOwe,
    totalNet: owedToMe - iOwe,
  );
});
