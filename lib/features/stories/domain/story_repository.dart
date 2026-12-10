import 'dart:typed_data';

import 'package:madebyhands/features/stories/domain/story.dart';

abstract interface class StoryRepository {
  /// Published entries only, in display order. Used by buyers and creators.
  Stream<List<Story>> watchPublished();

  /// Every entry including drafts, in display order. Admins only.
  Stream<List<Story>> watchAll();

  /// Creates ([Story.id] empty) or updates an entry. When [imageBytes] is
  /// given it replaces the picture. Returns the saved entry's id.
  Future<String> save(Story story, {Uint8List? imageBytes});

  Future<void> setPublished(String id, bool published);

  Future<void> delete(String id);
}
