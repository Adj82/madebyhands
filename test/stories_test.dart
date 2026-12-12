import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/features/stories/domain/story.dart';
import 'package:madebyhands/features/stories/domain/story_repository.dart';
import 'package:madebyhands/features/stories/presentation/admin_stories_view.dart';
import 'package:madebyhands/features/stories/presentation/stories_section.dart';
import 'package:madebyhands/features/admin/domain/entities/admin_log_entry.dart';
import 'package:madebyhands/features/admin/domain/repositories/admin_log_repository.dart';
import 'package:madebyhands/init_dependencies.dart';

import 'helpers/fake_story_repository.dart';

class _NoopLog implements AdminLogRepository {
  @override
  Future<void> log({
    required AdminLogCategory category,
    required String action,
    required String summary,
    String targetId = '',
  }) async {}

  @override
  Stream<List<AdminLogEntry>> watchLogs({int limit = 300}) =>
      const Stream.empty();
}

void main() {
  tearDown(serviceLocator.reset);

  group('Story', () {
    test('parses a Firestore map and tolerates missing fields', () {
      final story = Story.fromMap('a', {
        'title': '  Madhubani  ',
        'description': 'Text',
        'kind': 'fact',
        'isPublished': true,
        'sortOrder': 3,
      });
      expect(story.title, 'Madhubani');
      expect(story.kind, StoryKind.fact);
      expect(story.isPublished, isTrue);
      expect(story.sortOrder, 3);
      expect(story.imageUrl, '');

      final blank = Story.fromMap('b', const {});
      expect(blank.kind, StoryKind.story);
      expect(blank.isPublished, isFalse);
    });

    test('toMap writes only the editable fields', () {
      const story = Story(id: 'x', title: 'T', description: 'D', imageUrl: 'u');
      expect(story.toMap().keys.toSet(), {
        'title',
        'description',
        'imageUrl',
        'kind',
        'isPublished',
        'isDraft',
        'sortOrder',
      });
    });

    test('compare sorts by sortOrder, then oldest first', () {
      final list = [
        Story(id: 'c', title: 'c', description: '', sortOrder: 2),
        Story(
          id: 'b',
          title: 'b',
          description: '',
          sortOrder: 1,
          createdAt: DateTime(2026, 2),
        ),
        Story(
          id: 'a',
          title: 'a',
          description: '',
          sortOrder: 1,
          createdAt: DateTime(2026, 1),
        ),
      ]..sort(Story.compare);
      expect(list.map((s) => s.id), ['a', 'b', 'c']);
    });
  });

  group('StoriesSection', () {
    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StoriesSection())),
    );

    testWidgets('shows published entries only', (tester) async {
      serviceLocator.registerSingleton<StoryRepository>(
        FakeStoryRepository([
          ...FakeStoryRepository.sampleStories,
          const Story(
            id: 'draft',
            title: 'A hidden draft',
            description: 'x',
            isPublished: false,
          ),
        ]),
      );
      await pump(tester);
      await tester.pump();

      expect(find.text('Interesting Facts & Stories'), findsOneWidget);
      expect(find.text('The Story of Madhubani Art'), findsOneWidget);
      expect(find.text('A hidden draft'), findsNothing);
    });

    testWidgets('hides itself when nothing is published', (tester) async {
      serviceLocator.registerSingleton<StoryRepository>(
        FakeStoryRepository(const []),
      );
      await pump(tester);
      await tester.pump();
      expect(find.text('Interesting Facts & Stories'), findsNothing);
    });

    testWidgets('renders nothing when no repository is registered', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Interesting Facts & Stories'), findsNothing);
    });

    testWidgets('a new admin entry appears live', (tester) async {
      final repository = FakeStoryRepository(const []);
      serviceLocator.registerSingleton<StoryRepository>(repository);
      await pump(tester);
      await tester.pump();
      expect(find.text('Interesting Facts & Stories'), findsNothing);

      await repository.save(
        const Story(
          id: '',
          title: 'Warli painting',
          description: 'Tribal art.',
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Warli painting'), findsOneWidget);
    });

    testWidgets('tapping a card opens the detail page', (tester) async {
      serviceLocator.registerSingleton<StoryRepository>(FakeStoryRepository());
      await pump(tester);
      await tester.pump();

      await tester.tap(find.text('The Story of Madhubani Art'));
      await tester.pumpAndSettle();
      expect(find.text('Story Detail'), findsOneWidget);
    });
  });

  group('AdminStoriesView', () {
    Future<FakeStoryRepository> pump(
      WidgetTester tester, {
      List<Story>? stories,
    }) async {
      final repository = FakeStoryRepository(stories);
      serviceLocator
        ..registerSingleton<StoryRepository>(repository)
        ..registerSingleton<AdminLogRepository>(_NoopLog());
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: AdminStoriesView())),
      );
      await tester.pump();
      await tester.pump();
      return repository;
    }

    testWidgets('lists drafts and published entries', (tester) async {
      await pump(
        tester,
        stories: const [
          Story(id: 'a', title: 'Live one', description: 'x'),
          Story(
            id: 'b',
            title: 'Draft one',
            description: 'x',
            isPublished: false,
          ),
        ],
      );
      expect(find.text('Live one'), findsOneWidget);
      expect(find.text('Draft one'), findsOneWidget);
      expect(find.text('Story · Visible'), findsOneWidget);
      expect(find.text('Story · Hidden'), findsOneWidget);
    });

    testWidgets('the switch hides an entry from buyers', (tester) async {
      final repository = await pump(tester);
      await tester.tap(find.byType(Switch).first);
      await tester.pump();
      expect(repository.stories.first.isPublished, isFalse);
    });

    testWidgets('delete asks first, then removes the entry', (tester) async {
      final repository = await pump(tester);
      await tester.tap(find.byTooltip('Delete entry').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete this entry?'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(repository.stories.length, 1);
    });

    testWidgets('offers the starter stories when empty', (tester) async {
      final repository = await pump(tester, stories: const []);
      expect(find.text('No stories or facts yet'), findsOneWidget);

      await tester.tap(find.text('Add the 3 starter stories'));
      await tester.pumpAndSettle();
      expect(repository.stories.length, 3);
    });

    testWidgets('a new entry needs a title, text and a picture', (
      tester,
    ) async {
      final repository = await pump(tester);
      await tester.tap(find.text('New entry'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Please enter a title'), findsOneWidget);
      expect(find.text('Please write something'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'T');
      await tester.enterText(find.widgetWithText(TextFormField, 'Text'), 'D');
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(find.text('Please add a cover picture.'), findsOneWidget);
      expect(repository.stories.length, 2);
    });

    testWidgets('leaving a new entry keeps it as a draft', (tester) async {
      final repository = await pump(tester);
      await tester.tap(find.text('New entry'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Half-written idea',
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      final draft = repository.stories.last;
      expect(draft.isDraft, isTrue);
      expect(draft.isPublished, isFalse);
      expect(draft.title, 'Half-written idea');
      expect(find.text('Story · Draft — tap to finish'), findsOneWidget);
      expect(
        find.text('Saved as a draft. Tap it to carry on editing.'),
        findsOneWidget,
      );
    });

    testWidgets('leaving without typing anything saves nothing', (
      tester,
    ) async {
      final repository = await pump(tester);
      await tester.tap(find.text('New entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repository.stories, hasLength(2));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('a draft can be resumed and published', (tester) async {
      final repository = await pump(
        tester,
        stories: const [
          Story(
            id: 'd1',
            title: 'Warli art',
            description: 'Tribal wall paintings.',
            imageUrl: 'https://example.test/warli.jpg',
            isPublished: false,
            isDraft: true,
          ),
        ],
      );
      expect(find.byType(Switch), findsNothing);
      await tester.tap(find.text('Warli art'));
      await tester.pumpAndSettle();
      expect(find.text('Finish draft'), findsOneWidget);
      expect(find.text('Tribal wall paintings.'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final story = repository.stories.single;
      expect(story.isDraft, isFalse);
      expect(story.isPublished, isTrue);
    });

    testWidgets('unsaved edits to a live entry ask before leaving', (
      tester,
    ) async {
      final repository = await pump(tester);
      await tester.tap(find.text('The Story of Madhubani Art'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Changed title',
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Save your changes?'), findsOneWidget);

      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(repository.stories.first.title, 'The Story of Madhubani Art');
      expect(repository.stories.first.isDraft, isFalse);
    });
  });
}
