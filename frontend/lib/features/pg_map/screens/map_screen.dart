import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre/maplibre.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_banner.dart';
import '../../pg_listings/models/location_preset.dart';
import '../../pg_listings/models/pg_filter_model.dart';
import '../../pg_listings/models/pg_model.dart';
import '../../pg_listings/providers/favourite_provider.dart';
import '../../pg_listings/providers/pg_provider.dart';
import '../../pg_listings/widgets/location_picker_sheet.dart';
import '../../pg_listings/widgets/pg_card.dart';
import '../../pg_listings/widgets/pg_filter_sheet.dart';
import '../../pg_listings/widgets/pg_state_views.dart';
import '../providers/pg_map_provider.dart';
import '../services/location_service.dart';

const String kOpenFreeMapLibertyStyleUrl =
    'https://tiles.openfreemap.org/styles/liberty';

/// Map-agnostic marker descriptor shared between [MapLibreMap] and tests.
class MapPinData {
  const MapPinData({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.title,
    this.subtitle,
    this.isUserLocation = false,
    this.isDeviceGps = false,
    this.pg,
    this.onTap,
  });

  final String id;
  final double latitude;
  final double longitude;
  final String title;
  final String? subtitle;
  final bool isUserLocation;
  final bool isDeviceGps;
  final PgModel? pg;
  final VoidCallback? onTap;
}

/// Map-agnostic radius overlay descriptor shared between [MapLibreMap] and tests.
class MapCircleData {
  const MapCircleData({
    required this.latitude,
    required this.longitude,
    required this.radiusKm,
  });

  final double latitude;
  final double longitude;
  final double radiusKm;
}

