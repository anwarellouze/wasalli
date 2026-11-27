import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'config.dart';
import 'theme.dart';

/// Teintes de marqueurs (évite aux applications de dépendre directement de google_maps_flutter).
class MapHue {
  MapHue._();
  static const double azure = BitmapDescriptor.hueAzure;
  static const double orange = BitmapDescriptor.hueOrange;
  static const double red = BitmapDescriptor.hueRed;
  static const double green = BitmapDescriptor.hueGreen;
}

class MapPin {
  const MapPin(
      {required this.id,
      required this.lat,
      required this.lng,
      required this.title,
      this.hue = BitmapDescriptor.hueRed});
  final String id;
  final double lat;
  final double lng;
  final String title;
  final double hue;
}

/// Carte Google avec marqueurs ; recentrée sur [focus] (ou le premier marqueur) à chaque changement.
/// Si les cartes ne sont pas activées (--dart-define=MAPS_ENABLED=true), affiche un message.
class WasalliMap extends StatefulWidget {
  const WasalliMap({
    super.key,
    required this.pins,
    this.focusId,
    this.height = 220,
    this.showMyLocation = false,
  });
  final List<MapPin> pins;
  final String? focusId;
  final double height;
  final bool showMyLocation;

  @override
  State<WasalliMap> createState() => _WasalliMapState();
}

class _WasalliMapState extends State<WasalliMap> {
  GoogleMapController? _controller;
  static const _tunis = LatLng(36.8065, 10.1815);

  MapPin? get _focus {
    if (widget.pins.isEmpty) return null;
    return widget.pins.firstWhere((p) => p.id == widget.focusId,
        orElse: () => widget.pins.first);
  }

  @override
  void didUpdateWidget(covariant WasalliMap old) {
    super.didUpdateWidget(old);
    final f = _focus;
    final oldFocus = _findFocus(old.pins, old.focusId);
    if (f != null &&
        (f.id != oldFocus?.id ||
            f.lat != oldFocus?.lat ||
            f.lng != oldFocus?.lng)) {
      _controller?.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(f.lat, f.lng), 15),
      );
    }
  }

  MapPin? _findFocus(List<MapPin> pins, String? focusId) {
    if (pins.isEmpty) return null;
    return pins.firstWhere((p) => p.id == focusId, orElse: () => pins.first);
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.mapsEnabled) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: const Color(0xFFE6ECF5),
            borderRadius: BorderRadius.circular(12)),
        child: const Text(
          "Carte indisponible : activez-la avec --dart-define=MAPS_ENABLED=true et une clé Google Maps.",
          textAlign: TextAlign.center,
          style: TextStyle(color: Brand.ink, fontSize: 13),
        ),
      );
    }
    final f = _focus;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: widget.height,
        child: GoogleMap(
          initialCameraPosition: CameraPosition(
              target: f == null ? _tunis : LatLng(f.lat, f.lng),
              zoom: f == null ? 11 : 14),
          onMapCreated: (c) => _controller = c,
          markers: {
            for (final p in widget.pins)
              Marker(
                  markerId: MarkerId(p.id),
                  position: LatLng(p.lat, p.lng),
                  infoWindow: InfoWindow(title: p.title),
                  icon: BitmapDescriptor.defaultMarkerWithHue(p.hue)),
          },
          myLocationEnabled: widget.showMyLocation,
          myLocationButtonEnabled: widget.showMyLocation,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          // La carte est dans une liste défilante : elle capte les gestes tactiles pour pouvoir être déplacée.
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(
                () => EagerGestureRecognizer()),
          },
        ),
      ),
    );
  }
}
