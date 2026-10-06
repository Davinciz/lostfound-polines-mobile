import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../models/lost_report.dart';
import '../../models/found_report.dart';
import '../../services/location_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../auth/auth_provider.dart';

class CreateReportBase extends StatefulWidget {
  final String type; // 'lost' or 'found'
  final VoidCallback? onSuccess;

  const CreateReportBase({
    super.key,
    required this.type,
    this.onSuccess,
  });

  @override
  State<CreateReportBase> createState() => _CreateReportBaseState();
}

class _CreateReportBaseState extends State<CreateReportBase> {
  final ApiClient _apiClient = ApiClient();
  final LocationService _locationService = LocationService();

  bool _isLoading = false;
  String? _error;
  double? _latitude;
  double? _longitude;
  String? _locationName;
  List<String> _photoUrls = [];

  bool get isLost => widget.type == 'lost';

  @override
  void dispose() {
    _locationService.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final locationData = await _locationService.getCurrentLocation();
      if (locationData != null && locationData.latitude != null) {
        setState(() {
          _latitude = locationData.latitude;
          _longitude = locationData.longitude;
          _locationName = 'Lokasi saat ini';
        });
        AppSnackBar.success(context, 'Lokasi berhasil ditangkap');
      } else {
        setState(() {
          _locationName = 'Lokasi tidak tersedia';
        });
        AppSnackBar.info(context, 'Lokasi tidak tersedia, silakan pilih manual');
      }
    } catch (e) {
      setState(() {
        _locationName = 'Lokasi tidak tersedia';
      });
      _showLocationPermissionDialog();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showLocationPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Izin Lokasi'),
          content: const Text(
            'Aplikasi perlu izin untuk mengakses lokasi Anda. '
            'Izinkan di pengaturan aplikasi untuk melanjutkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _submitReport({
    required String title,
    required String description,
    required String category,
    required DateTime date,
    required List<String> photoUrls,
    double? latitude,
    double? longitude,
    String? locationName,
  }) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      if (isLost) {
        final report = LostReport(
          reporterId: '', // Server will set from auth token
          title: title,
          description: description,
          category: category,
          lostDate: date,
          latitude: latitude ?? 0,
          longitude: longitude ?? 0,
          locationName: locationName,
          photoUrls: photoUrls,
          status: ReportStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await _apiClient.createLostReport(report);
      } else {
        final report = FoundReport(
          reporterId: '', // Server will set from auth token
          title: title,
          description: description,
          category: category,
          foundDate: date,
          latitude: latitude ?? 0,
          longitude: longitude ?? 0,
          locationName: locationName,
          photoUrls: photoUrls,
          status: FoundStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await _apiClient.createFoundReport(report);
      }

      if (mounted) {
        AppSnackBar.success(context, 'Laporan berhasil dikirim!');
        if (widget.onSuccess != null) {
          widget.onSuccess!();
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, 'Gagal mengirim laporan: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Subclasses implement the actual form UI
    return Scaffold(
      appBar: AppBar(
        title: Text(isLost ? 'Lapor Barang Hilang' : 'Lapor Barang Ditemukan'),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.location_on,
                    size: 64,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isLost
                        ? 'Masukkan lokasi untuk laporan hilang'
                        : 'Masukkan lokasi untuk laporan ditemukan',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    onPressed: _getLocation,
                    icon: const Icon(Icons.my_location),
                    label: const Text('Ambil Lokasi Saat Ini'),
                  ),
                ],
              ),
            ),
    );
  }
}
