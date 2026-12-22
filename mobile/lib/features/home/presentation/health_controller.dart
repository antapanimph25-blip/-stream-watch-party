import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/health_repository.dart';
import '../domain/health_status_model.dart';

/// Provider Riverpod untuk mengambil status koneksi backend `GET /health`.
final healthStatusProvider = FutureProvider<HealthStatus>((ref) async {
  final repository = ref.watch(healthRepositoryProvider);
  return repository.checkHealth();
});
