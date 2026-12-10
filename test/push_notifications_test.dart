import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/services/notification_messaging_service.dart';
import 'package:madebyhands/core/services/push_api.dart';
import 'package:madebyhands/features/admin/presentation/views/announcements_view.dart';

class _FakePushApi implements PushApi {
  final List<Map<String, String?>> sent = [];
  final List<Map<String, String>> broadcasts = [];
  Object? error;

  @override
  Future<void> send({
    required String targetUserId,
    required String title,
    required String message,
    String? category,
    String? targetId,
  }) async {
    if (error != null) throw error!;
    sent.add({
      'target': targetUserId,
      'title': title,
      'message': message,
      'category': category,
      'targetId': targetId,
    });
  }

  @override
  Future<void> broadcast({required String title, required String message}) async {
    if (error != null) throw error!;
    broadcasts.add({'title': title, 'message': message});
  }
}

void main() {
  group('sendPushNotification', () {
    late _FakePushApi api;
    setUp(() {
      api = _FakePushApi();
      NotificationMessagingService.pushApi = api;
    });

    test('hands the notification to the push API', () async {
      await NotificationMessagingService.sendPushNotification(
        targetUserId: 'admin',
        title: 'New support ticket',
        message: 'Help',
        category: 'support_ticket',
        targetId: 't1',
      );
      expect(api.sent.single, {
        'target': 'admin',
        'title': 'New support ticket',
        'message': 'Help',
        'category': 'support_ticket',
        'targetId': 't1',
      });
    });

    test('never throws when the push cannot be sent', () async {
      api.error = StateError('offline');
      await expectLater(
        NotificationMessagingService.sendPushNotification(
          targetUserId: 'u1',
          title: 't',
          message: 'm',
        ),
        completes,
      );
    });
  });

  group('AnnouncementsView', () {
    Future<_FakePushApi> pump(
      WidgetTester tester, {
      List<Announcement> history = const [],
      Object? error,
    }) async {
      final api = _FakePushApi()..error = error;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnnouncementsView(pushApi: api, history: Stream.value(history)),
          ),
        ),
      );
      await tester.pump();
      return api;
    }

    testWidgets('needs a title and a message', (tester) async {
      final api = await pump(tester);
      await tester.tap(find.text('Send to everyone'));
      await tester.pump();
      expect(find.text('Please enter a title'), findsOneWidget);
      expect(find.text('Please enter a message'), findsOneWidget);
      expect(api.broadcasts, isEmpty);
    });

    testWidgets('asks before sending, then sends and clears the form', (
      tester,
    ) async {
      final api = await pump(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Festive sale');
      await tester.enterText(find.widgetWithText(TextFormField, 'Message'), 'Up to 20% off');
      await tester.tap(find.text('Send to everyone'));
      await tester.pumpAndSettle();
      expect(find.text('Send to everyone?'), findsOneWidget);
      expect(api.broadcasts, isEmpty);

      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(api.broadcasts.single, {'title': 'Festive sale', 'message': 'Up to 20% off'});
      expect(find.text('Announcement sent.'), findsOneWidget);
      expect(find.text('Festive sale'), findsNothing);
    });

    testWidgets('cancelling sends nothing', (tester) async {
      final api = await pump(tester);
      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'A');
      await tester.enterText(find.widgetWithText(TextFormField, 'Message'), 'B');
      await tester.tap(find.text('Send to everyone'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(api.broadcasts, isEmpty);
    });

    testWidgets('shows the server error and keeps the text', (tester) async {
      await pump(tester, error: StateError('Only admins can send announcements'));
      await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'A');
      await tester.enterText(find.widgetWithText(TextFormField, 'Message'), 'B');
      await tester.tap(find.text('Send to everyone'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Only admins can send announcements'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('lists what was sent before', (tester) async {
      await pump(
        tester,
        history: [
          Announcement(
            title: 'Diwali offers',
            message: 'Live now',
            sentAt: DateTime(2026, 10, 20, 9, 30),
          ),
        ],
      );
      expect(find.text('Diwali offers'), findsOneWidget);
      expect(find.text('Nothing sent yet.'), findsNothing);
    });
  });
}
