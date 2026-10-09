import 'dart:io';
import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/lost_report.dart' as lr;
import '../../services/location_service.dart';
import '../../services/upload_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../utils/photo_picker_helper.dart';
import '../laporan/create_report_base.dart';

class LostReportFormScreen extends StatefulWidget {
  const LostReportFormScreen({super.key});

  @override
  State<LostReportFormScreen> createState() => _LostReportFormScreenState();
}

class _LostReportFormScreenState extends State<LostReportFormScreen> {
  final ApiClient _apiClient = ApiClient();
  final LocationService _locationService = LocationService();
  late final UploadService _uploadService;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _selectedCategory = 'lainnya';
  DateTime _lostDate = DateTime.now();
  List<File> _photos = [];
  List<String> _photoUrls = [];
  double? _latitude;
  double? _longitude;
  String? _locationName;
  bool _isLoading = false;
  bool _hasLocation = false;

  final List<String> _categories = [
    'buku',
    'elektronik',
    'jaket_kemeja',
    'dompet',
    'aksesoris',
    'alat_tulis',
    'lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _uploadService = UploadService(_apiClient.dio);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationService.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    final remainingSlots = 3 - _photos.length;
    if (remainingSlots <= 0) return;

    final pickedPhotos = await PhotoPickerHelper.showPickerBottomSheet(
      context: context,
      remainingSlots: remainingSlots,
    );

    if (pickedPhotos.isNotEmpty) {
      setState(() {
        _photos.addAll(pickedPhotos);
        _photoUrls = _photos.map((f) => f.path).toList();
      });
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _lostDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _lostDate = picked;
      });
    }
  }

  Future<void> _getLocation() async {
    try {
      final locationData = await _locationService.getCurrentLocation();
      if (locationData != null && locationData.latitude != null) {
        setState(() {
          _latitude = locationData.latitude;
          _longitude = locationData.longitude;
          _locationName = 'Lokasi saat ini';
          _hasLocation = true;
        });
        AppSnackBar.success(context, 'Lokasi berhasil ditangkap');
      } else {
        AppSnackBar.info(context, 'Lokasi tidak tersedia');
      }
    } catch (e) {
      _showLocationPermissionDialog();
    }
  }

  void _showLocationPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Izin Lokasi'),
        content: const Text(
          'Aplikasi perlu izin akses lokasi. Minta izin di pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_photos.isEmpty) {
      AppSnackBar.error(context, 'Minimal 1 foto wajib dilampirkan');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Upload photos to Laravel Storage
      AppSnackBar.info(context, 'Mengupload foto...');
      final uploadedUrls = await _uploadService.uploadPhotos(_photos);

      // Create report with uploaded URLs
      final report = lr.LostReport(
        reporterId: '', // Server will set from auth token
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        lostDate: _lostDate,
        latitude: _latitude ?? 0,
        longitude: _longitude ?? 0,
        locationName: _locationName,
        photoUrls: uploadedUrls,
        status: lr.ReportStatus.pending,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await _apiClient.createLostReport(report);

      if (mounted) {
        AppSnackBar.success(context, 'Laporan hilang berhasil dikirim!');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, 'Gagal: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhotoEmpty = _photoUrls.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Lapor Barang Hilang')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Judul Laporan',
                hintText: 'Contoh: Jaket warna biru hilang',
                prefixIcon: Icon(Icons.title, color: AppColors.primary),
              ),
              validator: (v) =>
                  v?.isEmpty ?? true ? 'Judul wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Deskripsi',
                hintText: 'Deskripsikan barang yang hilang...',
                prefixIcon: Icon(Icons.description, color: AppColors.primary),
              ),
              maxLines: 4,
              validator: (v) =>
                  v?.isEmpty ?? true ? 'Deskripsi wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            Text(
              'Kategori',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((cat) {
                final selected = cat == _selectedCategory;
                return ChoiceChip(
                  label: Text(
                    AppColors.categoryLabels[cat] ?? cat,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.categoryColors[cat],
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.categoryColors[cat]?.withOpacity(0.1),
                  onSelected: (val) {
                    setState(() => _selectedCategory = cat);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            Text(
              'Tanggal Hilang',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _selectDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Text(
                      '${_lostDate.day} ${_getMonth(_lostDate.month)} ${_lostDate.year}',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Lokasi',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _getLocation,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _hasLocation
                      ? AppColors.primary.withOpacity(0.1)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _hasLocation ? AppColors.primary : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      color: _hasLocation ? AppColors.primary : Colors.grey,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _locationName ?? 'Pilih lokasi',
                        style: TextStyle(
                          color: _hasLocation ? AppColors.primary : Colors.grey,
                        ),
                      ),
                    ),
                    if (_hasLocation)
                      const Icon(Icons.check_circle, color: AppColors.returned),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Foto (${ _photos.length } / 3)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            if (isPhotoEmpty)
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.camera_alt, size: 40, color: Colors.grey),
                    const SizedBox(height: 8),
                    Text(
                      'Tap untuk ambil foto',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(_photos.length, (i) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          _photos[i],
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: -4,
                        right: -4,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white, size: 18),
                          onPressed: () {
                            setState(() {
                              _photos.removeAt(i);
                              _photoUrls.removeAt(i);
                            });
                          },
                        ),
                      ),
                    ],
                  );
                }),
              ),
            const SizedBox(height: 16),
            if (_photos.length < 3)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickPhotos,
                      icon: const Icon(Icons.photo_camera),
                      label: const Text('Ambil Foto'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 32),
            LoadingButton(
              text: 'Kirim Laporan',
              onPressed: _submit,
              isLoading: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  String _getMonth(int month) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return months[month - 1];
  }
}
