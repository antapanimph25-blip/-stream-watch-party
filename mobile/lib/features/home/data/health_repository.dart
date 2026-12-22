import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';
import '../domain/health_status_model.dart';

/// Repository untuk mengecek status server backend.
class HealthRepository {
  const HealthRepository(this._dio);

  final Dio _dio;

  Future<HealthStatus> checkHealth() async {
    final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.health);
    final data = response.data;
    if (data == null) {
      throw const FormatException('Respons server kosong.');
    }
    return HealthStatus.fromJson(data);
  }
}

final healthRepositoryProvider = Provider<HealthRepository>((ref) {
  return HealthRepository(ref.watch(dioProvider));
});
