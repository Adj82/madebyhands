import 'package:dio/dio.dart';
import 'package:madebyhands/core/services/payment_api.dart';

/// Phone notifications are delivered by the Vercel API (`api/send-push.js`
/// and `api/broadcast-push.js`), which looks up device tokens and talks to
/// Firebase Cloud Messaging.
class PushApi {
  final Dio _dio;

  PushApi({Dio? dio}) : _dio = dio ?? PaymentApi.createClient();

  /// Sends a notification to one user's devices, or to the admin team when
  /// [targetUserId] is `'admin'`.
  Future<void> send({
    required String targetUserId,
    required String title,
    required String message,
    String? category,
    String? targetId,
  }) async {
    final token = await PaymentApi.idToken();
    await _dio.post<void>(
      '/api/send-push',
      data: {
        'targetUserId': targetUserId,
        'title': title,
        'message': message,
        'category': category ?? 'general',
        'targetId': targetId ?? '',
      },
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }

  /// Admin announcement to every installed app. Throws a [StateError] with a
  /// readable message when it could not be sent.
  Future<void> broadcast({
    required String title,
    required String message,
  }) async {
    final token = await PaymentApi.idToken();
    try {
      await _dio.post<void>(
        '/api/broadcast-push',
        data: {'title': title, 'message': message},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } on DioException catch (error) {
      throw StateError(
        PaymentApi.errorMessage(
          error,
          fallback: 'Could not send the announcement. Please try again.',
        ),
      );
    }
  }
}
