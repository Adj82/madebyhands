import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/utils/combine_latest.dart';

void main() {
  late StreamController<int> primary;
  late StreamController<String> extra;
  late List<String> seen;
  late List<Object> errors;
  late StreamSubscription<String> sub;

  setUp(() {
    primary = StreamController<int>();
    extra = StreamController<String>();
    seen = [];
    errors = [];
    sub = combineWithExtra<int, String, String>(
      primary: primary.stream,
      extra: extra.stream,
      initialExtra: 'none',
      combine: (a, b) => '$a/$b',
    ).listen(seen.add, onError: errors.add);
  });

  tearDown(() async {
    await sub.cancel();
    await primary.close();
    await extra.close();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('emits as soon as the main stream has a value, with the default', () async {
    primary.add(1);
    await settle();
    expect(seen, ['1/none']);
  });

  test('re-emits when either side changes', () async {
    primary.add(1);
    extra.add('Ayra');
    primary.add(2);
    await settle();
    expect(seen, ['1/none', '1/Ayra', '2/Ayra']);
  });

  test('the extra stream alone does not emit', () async {
    extra.add('Ayra');
    await settle();
    expect(seen, isEmpty);
  });

  test('a failing extra stream keeps the last value and does not break', () async {
    primary.add(1);
    extra.add('Ayra');
    extra.addError(StateError('no access'));
    primary.add(2);
    await settle();
    expect(seen, ['1/none', '1/Ayra', '2/Ayra']);
    expect(errors, isEmpty);
  });

  test('errors from the main stream are passed on', () async {
    primary.addError(StateError('boom'));
    await settle();
    expect(errors, hasLength(1));
  });
}
