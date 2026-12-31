import 'dart:io';
import 'package:flutter/material.dart';
import '../services/camera_service.dart';
import 'widgets.dart';

class PhotoPickerHelper {
  static Future<List<File>> showPickerBottomSheet({
    required BuildContext context,
    required int remainingSlots,
  }) async {
    if (remainingSlots <= 0) return [];

    final result = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
          ],
        ),
      ),
    );

    if (result == null) return [];

    final cameraService = CameraService();
    final List<File> pickedPhotos = [];

    try {
      if (result == 'camera') {
        final photo = await cameraService.pickFromCamera();
        if (photo != null) {
          pickedPhotos.add(photo);
        }
      } else if (result == 'gallery') {
        final photos = await cameraService.pickFromGallery(maxPhotos: remainingSlots);
        if (photos.length > remainingSlots) {
          pickedPhotos.addAll(photos.take(remainingSlots));
          if (context.mounted) {
            AppSnackBar.info(context, 'Maksimal 3 foto');
          }
        } else {
          pickedPhotos.addAll(photos);
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.error(context, 'Gagal mengambil foto');
      }
    }

    return pickedPhotos;
  }
}
