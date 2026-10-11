import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../api/api_client.dart';
import '../models/building.dart';
import '../services/building_service.dart';
import '../services/location_service.dart';
import '../utils/app_colors.dart';
import '../utils/widgets.dart';
import '../utils/geo_utils.dart';

class LocationPickerSection extends StatefulWidget {
  final String reportType;
  final Function(double?, double?, String?, String?) onLocationChanged;

  const LocationPickerSection({
    super.key,
    required this.reportType,
    required this.onLocationChanged,
  });

  @override
  State<LocationPickerSection> createState() => LocationPickerSectionState();
}

class LocationPickerSectionState extends State<LocationPickerSection> {
  final LocationService _locationService = LocationService();
  final TextEditingController _detailController = TextEditingController();
  final MapController _mapController = MapController();

  List<Building>? _buildings;
  Building? _selectedBuilding;
  double? _pinLatitude;
  double? _pinLongitude;
  List<BuildingSuggestion> _suggestions = [];
  bool _isLoadingBuildings = false;
  String? _buildingError;

  bool get isLost => widget.reportType == 'lost';

  @override
  void initState() {
    super.initState();
    _loadBuildings();
  }

  @override
  void dispose() {
    _detailController.dispose();
    _locationService.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadBuildings() async {
    setState(() {
      _isLoadingBuildings = true;
      _buildingError = null;
    });

    try {
      final apiClient = context.read<ApiClient>();
      final service = BuildingService(apiClient.dio);
      final buildings = await service.getBuildings();
      setState(() {
        _buildings = buildings;
      });
    } catch (e) {
      setState(() {
        _buildingError = 'Gagal memuat gedung: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isLoadingBuildings = false;
      });
    }
  }

  Future<void> _moveToCurrentLocation() async {
    try {
      final locationData = await _locationService.getCurrentLocation();
      if (locationData != null && locationData.latitude != null) {
        _mapController.move(
          LatLng(locationData.latitude!, locationData.longitude!),
          17,
        );
      } else {
        if (mounted) {
          AppSnackBar.error(context, 'Lokasi tidak tersedia');
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, 'Izin lokasi ditolak atau GPS mati');
      }
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng latlng) {
    setState(() {
      _pinLatitude = latlng.latitude;
      _pinLongitude = latlng.longitude;
      _updateSuggestions();
    });
    _notifyChange();
  }

  void _onBuildingMarkerTap(Building building) {
    setState(() {
      _selectedBuilding = building;
      _pinLatitude = building.latitude;
      _pinLongitude = building.longitude;
      _updateSuggestions();
    });
    _notifyChange();
  }

  void _onSuggestionTap(BuildingSuggestion suggestion) {
    setState(() {
      if (_selectedBuilding?.id == suggestion.building.id) {
        _selectedBuilding = null;
      } else {
        _selectedBuilding = suggestion.building;
      }
    });
    _notifyChange();
  }

  void _clearSelectedBuilding() {
    setState(() {
      _selectedBuilding = null;
    });
    _notifyChange();
  }

  void _updateSuggestions() {
    if (_pinLatitude != null && _pinLongitude != null && _buildings != null) {
      _suggestions = getNearestBuildings(
        _pinLatitude!,
        _pinLongitude!,
        _buildings!,
      );
    } else {
      _suggestions = [];
    }
  }

  void _notifyChange() {
    final detail = _detailController.text.trim();
    final locationName = buildLocationName(_selectedBuilding?.name, detail);

    widget.onLocationChanged(
      _pinLatitude,
      _pinLongitude,
      locationName,
      _selectedBuilding?.id,
    );
  }

  String? validateLocation() {
    if (_pinLatitude == null || _pinLongitude == null) {
      return 'Tentukan lokasi di peta';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final validationError = validateLocation();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isLost ? 'Lokasi Kehilangan' : 'Lokasi Penemuan',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Text(
          isLost ? 'Di mana barang ini hilang?' : 'Di mana barang ini ditemukan?',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(-7.0527, 110.4345),
                  initialZoom: 17,
                  onTap: _onMapTap,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.campuslostfound.mobile',
                  ),
                  if (_buildings != null)
                    MarkerLayer(
                      markers: _buildings!.map((building) {
                        return Marker(
                          point: LatLng(building.latitude, building.longitude),
                          width: 40,
                          height: 40,
                          child: GestureDetector(
                            onTap: () => _onBuildingMarkerTap(building),
                            child: const Icon(
                              Icons.apartment,
                              color: Colors.blue,
                              size: 32,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  if (_pinLatitude != null && _pinLongitude != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(_pinLatitude!, _pinLongitude!),
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.red,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                  RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution(
                        '© OpenStreetMap contributors',
                        onTap: () {},
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: 8,
                right: 8,
                child: FloatingActionButton.small(
                  onPressed: _moveToCurrentLocation,
                  backgroundColor: Colors.white,
                  child: const Icon(Icons.my_location, color: Colors.blue),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_pinLatitude != null && _pinLongitude != null) ...[
          if (_suggestions.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: const Text(
                'Tidak ada gedung dalam 75 m',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gedung terdekat:',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
                const SizedBox(height: 8),
                ..._suggestions.map((suggestion) {
                  final isSelected = _selectedBuilding?.id == suggestion.building.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => _onSuggestionTap(suggestion),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.blue.shade50 : Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? Colors.blue.shade300 : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? Icons.check_circle : Icons.location_on_outlined,
                              color: isSelected ? Colors.blue : Colors.grey,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${suggestion.building.name} · ${suggestion.distance.toStringAsFixed(0)} m',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (isSelected)
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: _clearSelectedBuilding,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          const SizedBox(height: 16),
        ],
        TextFormField(
          controller: _detailController,
          decoration: const InputDecoration(
            labelText: 'Detail Lokasi (opsional)',
            hintText: 'Contoh: Lantai 2, Ruang 201',
            prefixIcon: Icon(Icons.info_outline),
          ),
          onChanged: (_) => _notifyChange(),
        ),
        if (validationError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    validationError,
                    style: const TextStyle(fontSize: 12, color: Colors.red),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_buildingError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning, color: Colors.orange, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(_buildingError!, style: const TextStyle(fontSize: 12))),
                TextButton(
                  onPressed: _loadBuildings,
                  child: const Text('Coba Lagi', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
