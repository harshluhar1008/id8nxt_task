import 'package:geolocator/geolocator.dart';

import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';

/// Why the location could not be read, in words the agent can act on.
class LocationException implements Exception {
  const LocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads the phone's current GPS position.
abstract class LocationProvider {
  /// Throws [LocationException] if location is off, not allowed, or times out.
  Future<GeoPoint> current();
}

/// Real implementation using `geolocator`. GPS needs no mobile signal, so
/// this works offline like the rest of the app.
class DeviceLocationProvider implements LocationProvider {
  @override
  Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException('Location is turned off on this phone');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'Location is not allowed. Turn it on in Settings for this app.',
      );
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException('Location permission was not given');
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return GeoPoint(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyMeters: p.accuracy,
      );
    } catch (_) {
      throw const LocationException('Could not get a GPS fix. Try again.');
    }
  }
}
