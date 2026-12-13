import 'dart:async';

/// Pairs the newest value of [primary] with the newest value of [extra].
///
/// Emits as soon as [primary] has a value, using [initialExtra] until [extra]
/// answers, and again whenever either one changes. [extra] is only an
/// enrichment: if it fails, the last known value (or [initialExtra]) keeps
/// being used and [primary] is unaffected. Errors from [primary] are passed
/// on.
Stream<R> combineWithExtra<A, B, R>({
  required Stream<A> primary,
  required Stream<B> extra,
  required B initialExtra,
  required R Function(A primary, B extra) combine,
}) {
  late final StreamController<R> controller;
  StreamSubscription<A>? primarySub;
  StreamSubscription<B>? extraSub;
  A? latest;
  var hasPrimary = false;
  var currentExtra = initialExtra;

  void emit() {
    if (!hasPrimary || controller.isClosed) return;
    controller.add(combine(latest as A, currentExtra));
  }

  controller = StreamController<R>(
    onListen: () {
      primarySub = primary.listen(
        (value) {
          latest = value;
          hasPrimary = true;
          emit();
        },
        onError: controller.addError,
        onDone: controller.close,
      );
      extraSub = extra.listen((value) {
        currentExtra = value;
        emit();
      }, onError: (Object _) {});
    },
    onCancel: () async {
      await primarySub?.cancel();
      await extraSub?.cancel();
    },
  );
  return controller.stream;
}
