import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../api/api_client.dart';
import '../../models/lost_report.dart' as lr;
import '../../services/upload_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../utils/photo_picker_helper.dart';
import '../../widgets/location_picker_section.dart';

class LostReportFormScreen extends StatefulWidget {
  const LostReportFormScreen({super.key});

  @override
  State<LostReportFormScreen> createState() => _LostReportFormScreenState();
}

class _LostReportFormScreenState extends State<LostReportFormScreen> {
  final ApiClient _apiClient = ApiClient();
  late final UploadService _uploadService;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationPickerKey = GlobalKey<LocationPickerSectionState>();

  String _selectedCategory = 'lainnya';
  DateTime _lostDate = DateTime.now();
  List<File> _photos = [];
  double? _latitude;
  double? _longitude;
  String? _locationName;
  String? _buildingId;
  bool _isLoading = false;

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

  void _onLocationChanged(double? lat, double? lng, String? locName, String? bldgId) {
    setState(() {
      _latitude = lat;
      _longitude = lng;
      _locationName = locName;
      _buildingId = bldgId;
    });
  }

  Future<void> _submit() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    final locationError = _locationPickerKey.currentState?.validateLocation();
    if (locationError != null) {
      AppSnackBar.error(context, locationError);
      return;
    }

    if (_photos.isEmpty) {
      AppSnackBar.error(context, 'Minimal 1 foto wajib dilampirkan');
      return;
    }

    setState(() => _isLoading = true);
    List<String> uploadedPaths = [];

    try {
      AppSnackBar.info(context, 'Mengupload foto...');
      final results = await _uploadService.uploadPhotosWithPaths(_photos);
      uploadedPaths = results.map((r) => r.path).toList();
      final uploadedUrls = results.map((r) => r.url).toList();

      final report = lr.LostReport(
        reporterId: '',
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        lostDate: _lostDate,
        latitude: _latitude!,
        longitude: _longitude!,
        locationName: _locationName,
        buildingId: _buildingId,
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
      if (uploadedPaths.isNotEmpty) {
        await _uploadService.rollbackPhotos(uploadedPaths);
      }
      if (mounted) {
        AppSnackBar.error(context, 'Gagal mengirim laporan');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
            LocationPickerSection(
              key: _locationPickerKey,
              reportType: 'lost',
              onLocationChanged: _onLocationChanged,
            ),
            const SizedBox(height: 24),
            Text(
              'Foto (${_photos.length} / 3)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            if (_photos.isEmpty)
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
