/// Whether an entry is a longer story or a short fact. Only affects the label
/// shown on the detail page and in the admin list.
enum StoryKind {
  story('Story'),
  fact('Fact');

  final String label;
  const StoryKind(this.label);

  static StoryKind parse(String? value) => StoryKind.values.firstWhere(
    (kind) => kind.name == value,
    orElse: () => StoryKind.story,
  );
}

/// One "Interesting Facts & Stories" entry, written by an admin and shown on
/// the buyer and creator home screens.
class Story {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final StoryKind kind;
  final bool isPublished;

  /// Unfinished entry saved when an admin left the editor. Never shown to
  /// buyers or creators (always unpublished) and may lack a title or picture.
  final bool isDraft;

  /// Lower numbers are shown first.
  final int sortOrder;
  final DateTime? createdAt;

  const Story({
    required this.id,
    required this.title,
    required this.description,
    this.imageUrl = '',
    this.kind = StoryKind.story,
    this.isPublished = true,
    this.isDraft = false,
    this.sortOrder = 0,
    this.createdAt,
  });

  factory Story.fromMap(
    String id,
    Map<String, dynamic> data, {
    DateTime? createdAt,
  }) {
    return Story(
      id: id,
      title: (data['title'] as String? ?? '').trim(),
      description: (data['description'] as String? ?? '').trim(),
      imageUrl: (data['imageUrl'] as String? ?? '').trim(),
      kind: StoryKind.parse(data['kind'] as String?),
      isPublished: data['isPublished'] as bool? ?? false,
      isDraft: data['isDraft'] as bool? ?? false,
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
    );
  }

  /// Fields written to Firestore (timestamps are added by the repository).
  Map<String, dynamic> toMap() => {
    'title': title,
    'description': description,
    'imageUrl': imageUrl,
    'kind': kind.name,
    'isPublished': isPublished,
    'isDraft': isDraft,
    'sortOrder': sortOrder,
  };

  Story copyWith({
    String? title,
    String? description,
    String? imageUrl,
    StoryKind? kind,
    bool? isPublished,
    bool? isDraft,
    int? sortOrder,
  }) {
    return Story(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      kind: kind ?? this.kind,
      isPublished: isPublished ?? this.isPublished,
      isDraft: isDraft ?? this.isDraft,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
    );
  }

  /// Orders by [sortOrder], then oldest first so new entries land at the end.
  static int compare(Story a, Story b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    if (byOrder != 0) return byOrder;
    final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
    final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
    return aTime.compareTo(bTime);
  }
}
