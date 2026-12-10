import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/services/visit_tracker.dart';
import 'package:madebyhands/features/admin/domain/entities/visitor_stats.dart';
import 'package:madebyhands/features/admin/presentation/widgets/visitor_stats_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  bool fail = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (fail) throw DioException(requestOptions: options, message: 'offline');
    return ResponseBody.fromString(
      '{"counted":true}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  _errorMessageTests();

  group('VisitorStats', () {
    // 10:00 IST on 2026-12-10.
    final now = DateTime.utc(2026, 12, 10, 4, 30);

    test('totals today, 7 days and 30 days and the device split', () {
      final stats = VisitorStats.from(
        total: {'uniqueVisitors': 120},
        now: now,
        daily: {
          '2026-12-10': {
            'visitors': 5,
            'newVisitors': 2,
            'byPlatform': {'android': 4, 'web': 1},
          },
          '2026-12-04': {
            'visitors': 3,
            'byPlatform': {'android': 3},
          },
          '2026-12-03': {'visitors': 7},
          '2026-11-11': {'visitors': 9},
          '2026-11-10': {'visitors': 100},
        },
      );
      expect(stats.totalVisitors, 120);
      expect(stats.today, 5);
      expect(stats.newToday, 2);
      expect(stats.last7Days, 8); // Dec 4–10
      expect(stats.last30Days, 24); // Nov 11 – Dec 10
      expect(stats.platformsLast30Days, {'android': 7, 'web': 1});
    });

    test('is all zeros before anyone has visited', () {
      final stats = VisitorStats.from(total: null, daily: const {}, now: now);
      expect(stats.totalVisitors, 0);
      expect(stats.today, 0);
      expect(stats.last30Days, 0);
    });

    test('days roll over at midnight India time, not UTC', () {
      // 19:00 UTC on Dec 10 is already Dec 11 in India.
      expect(VisitorStats.dayKey(DateTime.utc(2026, 12, 10, 19)), '2026-12-11');
      expect(
        VisitorStats.dayKey(DateTime.utc(2026, 12, 10, 18, 29)),
        '2026-12-10',
      );
    });
  });

  group('VisitTracker', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('creates one id and reuses it', () async {
      final prefs = await SharedPreferences.getInstance();
      final first = await VisitTracker.visitorId(prefs);
      final second = await VisitTracker.visitorId(prefs);
      expect(first.length, greaterThanOrEqualTo(16));
      expect(second, first);
    });

    test('posts the id and platform to /api/track-visit', () async {
      final adapter = _RecordingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
        ..httpClientAdapter = adapter;
      await VisitTracker.record(
        dio: dio,
        prefs: await SharedPreferences.getInstance(),
      );

      expect(adapter.requests.single.path, '/api/track-visit');
      final data = adapter.requests.single.data as Map;
      expect((data['visitorId'] as String).length, greaterThanOrEqualTo(16));
      expect(data['platform'], 'android'); // flutter_test default platform
    });

    test('never throws when the server cannot be reached', () async {
      final adapter = _RecordingAdapter()..fail = true;
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'))
        ..httpClientAdapter = adapter;
      await expectLater(
        VisitTracker.record(
          dio: dio,
          prefs: await SharedPreferences.getInstance(),
        ),
        completes,
      );
    });
  });
}

void _errorMessageTests() {
  group('VisitorStatsSection.loadErrorMessage', () {
    test('points at the rules when Firestore denies the read', () {
      final message = VisitorStatsSection.loadErrorMessage(
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
      );
      expect(message, contains('firebase deploy --only firestore:rules'));
    });

    test('names other Firestore error codes', () {
      expect(
        VisitorStatsSection.loadErrorMessage(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'failed-precondition',
          ),
        ),
        contains('failed-precondition'),
      );
      expect(
        VisitorStatsSection.loadErrorMessage(StateError('x')),
        'Visitor numbers could not be loaded.',
      );
    });
  });
}
