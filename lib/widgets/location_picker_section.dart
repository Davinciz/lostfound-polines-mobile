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
import '../utils/api_error.dart';
import 'figcraft_components.dart';

class LocationPickerSection extends StatefulWidget {
  final String reportType;
  final Function(double?, double?, String?, String?) onLocationChanged;
  @visibleForTesting
  final List<Building>? initialBuildings;

  const LocationPickerSection({
    super.key,
    required this.reportType,
    required this.onLocationChanged,
    this.initialBuildings,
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
  String? _buildingError;
  bool _isLocating = false;

  bool get isLost => widget.reportType == 'lost';

  @override
  void initState() {
    super.initState();
    if (widget.initialBuildings != null) {
      _buildings = widget.initialBuildings;
      _updateSuggestions();
    } else {
      _loadBuildings();
    }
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
      _buildingError = null;
    });

    try {
      final apiClient = context.read<ApiClient>();
      final service = BuildingService(apiClient.dio);
      final buildings = await service.getBuildings();
      if (!mounted) return;
      setState(() {
        _buildings = buildings;
        _updateSuggestions();
        if (_selectedBuilding != null &&
            !_suggestions.any((s) => s.building.id == _selectedBuilding!.id)) {
          _selectedBuilding = null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _buildingError = 'Gagal memuat gedung: ${apiErrorMessage(e)}';
      });
    }
  }

  Future<void> _moveToCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    try {
      final locationData = await _locationService.getCurrentLocation();
      if (!mounted) return;
      if (locationData != null &&
          locationData.latitude != null &&
          locationData.longitude != null) {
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
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng latlng) {
    setState(() {
      _pinLatitude = latlng.latitude;
      _pinLongitude = latlng.longitude;
      _selectedBuilding = null;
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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final sectionDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isLost ? 'Lokasi Kehilangan' : 'Lokasi Penemuan',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Text(
          isLost
              ? 'Di mana barang ini hilang?'
              : 'Di mana barang ini ditemukan?',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.of(context).textSecondary),
        ),
        const SizedBox(height: 16),
        Container(
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.of(context).border),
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
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                            child: Icon(
                              Icons.apartment,
                              color: AppColors.of(context).primary,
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
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey('pin-$_pinLatitude-$_pinLongitude'),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: disableAnimations
                                ? Duration.zero
                                : const Duration(milliseconds: 280),
                            curve: Curves.easeOutBack,
                            builder: (_, value, child) => Transform.translate(
                              offset: Offset(0, -18 * (1 - value)),
                              child: Transform.scale(
                                scale: 0.6 + 0.4 * value,
                                child: child,
                              ),
                            ),
                            child: Icon(
                              Icons.location_on,
                              color: AppColors.of(context).danger,
                              size: 40,
                            ),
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
                  onPressed: _isLocating ? null : _moveToCurrentLocation,
                  backgroundColor: AppColors.of(context).surface,
                  child: Icon(
                    _isLocating ? Icons.hourglass_top : Icons.my_location,
                    color: AppColors.of(context).primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSize(
          alignment: Alignment.topLeft,
          duration: sectionDuration,
          curve: Curves.easeOutCubic,
          child: _pinLatitude != null && _pinLongitude != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_suggestions.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).neutralSoft,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.of(context).border,
                          ),
                        ),
                        child: Text(
                          'Tidak ada gedung dalam 75 m',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.of(context).textSecondary,
                          ),
                        ),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gedung terdekat:',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: AppColors.of(context).textSecondary,
                                ),
                          ),
                          const SizedBox(height: 8),
                          ..._suggestions.asMap().entries.map((entry) {
                            final suggestion = entry.value;
                            final isSelected =
                                _selectedBuilding?.id == suggestion.building.id;
                            return Reveal(
                              key: ValueKey(suggestion.building.id),
                              delay: Duration(milliseconds: entry.key * 45),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: InkWell(
                                  onTap: () => _onSuggestionTap(suggestion),
                                  child: AnimatedContainer(
                                    duration: disableAnimations
                                        ? Duration.zero
                                        : const Duration(milliseconds: 180),
                                    curve: Curves.easeOutCubic,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.of(context).primarySoft
                                          : AppColors.of(context).surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.of(context).primary
                                            : AppColors.of(context).border,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isSelected
                                              ? Icons.check_circle
                                              : Icons.location_on_outlined,
                                          color: isSelected
                                              ? AppColors.of(context).primary
                                              : AppColors.of(context)
                                                    .textSecondary,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${suggestion.building.name} · ${suggestion.distance.toStringAsFixed(0)} m',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: isSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                            ),
                                          ),
                                        ),
                                        if (isSelected)
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close,
                                              size: 18,
                                            ),
                                            onPressed: _clearSelectedBuilding,
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    const SizedBox(height: 16),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        TextFormField(
          controller: _detailController,
          decoration: const InputDecoration(
            labelText: 'Detail Lokasi (opsional)',
            hintText: 'Contoh: Lantai 2, Ruang 201',
            prefixIcon: Icon(Icons.info_outline),
          ),
          onChanged: (_) => _notifyChange(),
        ),
        AnimatedSize(
          alignment: Alignment.topLeft,
          duration: sectionDuration,
          curve: Curves.easeOutCubic,
          child: validationError != null
              ? Reveal(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).dangerSoft,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.of(context).danger,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: AppColors.of(context).danger,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                validationError,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.of(context).danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        AnimatedSize(
          alignment: Alignment.topLeft,
          duration: sectionDuration,
          curve: Curves.easeOutCubic,
          child: _buildingError != null
              ? Reveal(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).warningSoft,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.of(context).warning,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning,
                              color: AppColors.of(context).warning,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _buildingError!,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            TextButton(
                              onPressed: _loadBuildings,
                              child: const Text(
                                'Coba Lagi',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