typedef MapCanvasBuilder = Widget Function(
  BuildContext context,
  PgMapProvider provider,
  List<MapPinData> pins,
  MapCircleData radiusCircle,
);

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.mapBuilder,
  });

  /// Optional custom builder used instead of the native MapLibre platform view.
  final MapCanvasBuilder? mapBuilder;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const List<double> _radiusOptions = <double>[5, 10, 15, 25];
  MapController? _mapController;

  double? _lastLat;
  double? _lastLng;
  double? _lastRadiusKm;
  Position? _cameraTarget;
  bool _hasPanned = false;
  bool _showListView = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final SelectedLocation userLocation =
          context.read<PgProvider>().selectedLocation;
      context.read<PgMapProvider>().initialize(fallbackLocation: userLocation);
    });
  }

  Future<void> _animateCameraIfChanged(PgMapProvider provider) async {
    final MapController? controller = _mapController;
    if (controller == null) return;
    if (_lastLat == provider.latitude &&
        _lastLng == provider.longitude &&
        _lastRadiusKm == provider.radiusKm) {
      return;
    }

    _lastLat = provider.latitude;
    _lastLng = provider.longitude;
    _lastRadiusKm = provider.radiusKm;
    _hasPanned = false;

    await controller.animateCamera(
      center: Position(provider.longitude, provider.latitude),
      zoom: _zoomForRadius(provider.radiusKm),
      nativeDuration: const Duration(milliseconds: 550),
    );
  }

  Future<void> _recenterMap(PgMapProvider provider) async {
    setState(() => _hasPanned = false);
    await _mapController?.animateCamera(
      center: Position(provider.longitude, provider.latitude),
      zoom: _zoomForRadius(provider.radiusKm),
      nativeDuration: const Duration(milliseconds: 500),
    );
  }

  Future<void> _zoomBy(double delta) async {
    final MapController? controller = _mapController;
    if (controller == null) return;
    final MapCamera current = controller.camera ?? controller.getCamera();
    final double nextZoom = (current.zoom + delta).clamp(2.0, 20.0);
    await controller.animateCamera(
      center: current.center,
      zoom: nextZoom,
      nativeDuration: const Duration(milliseconds: 260),
    );
  }

  Future<void> _searchVisibleArea(PgMapProvider provider) async {
    final Position? target = _cameraTarget;
    if (target == null) return;

    final double lat = target.lat.toDouble();
    final double lng = target.lng.toDouble();

    setState(() => _hasPanned = false);
    final SelectedLocation area = SelectedLocation(
      label: 'Map Area',
      latitude: lat,
      longitude: lng,
    );
    await provider.searchArea(
      latitude: lat,
      longitude: lng,
      label: area.label,
    );
    if (mounted) {
      await context.read<PgProvider>().updateLocation(area);
    }
  }

  FavouriteProvider? _maybeFavouriteProvider(BuildContext context) {
    try {
      return context.watch<FavouriteProvider>();
    } catch (_) {
      return null;
    }
  }

  double _zoomForRadius(double radiusKm) {
    if (radiusKm <= 5) return 13.5;
    if (radiusKm <= 10) return 12.5;
    if (radiusKm <= 15) return 11.8;
    return 11.0;
  }

  Color _colorForGender(String genderType) {
    switch (genderType) {
      case 'boys':
        return Colors.blue.shade700;
      case 'girls':
        return Colors.pink.shade600;
      case 'unisex':
        return Colors.green.shade700;
      default:
        return Colors.deepOrange;
    }
  }

  List<MapPinData> _buildPins(PgMapProvider provider) {
    final List<MapPinData> pins = <MapPinData>[
      MapPinData(
        id: 'current_location',
        latitude: provider.latitude,
        longitude: provider.longitude,
        title: provider.locationLabel,
        subtitle: provider.isUsingDeviceLocation
            ? 'Your current GPS location'
            : 'Selected search center',
        isUserLocation: true,
        isDeviceGps: provider.isUsingDeviceLocation,
      ),
    ];

    for (final PgModel pg in provider.nearbyPgs) {
      final PgLocation? loc = pg.location;
      if (loc == null || !loc.hasCoordinates) continue;

      pins.add(
        MapPinData(
          id: 'pg_${pg.id}',
          latitude: loc.latitude!,
          longitude: loc.longitude!,
          title: pg.pgName,
          subtitle: '${pg.genderLabel} • ${pg.rent.formattedRange}',
          pg: pg,
          onTap: () => provider.selectPg(pg),
        ),
      );
    }

    return pins;
  }

  List<Marker> _buildMapLibreMarkers(
    PgMapProvider provider,
    List<MapPinData> pins,
  ) {
    return pins.map((MapPinData pin) {
      if (pin.isUserLocation) {
        return Marker(
          point: Position(pin.longitude, pin.latitude),
          size: const Size(28, 28),
          child: Tooltip(
            message: pin.title,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (pin.isDeviceGps
                        ? const Color(0xFF2563EB)
                        : AppTheme.teal)
                    .withValues(alpha: 0.22),
              ),
              padding: const EdgeInsets.all(5),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pin.isDeviceGps
                      ? const Color(0xFF2563EB)
                      : AppTheme.teal,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      final PgModel pg = pin.pg!;
      final bool isSelected = provider.selectedPg?.id == pg.id;
      final Color markerColor = _colorForGender(pg.genderType);

      return Marker(
        point: Position(pin.longitude, pin.latitude),
        size: isSelected ? const Size(42, 46) : const Size(36, 40),
        alignment: Alignment.bottomCenter,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: pin.onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: isSelected ? 34 : 30,
                height: isSelected ? 34 : 30,
                decoration: BoxDecoration(
                  color: markerColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? AppTheme.deepBlue : Colors.white,
                    width: isSelected ? 3 : 2,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: isSelected ? 8 : 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.apartment_rounded,
                  size: isSelected ? 18 : 15,
                  color: Colors.white,
                ),
              ),
              Container(
                width: 4,
                height: 6,
                decoration: BoxDecoration(
                  color: markerColor,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(4),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList(growable: false);
  }

  Polygon _buildRadiusPolygon(double lat, double lng, double radiusKm) {
    const int steps = 64;
    const double earthRadiusKm = 6371.0;
    final double latRad = lat * math.pi / 180.0;
    final double lngRad = lng * math.pi / 180.0;
    final double angularDistance = radiusKm / earthRadiusKm;

    final List<Position> ring = <Position>[];
    for (int i = 0; i <= steps; i++) {
      final double bearing = 2.0 * math.pi * i / steps;
      final double pointLat = math.asin(
        math.sin(latRad) * math.cos(angularDistance) +
            math.cos(latRad) * math.sin(angularDistance) * math.cos(bearing),
      );
      final double pointLng = lngRad +
          math.atan2(
            math.sin(bearing) * math.sin(angularDistance) * math.cos(latRad),
            math.cos(angularDistance) - math.sin(latRad) * math.sin(pointLat),
          );
      ring.add(
        Position(pointLng * 180.0 / math.pi, pointLat * 180.0 / math.pi),
      );
    }

    return Polygon(coordinates: <List<Position>>[ring]);
  }

  Future<void> _openManualLocationPicker(PgMapProvider provider) async {
    final SelectedLocation current = SelectedLocation(
      label: provider.locationLabel,
      latitude: provider.latitude,
      longitude: provider.longitude,
    );

    final SelectedLocation? picked =
        await showModalBottomSheet<SelectedLocation>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => LocationPickerSheet(
        currentLocation: current,
        onUseCurrentLocation: () => provider.detectCurrentLocationOnly(),
      ),
    );

    if (picked == null || !mounted) return;

    if (!picked.hasCoordinates) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select one of the localities with coordinates for map search.',
          ),
        ),
      );
      return;
    }

    await provider.setManualLocation(picked);
    if (mounted) {
      await context.read<PgProvider>().updateLocation(picked);
    }
  }

  Future<void> _openFilterSheet(PgMapProvider provider) async {
    final PgFilter? next = await showModalBottomSheet<PgFilter>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PgFilterSheet(initialFilter: provider.filter),
    );

    if (next != null && mounted) {
      await provider.applyFilter(next);
    }
  }

  Future<void> _openDirections(PgMapProvider provider, PgModel pg) async {
    final bool opened = await provider.openDirections(pg);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open external map directions.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final PgMapProvider provider = context.watch<PgMapProvider>();
    final List<MapPinData> pins = _buildPins(provider);
    final MapCircleData radiusCircle = MapCircleData(
      latitude: provider.latitude,
      longitude: provider.longitude,
      radiusKm: provider.radiusKm,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _animateCameraIfChanged(provider);
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby PGs on Map'),
        actions: <Widget>[
          IconButton(
            tooltip: _showListView ? 'Show Map View' : 'Show List View',
            onPressed: () => setState(() => _showListView = !_showListView),
            icon: Icon(
              _showListView ? Icons.map_outlined : Icons.view_list_rounded,
            ),
          ),
          Badge(
            isLabelVisible: provider.filter.activeFilterCount > 0,
            label: Text('${provider.filter.activeFilterCount}'),
            child: IconButton(
              tooltip: 'Filter Nearby PGs',
              onPressed: () => _openFilterSheet(provider),
              icon: const Icon(Icons.tune_rounded),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sort Nearby PGs',
            initialValue: provider.sort,
            onSelected: provider.updateSort,
            itemBuilder: (_) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'distance',
                child: Text('Distance: Nearest'),
              ),
              PopupMenuItem<String>(
                value: 'rent_asc',
                child: Text('Rent: Low to High'),
              ),
              PopupMenuItem<String>(
                value: 'rent_desc',
                child: Text('Rent: High to Low'),
              ),
            ],
            icon: const Icon(Icons.sort_rounded),
          ),
          IconButton(
            tooltip: 'Use Current GPS Location',
            onPressed: provider.isBusy
                ? null
                : () async {
                    final PgProvider pgProvider = context.read<PgProvider>();
                    await provider.detectCurrentLocationAndLoad();
                    if (mounted && provider.isUsingDeviceLocation) {
                      await pgProvider.updateLocation(provider.currentLocation);
                    }
                  },
            icon: const Icon(Icons.my_location_rounded),
          ),
          IconButton(
            tooltip: 'Refresh Nearby PGs',
            onPressed:
                provider.isBusy ? null : () => provider.loadNearbyPgs(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _showListView
          ? _buildNearbyListView(context, provider)
          : Stack(
              children: <Widget>[
                Positioned.fill(
                  child: widget.mapBuilder != null
                      ? widget.mapBuilder!(context, provider, pins, radiusCircle)
                      : MapLibreMap(
                          options: MapOptions(
                            initStyle: kOpenFreeMapLibertyStyleUrl,
                            initCenter:
                                Position(provider.longitude, provider.latitude),
                            initZoom: _zoomForRadius(provider.radiusKm),
                          ),
                          onMapCreated: (MapController controller) {
                            _mapController = controller;
                            _lastLat = provider.latitude;
                            _lastLng = provider.longitude;
                            _lastRadiusKm = provider.radiusKm;
                          },
                          onEvent: (MapEvent event) {
                            if (event is MapEventMoveCamera) {
                              _cameraTarget = event.camera.center;
                              final double dLat =
                                  (event.camera.center.lat.toDouble() -
                                          provider.latitude)
                                      .abs();
                              final double dLng =
                                  (event.camera.center.lng.toDouble() -
                                          provider.longitude)
                                      .abs();
                              if ((dLat > 0.005 || dLng > 0.005) &&
                                  !_hasPanned) {
                                setState(() => _hasPanned = true);
                              }
                            } else if (event is MapEventClick) {
                              provider.selectPg(null);
                            }
                          },
                          layers: <Layer>[
                            PolygonLayer(
                              polygons: <Polygon>[
                                _buildRadiusPolygon(
                                  provider.latitude,
                                  provider.longitude,
                                  provider.radiusKm,
                                ),
                              ],
                              color: AppTheme.teal.withValues(alpha: 0.10),
                              outlineColor:
                                  AppTheme.teal.withValues(alpha: 0.55),
                            ),
                          ],
                          children: <Widget>[
                            WidgetLayer(
                              allowInteraction: true,
                              markers: _buildMapLibreMarkers(provider, pins),
                            ),
                            const SourceAttribution(
                              alignment: Alignment.bottomLeft,
                              padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
                            ),
                          ],
                        ),
                ),
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _MapControlsCard(
                        locationLabel: provider.locationLabel,
                        radiusKm: provider.radiusKm,
                        radiusOptions: _radiusOptions,
                        onChangeLocation: () =>
                            _openManualLocationPicker(provider),
                        onRadiusChanged: provider.updateRadius,
                      ),
                      if (provider.locationIssue != null &&
                          provider.locationMessage != null) ...<Widget>[
                        const SizedBox(height: 8),
                        _PermissionBanner(
                          issue: provider.locationIssue!,
                          message: provider.locationMessage!,
                          onRetryPermission: () =>
                              provider.detectCurrentLocationAndLoad(),
                          onOpenSettings: () {
                            if (provider.locationIssue ==
                                LocationIssue.serviceDisabled) {
                              provider.openLocationSettings();
                            } else {
                              provider.openAppSettings();
                            }
                          },
                          onChooseManually: () =>
                              _openManualLocationPicker(provider),
                        ),
                      ],
                      if (provider.errorMessage != null) ...<Widget>[
                        const SizedBox(height: 8),
                        ErrorBanner(message: provider.errorMessage!),
                      ],
                      if (_hasPanned && _cameraTarget != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Center(
                          child: FilledButton.icon(
                            onPressed: provider.isBusy
                                ? null
                                : () => _searchVisibleArea(provider),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.deepBlue,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 40),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            icon: const Icon(Icons.search_rounded, size: 18),
                            label: const Text('Search This Area'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.mapBuilder == null)
                  Positioned(
                    right: 16,
                    bottom: provider.selectedPg != null ? 210 : 96,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        FloatingActionButton.small(
                          heroTag: 'map_recenter_fab',
                          tooltip: 'Recenter Map',
                          onPressed: () => _recenterMap(provider),
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.deepBlue,
                          child: const Icon(Icons.center_focus_strong_rounded),
                        ),
                        const SizedBox(height: 8),
                        FloatingActionButton.small(
                          heroTag: 'map_zoom_in_fab',
                          tooltip: 'Zoom In',
                          onPressed: () => _zoomBy(1.0),
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.deepBlue,
                          child: const Icon(Icons.add_rounded),
                        ),
                        const SizedBox(height: 8),
                        FloatingActionButton.small(
                          heroTag: 'map_zoom_out_fab',
                          tooltip: 'Zoom Out',
                          onPressed: () => _zoomBy(-1.0),
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.deepBlue,
                          child: const Icon(Icons.remove_rounded),
                        ),
                      ],
                    ),
                  ),
                if (provider.isBusy)
                  const Positioned(
                    top: 150,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Card(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2.2),
                              ),
                              SizedBox(width: 10),
                              Text('Finding nearby PGs...'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (provider.selectedPg != null)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _SelectedPgBottomCard(
                      pg: provider.selectedPg!,
                      onClose: () => provider.selectPg(null),
                      onDirections: () =>
                          _openDirections(provider, provider.selectedPg!),
                      onViewDetails: () => context.push(
                        AppRoutes.pgDetailsPath(provider.selectedPg!.id),
                      ),
                    ),
                  )
                else if (!provider.isBusy &&
                    provider.errorMessage == null &&
                    provider.nearbyPgs.isEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.location_searching_rounded,
                              color: AppTheme.teal,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'No PG listings found within ${provider.radiusKm.toInt()} km of ${provider.locationLabel}.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  _openManualLocationPicker(provider),
                              child: const Text('Change'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildNearbyListView(BuildContext context, PgMapProvider provider) {
    final PgProvider pgProvider = context.watch<PgProvider>();
    final FavouriteProvider? favProvider = _maybeFavouriteProvider(context);

    return SafeArea(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: _MapControlsCard(
              locationLabel: provider.locationLabel,
              radiusKm: provider.radiusKm,
              radiusOptions: _radiusOptions,
              onChangeLocation: () => _openManualLocationPicker(provider),
              onRadiusChanged: provider.updateRadius,
            ),
          ),
          Expanded(
            child: provider.isBusy
                ? const PgLoadingView(message: 'Finding nearby PGs...')
                : provider.errorMessage != null
                    ? PgErrorView(
                        message: provider.errorMessage!,
                        onRetry: () => provider.loadNearbyPgs(),
                      )
                    : provider.nearbyPgs.isEmpty
                        ? PgEmptyView(
                            icon: Icons.location_searching_rounded,
                            title: 'No nearby PGs found',
                            subtitle:
                                'No active PGs found within ${provider.radiusKm.toInt()} km of ${provider.locationLabel}.',
                            actionLabel: 'Change Location',
                            onAction: () => _openManualLocationPicker(provider),
                          )
                        : RefreshIndicator(
                            onRefresh: () => provider.loadNearbyPgs(),
                            child: ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              itemCount: provider.nearbyPgs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 14),
                              itemBuilder: (BuildContext context, int index) {
                                final PgModel pg = provider.nearbyPgs[index];
                                return PgCard(
                                  pg: pg,
                                  isFavourite:
                                      favProvider?.isFavourite(pg.id) ?? false,
                                  isCompared:
                                      pgProvider.isSelectedForCompare(pg.id),
                                  onToggleCompare: () =>
                                      pgProvider.toggleCompare(pg),
                                  onToggleFavourite: () {
                                    if (favProvider != null) {
                                      favProvider.toggleFavourite(pg);
                                    }
                                  },
                                  onViewDetails: () => context.push(
                                    AppRoutes.pgDetailsPath(pg.id),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

class _MapControlsCard extends StatelessWidget {
  const _MapControlsCard({
    required this.locationLabel,
    required this.radiusKm,
    required this.radiusOptions,
    required this.onChangeLocation,
    required this.onRadiusChanged,
  });

  final String locationLabel;
  final double radiusKm;
  final List<double> radiusOptions;
  final VoidCallback onChangeLocation;
  final ValueChanged<double> onRadiusChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.location_on_rounded,
                  color: AppTheme.teal,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    locationLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: onChangeLocation,
                  child: const Text('Change'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  ...radiusOptions.map((double r) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('${r.toInt()} km'),
                        selected: radiusKm == r,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => onRadiusChanged(r),
                      ),
                    );
                  }),
                  const SizedBox(width: 8),
                  const _LegendDot(color: Colors.blue, label: 'Boys'),
                  const SizedBox(width: 8),
                  const _LegendDot(color: Colors.pink, label: 'Girls'),
                  const SizedBox(width: 8),
                  const _LegendDot(color: Colors.green, label: 'Unisex'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
        ),
      ],
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({
    required this.issue,
    required this.message,
    required this.onRetryPermission,
    required this.onOpenSettings,
    required this.onChooseManually,
  });

  final LocationIssue issue;
  final String message;
  final VoidCallback onRetryPermission;
  final VoidCallback onOpenSettings;
  final VoidCallback onChooseManually;

  @override
  Widget build(BuildContext context) {
    final bool needsSettings =
        issue == LocationIssue.permissionPermanentlyDenied ||
            issue == LocationIssue.serviceDisabled;

    return Card(
      margin: EdgeInsets.zero,
      color: const Color(0xFFFFFBEB),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.location_off_rounded,
                  color: Color(0xFFB45309),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: <Widget>[
                if (needsSettings)
                  TextButton(
                    onPressed: onOpenSettings,
                    child: const Text('Open Settings'),
                  ),
                TextButton(
                  onPressed: onRetryPermission,
                  child: Text(
                    issue == LocationIssue.permissionDenied
                        ? 'Allow Location'
                        : 'Retry',
                  ),
                ),
                TextButton(
                  onPressed: onChooseManually,
                  child: const Text('Choose Manually'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedPgBottomCard extends StatelessWidget {
  const _SelectedPgBottomCard({
    required this.pg,
    required this.onClose,
    required this.onDirections,
    required this.onViewDetails,
  });

  final PgModel pg;
  final VoidCallback onClose;
  final VoidCallback onDirections;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        pg.pgName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 17,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            pg.rent.formattedRange,
                            style: const TextStyle(
                              color: AppTheme.deepBlue,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Chip(
                            label: Text(
                              pg.genderLabel,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            backgroundColor: AppTheme.softTeal,
                            side: BorderSide.none,
                            visualDensity: VisualDensity.compact,
                          ),
                          if (pg.distanceKm != null)
                            Text(
                              '${pg.distanceKm!.toStringAsFixed(1)} km away',
                              style: const TextStyle(
                                color: AppTheme.teal,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    pg.address,
                    style: Theme.of(context).textTheme.bodyMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDirections,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    icon: const Icon(Icons.directions_rounded, size: 18),
                    label: const Text('Directions'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: onViewDetails,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: const Text('View Details'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
