import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/utils/resilient_query.dart';

/// A data source whose live listener and server reads the test drives.
class _Source {
  final listeners = <StreamController<List<String>>>[];
  var serverIds = <String>[];
  var serverReads = 0;

  StreamController<List<String>> get current => listeners.last;

  Stream<List<String>> stream() => resilientLive<String>(
    firstRetryDelay: const Duration(milliseconds: 20),
    live: () {
      final controller = StreamController<List<String>>();
      listeners.add(controller);
      return controller.stream;
    },
    fetch: () async {
      serverReads++;
      return serverIds;
    },
    idOf: (id) => id,
  );
}

FirebaseException _error(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  test('shows an item the live listener has not delivered yet', () async {
    final source = _Source()..serverIds = ['old', 'new'];
    final results = <List<String>>[];
    final sub = source.stream().listen((ids) => results.add(ids..sort()));

    source.current.add(['old']);
    await pumpEventQueue();
    expect(results.last, ['new', 'old']);

    // Once the live listener catches up nothing is duplicated.
    source.current.add(['old', 'new']);
    await pumpEventQueue();
    expect(results.last, ['new', 'old']);
    await sub.cancel();
  });

  test('shows server results if the live listener never answers', () async {
    final source = _Source()..serverIds = ['a'];
    final results = <List<String>>[];
    final sub = source.stream().listen(results.add);
    await pumpEventQueue();
    expect(results.single, ['a']);
    await sub.cancel();
  });

  test(
    'reconnects after a dropped connection instead of going silent',
    () async {
      final source = _Source()..serverIds = ['a'];
      final results = <List<String>>[];
      Object? error;
      final sub = source.stream().listen(
        (ids) => results.add(ids..sort()),
        onError: (Object e) => error = e,
      );
      await pumpEventQueue();
      source.current.add(['a']);
      await pumpEventQueue();

      source.current.addError(_error('unavailable'));
      await pumpEventQueue();
      expect(source.listeners, hasLength(1));
      expect(error, isNull);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(source.listeners, hasLength(2));
      expect(source.serverReads, 2);

      source.current.add(['a', 'b']);
      await pumpEventQueue();
      expect(results.last, ['a', 'b']);
      await sub.cancel();
    },
  );

  test('passes on a permission error instead of retrying forever', () async {
    final source = _Source();
    Object? error;
    final sub = source.stream().listen(
      (_) {},
      onError: (Object e) => error = e,
    );
    await pumpEventQueue();
    source.current.addError(_error('permission-denied'));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(error, isA<FirebaseException>());
    expect(source.listeners, hasLength(1));
    await sub.cancel();
  });
}
