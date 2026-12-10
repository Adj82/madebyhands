import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:madebyhands/core/services/payment_api.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Tells the server that someone opened the app, so admins can see how many
/// people visit. Sends only a random id created on this device the first time
/// the app runs — nothing about the person — and never reports an error: a
/// failed ping must not affect the app.
abstract final class VisitTracker {
  static const _visitorIdKey = 'visitor_id';

  static String get _platform {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => 'web',
    };
  }

  /// The random id for this installation, created on first use.
  static Future<String> visitorId(SharedPreferences prefs) async {
    final existing = prefs.getString(_visitorIdKey);
    if (existing != null && existing.length >= 16) return existing;
    final created = const Uuid().v4();
    await prefs.setString(_visitorIdKey, created);
    return created;
  }

  static Future<void> record({Dio? dio, SharedPreferences? prefs}) async {
    try {
      final id = await visitorId(
        prefs ?? await SharedPreferences.getInstance(),
      );
      await (dio ?? PaymentApi.createClient()).post<void>(
        '/api/track-visit',
        data: {'visitorId': id, 'platform': _platform},
      );
    } catch (error) {
      debugPrint('Visit ping skipped: $error');
    }
  }
}
