import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import 'map_scene.dart';
import 'map_style.dart';

/// Where the map opens without anything to show: the middle of Cairo.
const _cairo = LatLng(30.0444, 31.2357);
const _cityZoom = 11.0;
const _streetZoom = 15.5;

const _source = 'fourb';

/// The style is the same on every screen, so it is loaded once.
final _styles = MapStyleLoader();

/// A [MapViewBuilder] that shows OpenFreeMap through MapLibre.
Widget fourBMap(
  BuildContext context,
  MapScene scene, {
  ValueChanged<GeoPoint>? onMoved,
}) => FourBMap(scene: scene, onMoved: onMoved);

class FourBMap extends StatefulWidget {
  const FourBMap({required this.scene, this.onMoved, super.key});

  final MapScene scene;
  final ValueChanged<GeoPoint>? onMoved;

  @override
  State<FourBMap> createState() => _FourBMapState();
}

class _FourBMapState extends State<FourBMap> {
  MapLibreMapController? _controller;
  FourBColors? _colors;
  String? _language;
  String? _style;

  /// Whether the pins can be drawn: they go away with every new style.
  var _ready = false;

  /// Whether a person touched the map since the app last moved it.
  var _touched = false;

  /// Whether the person moved the map away from what the app shows.
  var _explored = false;

  /// The centre that the app or a person last chose.
  LatLng? _center;
  Size? _size;
  Timer? _refit;

