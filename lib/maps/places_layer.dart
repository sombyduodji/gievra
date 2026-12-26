import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n.dart';
import 'places.dart';

/// Kuntosalit ja ulkokuntosalit merkkeinä kartalla, kun on lähennetty kaupunginosan tasolle. Napautus näyttää nimen.
class PlacesLayer extends StatefulWidget {
  final PlaceCache cache;
  const PlacesLayer({super.key, required this.cache});

  /// Kauempaa merkit peittäisivät kartan, ja laattoja olisi luettavana kymmeniä.
  static const minZoom = 13.5;

  @override
  State<PlacesLayer> createState() => _PlacesLayerState();
}

class _PlacesLayerState extends State<PlacesLayer> {
  Set<(int, int)> _want = const {};
  bool _busy = false;

  /// Näkyvän alueen laatat, keskeltä ulospäin.
  Set<(int, int)> _visible(MapCamera cam, int z) {
    final n = 1 << z, b = cam.visibleBounds;
    double tx(double lon) => (lon + 180) / 360 * n;
    double ty(double lat) {
      final r = lat.clamp(-85.0, 85.0) * math.pi / 180;
      return (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n;
    }

    final cx = tx(cam.center.longitude) - .5, cy = ty(cam.center.latitude) - .5;
    final out = [
      for (var x = tx(b.west).floor(); x <= tx(b.east).floor(); x++)
        for (var y = ty(b.north).floor(); y <= ty(b.south).floor(); y++)
          if (x >= 0 && y >= 0 && x < n && y < n) (x, y),
    ];
    double d((int, int) t) => (t.$1 - cx) * (t.$1 - cx) + (t.$2 - cy) * (t.$2 - cy);
    out.sort((a, b) => d(a).compareTo(d(b)));
    return out.take(150).toSet();
  }

  /// Laatta kerrallaan: kartan siirto kesken luvun vaihtaa tavoitteen, vanhoja ei lueta loppuun.
  Future<void> _fill() async {
    if (_busy) return;
    _busy = true;
    try {
      while (mounted) {
        final next = _want.where((t) => widget.cache.peek(t.$1, t.$2) == null).firstOrNull;
        if (next == null) break;
        await widget.cache.load(next.$1, next.$2);
        if (mounted && (widget.cache.peek(next.$1, next.$2)?.isNotEmpty ?? false)) setState(() {});
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cam = MapCamera.of(context);
    final z = widget.cache.zoom;
    if (z == null || cam.zoom < PlacesLayer.minZoom) {
      _want = const {};
      return const SizedBox.shrink();
    }
    _want = _visible(cam, z);
    if (_want.any((t) => widget.cache.peek(t.$1, t.$2) == null)) _fill();
    final cs = Theme.of(context).colorScheme;
    final places = uniquePlaces([for (final t in _want) ...?widget.cache.peek(t.$1, t.$2)]);
    return MarkerLayer(
      markers: [
        for (final p in places)
          Marker(
            point: LatLng(p.lat, p.lon),
            width: 36,
            height: 36,
            child: Tooltip(
              message: placeLabel(p),
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 4),
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: cs.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: cs.onSurfaceVariant, width: 1.5),
                  ),
                  child: Icon(p.outdoor ? Icons.park : Icons.fitness_center, size: 14, color: cs.onSurface),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Kuntosali · Nimi", nimettömälle pelkkä laji.
String placeLabel(MapPlace p) {
  final kind = p.outdoor ? t('Ulkokuntosali') : t('Kuntosali');
  return p.name.isEmpty ? kind : '$kind · ${p.name}';
}
