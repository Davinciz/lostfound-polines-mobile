import 'dart:io';
import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/found_report.dart' as fr;
import '../../models/lost_report.dart' as lr;
import '../../services/camera_service.dart';
import '../../services/upload_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/widgets.dart';
import '../../widgets/location_picker_section.dart';

/// Form Lapor Barang (Design.md §5.8).
///
/// Satu form untuk Hilang/Ditemukan dengan toggle di atas; dua layar lama
/// (`LostReportFormScreen`, `FoundReportFormScreen`) menjadi pembungkus tipis.
class ReportFormScreen extends StatefulWidget {
  final bool initialIsLost;

  const ReportFormScreen({super.key, this.initialIsLost = true});

  @override
  State<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends State<ReportFormScreen> {
  final ApiClient _apiClient = ApiClient();
  late final UploadService _uploadService;
  final CameraService _cameraService = CameraService();

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationPickerKey = GlobalKey<LocationPickerSectionState>();

  late bool _isLost = widget.initialIsLost;
  String _category = 'lainnya';
  DateTime _date = DateTime.now();
  final List<File> _photos = [];
  double? _latitude;
  double? _longitude;
  String? _locationName;
  String? _buildingId;
  bool _isLoading = false;

  static const List<String> _categories = [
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

  int get _remainingSlots => 3 - _photos.length;

  void _addPhotos(List<File> picked) {
    if (picked.isEmpty) return;
    setState(() => _photos.addAll(picked.take(_remainingSlots)));
  }

  Future<void> _pickFromCamera() async {
    if (_remainingSlots <= 0) return;
    final photo = await _cameraService.pickFromCamera();
    if (photo != null) _addPhotos([photo]);
  }

  Future<void> _pickFromGallery() async {
    if (_remainingSlots <= 0) return;
    final photos = await _cameraService.pickFromGallery(
      maxPhotos: _remainingSlots,
    );
    _addPhotos(photos);
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(
        _date.year,
        _date.month,
        _date.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _onLocationChanged(
    double? lat,
    double? lng,
    String? locName,
    String? bldgId,
  ) {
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

      if (_isLost) {
        await _apiClient.createLostReport(lr.LostReport(
          reporterId: '',
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          category: _category,
          lostDate: _date,
          latitude: _latitude!,
          longitude: _longitude!,
          locationName: _locationName,
          buildingId: _buildingId,
          photoUrls: uploadedUrls,
          status: lr.ReportStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ));
      } else {
        await _apiClient.createFoundReport(fr.FoundReport(
          reporterId: '',
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim(),
          category: _category,
          foundDate: _date,
          latitude: _latitude!,
          longitude: _longitude!,
          locationName: _locationName,
          buildingId: _buildingId,
          photoUrls: uploadedUrls,
          status: fr.FoundStatus.pending,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ));
      }

      if (mounted) {
        AppSnackBar.success(
          context,
          _isLost
              ? 'Laporan hilang berhasil dikirim!'
              : 'Laporan ditemukan berhasil dikirim!',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (uploadedPaths.isNotEmpty) {
        await _uploadService.rollbackPhotos(uploadedPaths);
      }
      if (mounted) AppSnackBar.error(context, 'Gagal mengirim laporan');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lapor Barang')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _buildTypeToggle(),
            const SizedBox(height: 24),
            _buildPhotoSection(context),
            const SizedBox(height: 24),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Nama Barang *',
                hintText: 'Contoh: Jaket biru',
              ),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Nama barang wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Kategori *'),
              items: _categories
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(AppColors.categoryLabels[c] ?? c),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? 'lainnya'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Deskripsi *',
                hintText: 'Deskripsikan barang secara detail...',
                alignLabelWithHint: true,
              ),
              maxLines: 4,
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Deskripsi wajib diisi' : null,
            ),
            const SizedBox(height: 16),
            _buildDateField(context),
            const SizedBox(height: 24),
            LocationPickerSection(
              key: _locationPickerKey,
              reportType: _isLost ? 'lost' : 'found',
              onLocationChanged: _onLocationChanged,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: const Border(top: BorderSide(color: AppColors.border)),
          ),
          child: LoadingButton(
            text: 'Kirim Laporan',
            onPressed: _submit,
            isLoading: _isLoading,
          ),
        ),
      ),
    );
  }

  Widget _buildTypeToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.neutralSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          _toggleOption('Hilang', true),
          _toggleOption('Ditemukan', false),
        ],
      ),
    );
  }

  Widget _toggleOption(String label, bool isLost) {
    final selected = _isLost == isLost;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (_isLost == isLost) return;
          setState(() => _isLost = isLost);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.neutralSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.onPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Foto Barang *', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              _photoSlot(i),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Foto dikompres otomatis',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _remainingSlots > 0 ? _pickFromCamera : null,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Kamera'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _remainingSlots > 0 ? _pickFromGallery : null,
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Galeri'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _photoSlot(int index) {
    if (index < _photos.length) {
      return SizedBox(
        width: 72,
        height: 72,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                _photos[index],
                width: 72,
                height: 72,
                fit: BoxFit.cover,
              ),
            ),
            Positioned(
              top: -8,
              right: -8,
              child: GestureDetector(
                onTap: () => setState(() => _photos.removeAt(index)),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close,
                    size: 14,
                    color: AppColors.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Ambil dari kamera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFromCamera();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Pilih dari galeri'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickFromGallery();
                },
              ),
            ],
          ),
        ),
      ),
      child: CustomPaint(
        painter: _DashedBorderPainter(color: AppColors.border),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.add, color: AppColors.primary),
        ),
      ),
    );
  }

  Widget _buildDateField(BuildContext context) {
    final label = _isLost ? 'Tanggal Hilang *' : 'Tanggal & Jam Ditemukan *';
    final dateStr =
        '${_date.day} ${_monthName(_date.month)} ${_date.year}';
    final timeStr = TimeOfDay.fromDateTime(_date).format(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _selectDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(dateStr, overflow: TextOverflow.ellipsis),
              ),
            ),
            if (!_isLost) ...[
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _selectTime,
                icon: const Icon(Icons.access_time, size: 18),
                label: Text(timeStr),
              ),
            ],
          ],
        ),
      ],
    );
  }

  String _monthName(int month) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return months[month - 1];
  }
}

/// Garis putus-putus untuk kotak foto kosong (Design.md §5.8).
class _DashedBorderPainter extends CustomPainter {
  final Color color;

  const _DashedBorderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    final path = Path()..addRRect(rrect);

    const dash = 5.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(
          metric.extractPath(distance, distance + dash),
          paint,
        );
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
