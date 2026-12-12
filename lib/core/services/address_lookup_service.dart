import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'package:madebyhands/core/constants/indian_states.dart';
import 'package:madebyhands/core/services/payment_api.dart';

/// Parts of an address filled in automatically. Empty strings mean unknown.
class AddressSuggestion {
  final String addressLine;
  final String city;

  /// One of [kIndianStatesAndUnionTerritories], or null when the name could
  /// not be matched.
  final String? state;
  final String postalCode;

  const AddressSuggestion({
    this.addressLine = '',
    this.city = '',
    this.state,
    this.postalCode = '',
  });

  factory AddressSuggestion.fromJson(Map<String, dynamic> json) =>
      AddressSuggestion(
        addressLine: (json['addressLine'] as String? ?? '').trim(),
        city: (json['city'] as String? ?? '').trim(),
        state: matchIndianState(json['state'] as String?),
        postalCode: (json['postalCode'] as String? ?? '').trim(),
      );
}

/// A lookup that failed, with a message that can be shown as is.
class AddressLookupException implements Exception {
  final String message;
  const AddressLookupException(this.message);

  @override
  String toString() => message;
}

/// Fills in the address form from a PIN code or the device's location, using
/// `/api/address-lookup` (India Post and OpenStreetMap behind it).
class AddressLookupService {
  final Dio _dio;

  /// Replaced in tests.
  final Future<String?> Function() _idToken;
  final Future<Position> Function() _currentPosition;

  AddressLookupService({
    Dio? dio,
    Future<String?> Function()? idToken,
    Future<Position> Function()? currentPosition,
  }) : _dio = dio ?? PaymentApi.createClient(),
       _idToken = idToken ?? PaymentApi.idToken,
       _currentPosition = currentPosition ?? _devicePosition;

  Future<AddressSuggestion> fromPincode(String pincode) =>
      _lookup({'pincode': pincode});

  /// Asks for location permission if needed, then looks up where the device
  /// is. Throws [AddressLookupException] with a readable reason.
  Future<AddressSuggestion> fromCurrentLocation() async {
    final Position position;
    try {
      position = await _currentPosition();
    } on AddressLookupException {
      rethrow;
    } catch (_) {
      throw const AddressLookupException(
        'Could not get your location. Please type the address instead.',
      );
    }
    return _lookup({
      'latitude': position.latitude,
      'longitude': position.longitude,
    });
  }

  static Future<Position> _devicePosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AddressLookupException(
        'Location is turned off. Turn it on and try again.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const AddressLookupException(
        'Location access is blocked for MadeByHands. Allow it in your '
        'settings, or type the address.',
      );
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      throw const AddressLookupException('Location permission was not given.');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  Future<AddressSuggestion> _lookup(Map<String, Object> body) async {
    try {
      final token = await _idToken();
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/address-lookup',
        data: body,
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      return AddressSuggestion.fromJson(response.data ?? const {});
    } on DioException catch (error) {
      throw AddressLookupException(
        PaymentApi.errorMessage(
          error,
          fallback: 'Address lookup is unavailable. Please type the address.',
        ),
      );
    }
  }
}
