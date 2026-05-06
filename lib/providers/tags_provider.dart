import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/tag.dart';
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