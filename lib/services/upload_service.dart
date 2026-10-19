import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

class PhotoUploadResult {
  final String url;
  final String path;

  PhotoUploadResult({required this.url, required this.path});
}

class UploadService {
  final Dio _dio;

  UploadService(this._dio);

  Future<PhotoUploadResult> uploadPhoto(File file) async {
    final compressedFile = await _compressImage(file);

    final formData = FormData.fromMap({
      'photo': await MultipartFile.fromFile(
        compressedFile.path,
        filename: compressedFile.path.split('/').last,
      ),
    });

    final response = await _dio.post('/photos/upload', data: formData);
    return PhotoUploadResult(
      url: response.data['url'],
      path: response.data['path'],
    );
  }

  Future<List<String>> uploadPhotos(List<File> files) async {
    List<PhotoUploadResult> uploaded = [];
    try {
      for (final file in files) {
        final result = await uploadPhoto(file);
        uploaded.add(result);
      }
      return uploaded.map((r) => r.url).toList();
    } catch (e) {
      await _rollbackPhotos(uploaded.map((r) => r.path).toList());
      rethrow;
    }
  }

  Future<List<PhotoUploadResult>> uploadPhotosWithPaths(List<File> files) async {
    List<PhotoUploadResult> uploaded = [];
    try {
      for (final file in files) {
        final result = await uploadPhoto(file);
        uploaded.add(result);
      }
      return uploaded;
    } catch (e) {
      await _rollbackPhotos(uploaded.map((r) => r.path).toList());
      rethrow;
    }
  }

  Future<void> rollbackPhotos(List<String> paths) async {
    await _rollbackPhotos(paths);
  }

  Future<void> _rollbackPhotos(List<String> paths) async {
    for (final path in paths) {
      try {
        await _dio.post('/photos/delete', data: {'path': path});
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 403 || status == 409) {
          continue;
        }
        debugPrint('Rollback failed for $path: ${e.message}');
      } catch (e) {
        debugPrint('Rollback failed for $path: $e');
      }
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
