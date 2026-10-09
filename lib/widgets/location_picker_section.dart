import 'package:flutter/material.dart';
import 'package:location/location.dart';
import 'package:provider/provider.dart';
import '../api/api_client.dart';
import '../models/building.dart';
import '../services/building_service.dart';
import '../services/location_service.dart';
import '../utils/app_colors.dart';
import '../utils/widgets.dart';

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

  List<Building>? _buildings;
  Building? _selectedBuilding;
  double? _latitude;
  double? _longitude;
  double? _accuracy;
  String _locationSource = '';
  bool _isLoadingGps = false;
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

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoadingGps = true;
    });

    try {
      final locationData = await _locationService.getCurrentLocation();
      if (locationData != null && locationData.latitude != null) {
        setState(() {
          _latitude = locationData.latitude;
          _longitude = locationData.longitude;
          _accuracy = locationData.accuracy;
          _locationSource = 'gps';
        });
        _notifyChange();
        if (mounted) {
          AppSnackBar.success(context, 'Lokasi berhasil ditangkap');
        }
      } else {
        if (mounted) {
          AppSnackBar.error(context, 'Lokasi tidak tersedia');
        }
      }
    } catch (e) {
      if (mounted) {
        _showLocationPermissionDialog();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingGps = false;
        });
      }
    }
  }

  void _showLocationPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Izin Lokasi'),
        content: const Text(
          'Aplikasi perlu izin akses lokasi. Izinkan di pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _getCurrentLocation();
            },
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  void _onBuildingChanged(Building? building) {
    setState(() {
      _selectedBuilding = building;
      if (building != null) {
        _latitude = building.latitude;
        _longitude = building.longitude;
        _locationSource = 'building';
        _accuracy = null;
      }
    });
    _notifyChange();
  }

  void _clearBuilding() {
    setState(() {
      _selectedBuilding = null;
      if (_locationSource == 'building') {
        _latitude = null;
        _longitude = null;
        _locationSource = '';
      }
    });
    _notifyChange();
  }

  void _notifyChange() {
    final detail = _detailController.text.trim();
    String? locationName;

    if (_selectedBuilding != null) {
      locationName = detail.isNotEmpty
          ? '${_selectedBuilding!.name}, $detail'
          : _selectedBuilding!.name;
    } else if (detail.isNotEmpty) {
      locationName = detail;
    }

    widget.onLocationChanged(
      _latitude,
      _longitude,
      locationName,
      _selectedBuilding?.id,
    );
  }

  String? validateLocation() {
    if (_latitude == null || _longitude == null || _latitude == 0 && _longitude == 0) {
      return 'Lokasi wajib dipilih. Gunakan GPS atau pilih gedung.';
    }
    if (_selectedBuilding == null && _detailController.text.trim().isEmpty) {
      return 'Detail lokasi wajib diisi jika tidak memilih gedung.';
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
        OutlinedButton.icon(
          onPressed: _isLoadingGps ? null : _getCurrentLocation,
          icon: _isLoadingGps
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
          label: Text(_isLoadingGps ? 'Mengambil lokasi...' : 'Lokasi Saat Ini'),
        ),
        if (_locationSource == 'gps' && _latitude != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'GPS: ${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (_accuracy != null)
                        Text(
                          'Akurasi: ${_accuracy!.toStringAsFixed(0)} meter',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade700,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Pilih Gedung (opsional)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            if (_isLoadingBuildings)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            if (_buildingError != null && !_isLoadingBuildings)
              TextButton.icon(
                onPressed: _loadBuildings,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Coba Lagi'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_buildingError != null)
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
              ],
            ),
          )
        else if (_buildings != null) ...[
          DropdownButtonFormField<Building>(
            value: _selectedBuilding,
            decoration: const InputDecoration(
              hintText: 'Pilih gedung...',
              prefixIcon: Icon(Icons.apartment),
            ),
            items: _buildings!.map((building) {
              return DropdownMenuItem(
                value: building,
                child: Text('${building.name} (${building.code})'),
              );
            }).toList(),
            onChanged: _onBuildingChanged,
          ),
          if (_selectedBuilding != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.blue, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedBuilding!.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        Text(
                          '${_selectedBuilding!.latitude.toStringAsFixed(6)}, ${_selectedBuilding!.longitude.toStringAsFixed(6)}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: _clearBuilding,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 16),
        TextFormField(
          controller: _detailController,
          decoration: const InputDecoration(
            labelText: 'Detail Lokasi',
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
      ],
    );
  }
}
