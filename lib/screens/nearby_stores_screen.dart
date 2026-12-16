import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/nearby_place.dart';
import '../services/location_service.dart';
import '../services/nearby_places_service.dart';
import '../utils/app_colors.dart';
import '../widgets/design_widgets.dart';

/// Actual GPS-based map and nearest registered grocery/wholesale outlets.
/// OSM data describes retail stores; it does not certify suppliers.
class NearbyStoresScreen extends StatefulWidget {
  final int lowStockCount;
  const NearbyStoresScreen({super.key, required this.lowStockCount});

  @override
  State<NearbyStoresScreen> createState() => _NearbyStoresScreenState();
}

class _NearbyStoresScreenState extends State<NearbyStoresScreen> {
  final _location = LocationService();
  final _places = NearbyPlacesService();
  final MapController _map = MapController();
  Position? _position;
  List<NearbyPlace> _nearby = [];
  NearbyPlace? _selected;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _places.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<void> _findPlaces() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final position = _position ?? await _location.currentPosition();
      if (!mounted) return;
      setState(() => _position = position);
      final places = await _places.find(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() {
        _nearby = places;
        _selected = places.isNotEmpty ? places.first : null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted)
          _map.move(LatLng(position.latitude, position.longitude), 13.6);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Turns a failure into one short, user-facing sentence. Raw payload text and
  /// parser messages are logged instead of being shown on screen.
  String _errorText(Object error) {
    if (error is NearbyPlacesException) {
      debugPrint('Nearby places failed: ${error.detail ?? 'no detail'}');
      return error.message;
    }
    if (error is FormatException) {
      debugPrint('Nearby places returned unreadable data: $error');
      return 'The live store service sent an unreadable reply. Tap Try again.';
    }
    return error.toString().replaceFirst('Bad state: ', '');
  }

  Future<void> _refreshLocation() async {
    setState(() {
      _position = null;
      _nearby = [];
      _selected = null;
    });
    await _findPlaces();
  }

  void _selectPlace(NearbyPlace place) {
    setState(() => _selected = place);
    _map.move(LatLng(place.latitude, place.longitude), 15);
  }

  Future<void> _directions(NearbyPlace place) async {
    final url = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${place.latitude},${place.longitude}',
    });
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw StateError('No maps application or browser found.');
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Cannot open directions: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            children: [
              const PageIntro(
                eyebrow: 'LOCATION-AWARE INVENTORY',
                title: 'Nearby restock',
                subtitle: 'Find real nearby shops when your shelves run low.',
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF143E30), Color(0xFF237C58)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.lowStockCount} products need restocking',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Search within a 5 km radius of your GPS location.',
                            style: TextStyle(
                              color: Color(0xFFE1F0E8),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_position == null) ...[
                Panel(
                  child: Column(
                    children: [
                      const ToneIcon(
                        icon: Icons.map_rounded,
                        color: AppColors.primary,
                        size: 72,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Find stores around you',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Allow location access to view nearby supermarkets, grocery stores and wholesalers on a live map.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.grey,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : _findPlaces,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded),
                          label: Text(
                            _busy
                                ? 'Getting GPS position...'
                                : 'Use my current location',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Your coordinates are sent to Overpass when you search.',
                        style: TextStyle(fontSize: 10, color: AppColors.grey),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    const Icon(
                      Icons.gps_fixed_rounded,
                      color: AppColors.primary,
                      size: 16,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'GPS: ${_position!.latitude.toStringAsFixed(5)}, ${_position!.longitude.toStringAsFixed(5)}',
                        style: const TextStyle(
                          color: AppColors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _refreshLocation,
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: SizedBox(
                    height: 285,
                    child: Stack(
                      children: [
                        FlutterMap(
                          mapController: _map,
                          options: MapOptions(
                            initialCenter: LatLng(
                              _position!.latitude,
                              _position!.longitude,
                            ),
                            initialZoom: 13.6,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.group22.smartstock',
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: LatLng(
                                    _position!.latitude,
                                    _position!.longitude,
                                  ),
                                  width: 52,
                                  height: 52,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.primary,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 4,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.primary.withOpacity(
                                            .3,
                                          ),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.person_pin_circle_rounded,
                                      color: Colors.white,
                                      size: 27,
                                    ),
                                  ),
                                ),
                                ..._nearby.map(
                                  (place) => Marker(
                                    point: LatLng(
                                      place.latitude,
                                      place.longitude,
                                    ),
                                    width: 44,
                                    height: 49,
                                    child: GestureDetector(
                                      onTap: () => _selectPlace(place),
                                      child: Icon(
                                        Icons.location_on_rounded,
                                        size: _selected?.id == place.id
                                            ? 43
                                            : 35,
                                        color: _selected?.id == place.id
                                            ? AppColors.orange
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const RichAttributionWidget(
                              attributions: [
                                TextSourceAttribution(
                                  'OpenStreetMap contributors',
                                ),
                              ],
                            ),
                          ],
                        ),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            elevation: 2,
                            child: IconButton(
                              tooltip: 'Back to my location',
                              onPressed: () => _map.move(
                                LatLng(
                                  _position!.latitude,
                                  _position!.longitude,
                                ),
                                13.6,
                              ),
                              icon: const Icon(
                                Icons.my_location_rounded,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        if (_busy)
                          const Positioned.fill(
                            child: ColoredBox(
                              color: Color(0x55FFFFFF),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Nearby places',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${_nearby.length} found',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.grey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_nearby.isEmpty && !_busy && _error == null)
                  const Panel(
                    child: Text(
                      'No named shops were found within 5 km in OpenStreetMap. Try another area.',
                      style: TextStyle(color: AppColors.grey),
                    ),
                  ),
                if (_nearby.isNotEmpty)
                  SizedBox(
                    height: 177,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _nearby.length,
                      separatorBuilder: (_, index) => const SizedBox(width: 10),
                      itemBuilder: (_, index) {
                        final place = _nearby[index];
                        final active = place.id == _selected?.id;
                        return SizedBox(
                          width: 252,
                          child: InkWell(
                            onTap: () => _selectPlace(place),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: active
                                      ? AppColors.primary
                                      : const Color(0xFFE7ECE8),
                                  width: active ? 1.5 : 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const ToneIcon(
                                        icon: Icons.storefront_rounded,
                                        color: AppColors.primary,
                                        size: 35,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          place.distanceText,
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (index == 0)
                                        const Icon(
                                          Icons.stars_rounded,
                                          color: AppColors.orange,
                                          size: 18,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    place.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    place.type,
                                    style: const TextStyle(
                                      color: AppColors.grey,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const Spacer(),
                                  SizedBox(
                                    height: 33,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _directions(place),
                                      icon: const Icon(
                                        Icons.directions_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Directions'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3ED),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        children: [
                          TextButton(
                            onPressed: _findPlaces,
                            child: const Text('Try again'),
                          ),
                          TextButton(
                            onPressed: _location.openSettings,
                            child: const Text('App settings'),
                          ),
                          TextButton(
                            onPressed: _location.openLocationSettings,
                            child: const Text('GPS settings'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'Map and places © OpenStreetMap contributors. Results show mapped stores, not verified suppliers. Live maps and place search require internet.',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.grey,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
