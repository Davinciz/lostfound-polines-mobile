import 'package:dio/dio.dart';
import '../models/building.dart';

class BuildingService {
  final Dio _dio;

  BuildingService(this._dio);

  Future<List<Building>> getBuildings() async {
    final response = await _dio.get('/buildings');
    return (response.data as List)
        .map((e) => Building.fromJson(e))
        .toList();
  }
}
