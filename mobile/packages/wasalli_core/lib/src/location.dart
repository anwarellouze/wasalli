import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';

class LocationFailure implements Exception {
  const LocationFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

String locationErrorMessage(Object error) =>
    'Impossible de récupérer votre position : $error';

/// Récupère la position ou fournit une erreur exploitable par l'interface.
/// [askPermission] = true : affiche la demande système si nécessaire.
Future<Position> currentPosition({bool askPermission = true}) async {
  if (kIsWeb && !_isSecureLocationOrigin(Uri.base)) {
    throw const LocationFailure(
      'La géolocalisation dans le navigateur nécessite HTTPS ou localhost. '
      'Ouvrez Wasalli sur localhost ou utilisez l’application Android.',
    );
  }
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationFailure(
        'Activez le service de localisation de votre appareil puis réessayez.');
  }
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied && askPermission) {
    perm = await Geolocator.requestPermission();
  }
  if (perm == LocationPermission.deniedForever) {
    throw const LocationFailure(
        'Autorisez la localisation de Wasalli dans les paramètres de votre appareil.');
  }
  if (perm == LocationPermission.denied) {
    throw const LocationFailure(
        'Autorisez Wasalli à accéder à votre position pour continuer.');
  }
  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
    );
  } on TimeoutException {
    throw const LocationFailure(
        'La récupération GPS a expiré. Vérifiez le signal et réessayez.');
  } on LocationServiceDisabledException {
    throw const LocationFailure(
        'Activez le service de localisation de votre appareil puis réessayez.');
  } on PermissionDeniedException {
    throw const LocationFailure(
        'Autorisez Wasalli à accéder à votre position dans les paramètres.');
  }
}

bool _isSecureLocationOrigin(Uri uri) {
  return uri.scheme == 'https' ||
      const {'localhost', '127.0.0.1', '::1'}.contains(uri.host);
}

final Map<String, ({double lat, double lng})?> _geocodeCache = {};

/// Géocode une adresse texte (mise en cache). Null si introuvable.
Future<({double lat, double lng})?> geocodeAddress(String? address) async {
  if (address == null || address.trim().isEmpty) return null;
  final key = address.trim();
  if (_geocodeCache.containsKey(key)) return _geocodeCache[key];
  try {
    final list = await geo.locationFromAddress(key);
    final r = list.isEmpty
        ? null
        : (lat: list.first.latitude, lng: list.first.longitude);
    _geocodeCache[key] = r;
    return r;
  } catch (_) {
    return null;
  }
}
