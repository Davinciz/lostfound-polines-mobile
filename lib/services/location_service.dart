import 'dart:async';
import 'package:location/location.dart';

class LocationService {
  final Location _location = Location();

  PermissionStatus _permissionStatus = PermissionStatus.denied;

  Future<bool> requestPermission() async {
    var serviceEnabled = await _location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await _location.requestService();
      if (!serviceEnabled) {
        return false;
      }
    }

    _permissionStatus = await _location.hasPermission();
    if (_permissionStatus == PermissionStatus.denied) {
      _permissionStatus = await _location.requestPermission();
    }

    return _permissionStatus == PermissionStatus.granted;
  }

  Future<LocationData?> getCurrentLocation() async {
    if (!await requestPermission()) {
      return null;
    }

    return await _location.getLocation();
  }

  Stream<LocationData> get locationStream {
    return _location.onLocationChanged;
  }

  void dispose() {
    // ponytail: plugin location tidak boleh disentuh saat dispose — changeSettings
    // trigger startRequestingLocation async yang daftarkan NMEA listener tanpa cek izin,
    // crash SecurityException native kalau izin ditolak. Plugin hanya dipakai saat user
    // tekan "Lokasi saya" (getCurrentLocation via requestPermission).
  }
}
