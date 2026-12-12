import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Live results of [query] that keep working when the live connection
/// misbehaves (most often on the web). See [resilientLive].
Stream<List<DocumentSnapshot<Map<String, dynamic>>>> resilientQuery(
  Query<Map<String, dynamic>> query,
) => resilientLive<DocumentSnapshot<Map<String, dynamic>>>(
  live: () => query.snapshots().map((snapshot) => snapshot.docs),
  fetch: () async =>
      (await query.get(const GetOptions(source: Source.server))).docs,
  idOf: (doc) => doc.id,
);

/// Combines a live listener ([live]) with one-off server reads ([fetch]):
///
///  * after an error the listener reconnects (with a growing delay) instead
///    of going silent until the page is reloaded;
///  * when it starts, and after every reconnect, the server is also asked
///    once, so a document the API has just written (a new order) shows up
///    even if the live connection is lagging. Items found that way are kept
///    until the live results include them, so use this only for collections
///    whose documents are not deleted in normal use (orders).
///
/// Errors that a retry cannot fix (missing permission) are passed on.
Stream<List<T>> resilientLive<T>({
  required Stream<List<T>> Function() live,
  required Future<List<T>> Function() fetch,
  required String Function(T item) idOf,
  Duration firstRetryDelay = const Duration(seconds: 2),
}) {
  late final StreamController<List<T>> controller;
  StreamSubscription<List<T>>? subscription;
  Timer? retryTimer;
  var retryDelay = firstRetryDelay;
  var current = <String, T>{};
  final fetched = <String, T>{};
  var hasEmitted = false;

  void emit() {
    if (controller.isClosed) return;
    hasEmitted = true;
    controller.add({...fetched, ...current}.values.toList());
  }

  Future<void> fetchFromServer() async {
    try {
      var added = false;
      for (final item in await fetch()) {
        final id = idOf(item);
        if (!current.containsKey(id)) {
          fetched[id] = item;
          added = true;
        }
      }
      // Emit when the server knows more, or when the live listener has not
      // answered yet (so the page doesn't sit on a spinner).
      if (added || !hasEmitted) emit();
    } catch (_) {
      // The live listener reports problems; this is only a top-up.
    }
  }

  void listen() {
    subscription = live().listen(
      (items) {
        retryDelay = firstRetryDelay;
        current = {for (final item in items) idOf(item): item};
        fetched.removeWhere((id, _) => current.containsKey(id));
        emit();
      },
      onError: (Object error) {
        subscription?.cancel();
        subscription = null;
        final code = error is FirebaseException ? error.code : '';
        if (code == 'permission-denied' || code == 'unauthenticated') {
          if (!controller.isClosed) controller.addError(error);
          return;
        }
        debugPrint('Live query dropped ($code), reconnecting: $error');
        retryTimer?.cancel();
        retryTimer = Timer(retryDelay, () {
          if (controller.isClosed) return;
          listen();
          unawaited(fetchFromServer());
        });
        final next = retryDelay * 2;
        retryDelay = next > const Duration(seconds: 30)
            ? const Duration(seconds: 30)
            : next;
      },
    );
  }

  controller = StreamController<List<T>>(
    onListen: () {
      listen();
      unawaited(fetchFromServer());
    },
    onCancel: () async {
      retryTimer?.cancel();
      await subscription?.cancel();
    },
  );
  return controller.stream;
}
