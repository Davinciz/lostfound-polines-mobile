import 'dart:io';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';

class CameraService {
  final ImagePicker _picker = ImagePicker();

  Future<List<File>> takePhotos({
    required List<CameraDescription> cameras,
    int maxPhotos = 3,
    ResolutionPreset preset = ResolutionPreset.medium,
  }) async {
    final List<File> photos = [];
    final CameraController controller = CameraController(
      cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      ),
      preset,
      enableAudio: false,
    );

    await controller.initialize();
    if (!controller.value.isInitialized) {
      throw Exception('Camera not initialized');
    }

    for (int i = 0; i < maxPhotos; i++) {
      final image = await controller.takePicture();
      photos.add(File(image.path));
    }

    await controller.dispose();
    return photos;
    }

  Future<File?> pickPhotoFromGallery() async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1080,
      imageQuality: 85,
    );
    return photo != null ? File(photo.path) : null;
  }

  Future<List<File>> pickMultipleFromGallery({int maxPhotos = 3}) async {
    final List<File> photos = [];
    for (int i = 0; i < maxPhotos; i++) {
      final photo = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (photo != null) {
        photos.add(File(photo.path));
      }
      if (photos.length >= maxPhotos) break;
    }
    return photos;
  }

  Future<List<File>> pickPhotos({
    bool useCamera = true,
    bool useGallery = true,
    int maxPhotos = 3,
  }) async {
    final List<File> photos = [];

    if (useCamera && Platform.isAndroid) {
      try {
        final cameras = await availableCameras();
        if (cameras.isNotEmpty) {
          final cameraPhotos = await takePhotos(cameras: cameras, maxPhotos: maxPhotos - photos.length);
          photos.addAll(cameraPhotos);
        }
      } catch (e) {
        // Camera not available, fallback to gallery
      }
    }

    if (useGallery && photos.length < maxPhotos) {
      final galleryPhotos = await pickMultipleFromGallery(maxPhotos: maxPhotos - photos.length);
      photos.addAll(galleryPhotos);
    }

    return photos.take(maxPhotos).toList();
  }
}
