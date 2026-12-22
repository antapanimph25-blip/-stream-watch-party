/// Model respons dari endpoint backend `GET /health`.
class HealthStatus {
  const HealthStatus({
    required this.status,
    required this.service,
    required this.environment,
    required this.databaseEngine,
    required this.databaseStatus,
    required this.databaseConfigured,
    required this.uptimeSeconds,
  });

  final String status;
  final String service;
  final String environment;
  final String databaseEngine;
  final String databaseStatus;
  final bool databaseConfigured;
  final double uptimeSeconds;

  bool get isOk => status.toLowerCase() == 'ok';

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    final db = json['database'] as Map<String, dynamic>? ?? const {};
    return HealthStatus(
      status: json['status'] as String? ?? 'unknown',
      service: json['service'] as String? ?? 'stream-watch-party-api',
      environment: json['environment'] as String? ?? 'unknown',
      databaseEngine: db['engine'] as String? ?? 'postgresql',
      databaseStatus: db['status'] as String? ?? 'unknown',
      databaseConfigured: db['configured'] as bool? ?? false,
      uptimeSeconds: (json['uptimeSeconds'] as num?)?.toDouble() ?? 0,
    );
  }
}
