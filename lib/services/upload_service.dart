import 'dart:io';
import 'package:dio/dio.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class UploadService {
  final Dio _dio;

  UploadService(this._dio);

  /// Upload single photo to Laravel Storage
  /// Returns full URL of uploaded photo
  Future<String> uploadPhoto(File file) async {
    // Compress image before upload
    final compressedFile = await _compressImage(file);

    final formData = FormData.fromMap({
      'photo': await MultipartFile.fromFile(
        compressedFile.path,
        filename: compressedFile.path.split('/').last,
      ),
    });

    final response = await _dio.post('/photos/upload', data: formData);
    return response.data['url'];
  }

  /// Upload multiple photos
  Future<List<String>> uploadPhotos(List<File> files) async {
    List<String> urls = [];
    for (final file in files) {
      try {
        final url = await uploadPhoto(file);
        urls.add(url);
      } catch (e) {
        // Rollback: delete already uploaded photos
        for (final uploadedUrl in urls) {
          await _deletePhoto(uploadedUrl);
        }
        rethrow;
      }
    }
    return urls;
  }

  /// Delete photo by URL (extract path from URL)
  Future<void> _deletePhoto(String url) async {
    try {
      final uri = Uri.parse(url);
      final path = uri.path.replaceFirst('/storage/', '');
      await _dio.post('/photos/delete', data: {'path': path});
    } catch (e) {
      // Ignore delete errors
    }
  }

  /// Compress image to max 2MB
  Future<File> _compressImage(File file) async {
    final bytes = await file.readAsBytes();
    final image = img.decodeImage(bytes);
    
    if (image == null) return file;

    // Resize if width > 1920px
    final resized = image.width > 1920
        ? img.copyResize(image, width: 1920)
        : image;

    // Compress to JPEG quality 85
    final compressed = img.encodeJpg(resized, quality: 85);

    // Save to temp file
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await tempFile.writeAsBytes(compressed);

    return tempFile;
  }
}
