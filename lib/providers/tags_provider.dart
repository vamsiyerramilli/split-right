import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/supabase/client.dart';
import '../models/expense.dart';
import '../models/tag.dart';
import '../models/tag_member_balance.dart';
import '../providers/contact_provider.dart';
import '../providers/home_provider.dart';
import '../repositories/ledger_repository.dart';
import '../repositories/tags_repository.dart';

final tagsRepositoryProvider = Provider<TagsRepository>((ref) {
  return TagsRepository();
});

class TagsNotifier extends AsyncNotifier<List<Tag>> {
  TagsRepository get _repo => ref.read(tagsRepositoryProvider);

  @override
  Future<List<Tag>> build() => _repo.fetchTags();

  Future<Tag> createTag(String name) async {
    final tag = await _repo.createTag(name);
    state = AsyncData([tag, ...?state.valueOrNull]);
    return tag;
  }
}

final tagsProvider = AsyncNotifierProvider<TagsNotifier, List<Tag>>(
  TagsNotifier.new,
);

final tagExpensesProvider =
    FutureProvider.family<List<Expense>, String>((ref, tagId) async {
  return TagsRepository().fetchExpensesForTag(tagId);
});

final tagMemberBalancesProvider =
    FutureProvider.family<List<TagMemberBalance>, String>((ref, tagId) async {
  final contacts = await ref.watch(contactsProvider.future);
  final myId = supabase.auth.currentUser!.id;
  final shares = await ref.watch(sharesWithContextProvider.future);
  return LedgerRepository.computeTagMemberBalancesFromShares(
      shares, myId, tagId, contacts);
});