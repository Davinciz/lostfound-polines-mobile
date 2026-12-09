import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
  late final ApiClient _apiClient;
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
  bool _isPicking = false;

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
    _apiClient = context.read<ApiClient>();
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
    if (_remainingSlots <= 0 || _isPicking) return;
    setState(() => _isPicking = true);
    try {
      final photo = await _cameraService.pickFromCamera();
      if (!mounted) {
        return;
      }
      if (photo != null) _addPhotos([photo]);
    } catch (_) {
      if (mounted) {
        AppSnackBar.error(context, 'Gagal membuka kamera. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_remainingSlots <= 0 || _isPicking) return;
    setState(() => _isPicking = true);
    try {
      final photos = await _cameraService.pickFromGallery(
        maxPhotos: _remainingSlots,
      );
      if (!mounted) {
        return;
      }
      _addPhotos(photos);
    } catch (_) {
      if (mounted) {
        AppSnackBar.error(context, 'Gagal membuka galeri. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (!mounted) return;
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
    if (!mounted) return;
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

    if (_latitude == null || _longitude == null) {
      AppSnackBar.error(context, 'Tentukan lokasi di peta');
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
        await _apiClient.createLostReport(
          lr.LostReport(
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
          ),
        );
      } else {
        await _apiClient.createFoundReport(
          fr.FoundReport(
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
          ),
        );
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Nama barang wajib diisi'
                    : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Kategori *'),
                items: _categories
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(AppColors.categoryLabels[c] ?? c),
                      ),
                    )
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
                validator: (v) => (v?.trim().isEmpty ?? true)
                    ? 'Deskripsi wajib diisi'
                    : null,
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
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            border: Border(
              top: BorderSide(color: AppColors.of(context).border),
            ),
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
        color: AppColors.of(context).neutralSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: _isLost ? Alignment.centerLeft : Alignment.centerRight,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.of(context).primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              _toggleOption('Hilang', true),
              _toggleOption('Ditemukan', false),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toggleOption(String label, bool isLost) {
    final selected = _isLost == isLost;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (selected) return;
            setState(() {
              _isLost = isLost;
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected
                    ? AppColors.of(context).onPrimary
                    : AppColors.of(context).textSecondary,
              ),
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
                onPressed: _remainingSlots > 0 && !_isPicking
                    ? _pickFromCamera
                    : null,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: const Text('Kamera'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _remainingSlots > 0 && !_isPicking
                    ? _pickFromGallery
                    : null,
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
    final photo = index < _photos.length ? _photos[index] : null;
    return SizedBox.square(
      dimension: 72,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            for (final child in previous)
              ExcludeSemantics(child: IgnorePointer(child: child)),
            ?current,
          ],
        ),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: animation.drive(
            Tween(
              begin: 0.85,
              end: 1.0,
            ).chain(CurveTween(curve: Curves.easeOutBack)),
          ),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: photo == null
            ? KeyedSubtree(
                key: const ValueKey('empty'),
                child: _emptyPhotoSlot(),
              )
            : Stack(
                key: ValueKey(photo.path),
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      photo,
                      width: 72,
                      height: 72,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton(
                      tooltip: 'Hapus foto ${index + 1}',
                      onPressed: () => setState(() {
                        _photos.removeAt(index);
                      }),
                      icon: const Icon(Icons.close, size: 14),
                      style: IconButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(24, 24),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: AppColors.of(context).primary,
                        foregroundColor: AppColors.of(context).onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _emptyPhotoSlot() {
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
        painter: _DashedBorderPainter(color: AppColors.of(context).border),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.of(context).primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.add, color: AppColors.of(context).primary),
        ),
      ),
    );
  }

  Widget _buildDateField(BuildContext context) {
    final label = _isLost ? 'Tanggal Hilang *' : 'Tanggal & Jam Ditemukan *';
    final dateStr = '${_date.day} ${_monthName(_date.month)} ${_date.year}';
    final timeStr = TimeOfDay.fromDateTime(_date).format(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    final timeButton = _isLost
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(left: 12),
            child: OutlinedButton.icon(
              onPressed: _selectTime,
              icon: const Icon(Icons.access_time, size: 18),
              label: Text(timeStr),
            ),
          );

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
            if (duration == Duration.zero)
              timeButton
            else
              AnimatedSize(
                duration: duration,
                alignment: Alignment.centerRight,
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: duration,
                  reverseDuration: Duration.zero,
                  child: timeButton,
                ),
              ),
          ],
        ),
      ],
    );
  }

  String _monthName(int month) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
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
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
