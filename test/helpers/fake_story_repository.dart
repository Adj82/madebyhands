import 'dart:async';
import 'dart:typed_data';

import 'package:madebyhands/features/stories/domain/story.dart';
import 'package:madebyhands/features/stories/domain/story_repository.dart';

/// In-memory [StoryRepository] for widget tests.
class FakeStoryRepository implements StoryRepository {
  final _controller = StreamController<List<Story>>.broadcast();
  final List<Story> _stories;
  int _nextId = 1;

  FakeStoryRepository([List<Story>? stories])
    : _stories = List.of(stories ?? sampleStories);

  static const sampleStories = [
    Story(
      id: 's1',
      title: 'The Story of Madhubani Art',
      description: 'Madhubani art began in the Mithila region of Bihar.',
      sortOrder: 1,
    ),
    Story(
      id: 's2',
      title: 'Phulkari means flower work',
      description: 'A short fact about Phulkari embroidery.',
      kind: StoryKind.fact,
      sortOrder: 2,
    ),
  ];

  List<Story> get stories => List.unmodifiable(_stories);

  Stream<List<Story>> _stream(bool Function(Story) test) async* {
    yield _stories.where(test).toList()..sort(Story.compare);
    yield* _controller.stream.map(
      (all) => all.where(test).toList()..sort(Story.compare),
    );
  }

  void _emit() => _controller.add(List.of(_stories));

  @override
  Stream<List<Story>> watchPublished() => _stream((story) => story.isPublished);

  @override
  Stream<List<Story>> watchAll() => _stream((_) => true);

  @override
  Future<String> save(Story story, {Uint8List? imageBytes}) async {
    final id = story.id.isEmpty ? 'new-${_nextId++}' : story.id;
    final saved = Story(
      id: id,
      title: story.title,
      description: story.description,
      imageUrl: imageBytes != null ? 'uploaded' : story.imageUrl,
      kind: story.kind,
      isPublished: story.isPublished,
      isDraft: story.isDraft,
      sortOrder: story.sortOrder,
    );
    _stories.removeWhere((s) => s.id == id);
    _stories.add(saved);
    _emit();
    return id;
  }

  @override
  Future<void> setPublished(String id, bool published) async {
    final index = _stories.indexWhere((s) => s.id == id);
    _stories[index] = _stories[index].copyWith(isPublished: published);
    _emit();
  }

  @override
  Future<void> delete(String id) async {
    _stories.removeWhere((s) => s.id == id);
    _emit();
  }
}