  /// Counts the styles, so a slow one can't replace a newer one.
  var _loads = 0;
  Timer? _retry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final colors = FourBColors.of(context);
    final language = Localizations.localeOf(context).languageCode;
    if (colors == _colors && language == _language) return;
    _colors = colors;
    _language = language;
    unawaited(_loadStyle());
  }

  Future<void> _loadStyle() async {
    final load = ++_loads;
    _retry?.cancel();
    final style = await _styles.load(
      colors: _colors!,
      languageCode: _language!,
    );
    if (!mounted || load != _loads) return;
    final next = style ?? MapStyleLoader.empty(_colors!);
    if (next != _style) {
      setState(() {
        _style = next;
        _ready = false;
      });
    }
    if (style == null) {
      _retry = Timer(const Duration(seconds: 10), _loadStyle);
    }
  }

  @override
  void didUpdateWidget(FourBMap old) {
    super.didUpdateWidget(old);
    if (!widget.scene.sameContent(old.scene)) unawaited(_draw());
    if (!widget.scene.sameFocus(old.scene)) unawaited(_focus());
  }

  @override
  void dispose() {
    _retry?.cancel();
    _refit?.cancel();
    super.dispose();
  }

  Future<void> _styleLoaded() async {
    final controller = _controller;
    final colors = _colors!;
    if (controller == null) return;
    final scale = MediaQuery.devicePixelRatioOf(context);
    try {
      for (final marker in MapMarker.values) {
        await controller.addImage(
          marker.name,
          await marker.toPng(colors, scale),
          false,
          // Without it, some platforms draw one point for each pixel.
          scale,
        );
      }
      await controller.addGeoJsonSource(_source, _features());
      await controller.addLineLayer(
        _source,
        'fourb-route',
        LineLayerProperties(
          lineColor: hexColor(colors.mapRoute),
          lineWidth: 6,
          lineCap: 'round',
          lineJoin: 'round',
        ),
        filter: ['==', r'$type', 'LineString'],
        enableInteraction: false,
      );
      await controller.addSymbolLayer(
        _source,
        'fourb-pins',
        const SymbolLayerProperties(
          iconImage: ['get', 'marker'],
          iconAllowOverlap: true,
          iconIgnorePlacement: true,
        ),
        filter: ['==', r'$type', 'Point'],
        enableInteraction: false,
      );
      if (!mounted) return;
      _ready = true;
      // The scene may have changed while the layers were added.
      await _draw();
      await _focus(animate: false);
    } on Exception {
      // The map was closed, or its style changed again, in the meantime.
    }
  }

  Map<String, dynamic> _features() {
    final scene = widget.scene;
    List<double> at(GeoPoint point) => [point.longitude, point.latitude];
    Map<String, dynamic> pin(MapMarker marker, GeoPoint point) => {
      'type': 'Feature',
      'properties': {'marker': marker.name},
      'geometry': {'type': 'Point', 'coordinates': at(point)},
    };
    return {
      'type': 'FeatureCollection',
      'features': [
        if (scene.route.length > 1)
          {
            'type': 'Feature',
            'properties': <String, Object>{},
            'geometry': {
              'type': 'LineString',
              'coordinates': [for (final point in scene.route) at(point)],
            },
          },
        if (scene.position case final point?) pin(MapMarker.position, point),
        if (scene.pickup case final point?) pin(MapMarker.pickup, point),
        if (scene.destination case final point?)
          pin(MapMarker.destination, point),
      ],
    };
  }

  Future<void> _draw() async {
    if (!_ready) return;
    try {
      await _controller?.setGeoJsonSource(_source, _features());
    } on Exception {
      // The map was closed in the meantime.
    }
  }

  Future<void> _focus({bool animate = true}) async {
    final points = widget.scene.focus;
    final controller = _controller;
    if (controller == null || points.isEmpty) return;
    _touched = false;
    _explored = false;
    _center = null;
    final CameraUpdate update;
    if (points.length == 1) {
      _center = _latLng(points.single);
      update = CameraUpdate.newLatLngZoom(_latLng(points.single), _streetZoom);
    } else {
      final latitudes = points.map((p) => p.latitude);
      final longitudes = points.map((p) => p.longitude);
      const edge = FourBSpacing.s40;
      update = CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(latitudes.reduce(min), longitudes.reduce(min)),
          northeast: LatLng(latitudes.reduce(max), longitudes.reduce(max)),
        ),
        left: edge,
        right: edge,
        // Below the status bar and the back button, and above the sheet's edge.
        top: MediaQuery.paddingOf(context).top + edge,
        bottom: edge,
      );
    }
    try {
      await (animate
          ? controller.animateCamera(update)
          : controller.moveCamera(update));
    } on Exception {
      // The map was closed in the meantime.
    }
  }

  void _cameraIdle() {
    final target = _controller?.cameraPosition?.target;
    if (!_touched || target == null) return;
    _touched = false;
    final center = _center;
    // About a metre. A tap can end without a move.
    const still = 0.00001;
    if (center != null &&
        (center.latitude - target.latitude).abs() < still &&
        (center.longitude - target.longitude).abs() < still) {
      return;
    }
    _center = target;
    _explored = true;
    widget.onMoved?.call(GeoPoint(target.latitude, target.longitude));
  }

  /// A route has to fit again when the sheet below the map grows.
  void _resized(Size size) {
    if (size == _size) return;
    final first = _size == null;
    _size = size;
    if (first || widget.scene.focus.length < 2) return;
    _refit?.cancel();
    // The map itself takes its new size a moment later.
    _refit = Timer(const Duration(milliseconds: 200), () {
      if (mounted && !_explored) unawaited(_focus());
    });
  }

  static LatLng _latLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);

  @override
  Widget build(BuildContext context) {
    final style = _style;
    final first = widget.scene.focus.firstOrNull;
    return Semantics(
      label: AppLocalizations.of(context).mapLabel,
      image: true,
      excludeSemantics: true,
      child: ColoredBox(
        color: FourBColors.of(context).mapLand,
        child: style == null
            ? const SizedBox.expand()
            : Listener(
                // A double tap also moves the map, without a drag.
                onPointerDown: (_) => _touched = true,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _resized(constraints.biggest);
                    return MapLibreMap(
                      styleString: style,
                      initialCameraPosition: CameraPosition(
                        target: first == null ? _cairo : _latLng(first),
                        zoom: first == null ? _cityZoom : _streetZoom,
                      ),
                      onMapCreated: (controller) => _controller = controller,
                      onStyleLoadedCallback: _styleLoaded,
                      onCameraIdle: _cameraIdle,
                      trackCameraPosition: true,
                      compassEnabled: false,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      // MapAttribution shows it, together with the search service.
                      attributionEnabled: false,
                      gestureRecognizers: const {
                        Factory<OneSequenceGestureRecognizer>(
                          EagerGestureRecognizer.new,
                        ),
                      },
                    );
                  },
                ),
              ),
      ),
    );
  }
}
