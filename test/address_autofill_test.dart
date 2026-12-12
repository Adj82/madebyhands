import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/core/constants/indian_states.dart';
import 'package:madebyhands/core/services/address_lookup_service.dart';
import 'package:madebyhands/core/theme/app_theme.dart';
import 'package:madebyhands/features/buyer/presentation/pages/saved_addresses_page.dart';

class _FakeLookup extends AddressLookupService {
  final pins = <String>[];
  AddressSuggestion? location;
  Object? locationError;

  @override
  Future<AddressSuggestion> fromPincode(String pincode) async {
    pins.add(pincode);
    if (pincode == '999999') {
      throw const AddressLookupException('We could not find that PIN code');
    }
    return const AddressSuggestion(
      city: 'Bhubaneswar',
      state: 'Odisha',
      postalCode: '751024',
    );
  }

  @override
  Future<AddressSuggestion> fromCurrentLocation() async {
    if (locationError != null) throw locationError!;
    return location!;
  }
}

Future<void> _openForm(WidgetTester tester, _FakeLookup lookup) async {
  tester.view.physicalSize = const Size(400, 1300);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightThemeMode,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () =>
                showSavedAddressForm(context, lookupService: lookup),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

String _text(WidgetTester tester, String label) =>
    tester.widget<TextFormField>(_field(label)).controller!.text;

void main() {
  test('state names from lookups match the dropdown list', () {
    expect(matchIndianState('ODISHA'), 'Odisha');
    expect(matchIndianState('Orissa'), 'Odisha');
    expect(matchIndianState('Jammu & Kashmir'), 'Jammu and Kashmir');
    expect(
      matchIndianState('Daman & Diu'),
      'Dadra and Nagar Haveli and Daman and Diu',
    );
    expect(matchIndianState('Atlantis'), isNull);
    expect(matchIndianState(null), isNull);
  });

  testWidgets('typing a PIN fills in city and state', (tester) async {
    final lookup = _FakeLookup();
    await _openForm(tester, lookup);
    await tester.enterText(_field('Postal code'), '751024');
    await tester.pumpAndSettle();

    expect(lookup.pins, ['751024']);
    expect(_text(tester, 'City'), 'Bhubaneswar');
    expect(find.text('Odisha'), findsWidgets);
    expect(find.text('Bhubaneswar, Odisha'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a PIN lookup never overwrites a city the buyer typed', (
    tester,
  ) async {
    final lookup = _FakeLookup();
    await _openForm(tester, lookup);
    await tester.enterText(_field('City'), 'Patia');
    await tester.enterText(_field('Postal code'), '751024');
    await tester.pumpAndSettle();
    expect(_text(tester, 'City'), 'Patia');
  });

  testWidgets('an unknown PIN shows a hint without blocking', (tester) async {
    final lookup = _FakeLookup();
    await _openForm(tester, lookup);
    await tester.enterText(_field('Postal code'), '999999');
    await tester.pumpAndSettle();
    expect(find.text('We could not find that PIN code'), findsOneWidget);
    expect(_text(tester, 'City'), isEmpty);
  });

  testWidgets('current location fills the whole address', (tester) async {
    final lookup = _FakeLookup()
      ..location = const AddressSuggestion(
        addressLine: '12, KIIT Road (Campus 6), Patia',
        city: 'Bhubaneswar',
        state: 'Odisha',
        postalCode: '751024',
      );
    await _openForm(tester, lookup);
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();

    // Characters the field doesn't accept are dropped.
    expect(_text(tester, 'Address line'), '12, KIIT Road Campus 6, Patia');
    expect(_text(tester, 'City'), 'Bhubaneswar');
    expect(_text(tester, 'Postal code'), '751024');
    expect(find.textContaining('Filled from your location'), findsOneWidget);
    // The PIN typed in by the location fill isn't looked up again.
    expect(lookup.pins, isEmpty);
  });

  testWidgets('a refused location permission is explained', (tester) async {
    final lookup = _FakeLookup()
      ..locationError = const AddressLookupException(
        'Location permission was not given.',
      );
    await _openForm(tester, lookup);
    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();
    expect(find.text('Location permission was not given.'), findsOneWidget);
  });
}
