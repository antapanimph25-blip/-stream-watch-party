import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_env.dart';
import '../../../core/theme/app_colors.dart';
import '../domain/health_status_model.dart';
import 'health_controller.dart';

/// Layar awal Tahap 1 untuk memastikan aplikasi Android dan koneksi
/// ke endpoint backend `GET /health` siap dikembangkan ke tahap berikutnya.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final healthAsync = ref.watch(healthStatusProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.play_circle_fill_rounded, color: AppColors.primary, size: 28),
            SizedBox(width: 10),
            Text(
              'Stream & Watch Party',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(healthStatusProvider);
            await ref.read(healthStatusProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _HeroBanner(textTheme: textTheme),
              const SizedBox(height: 16),
              _ServerStatusCard(
                healthAsync: healthAsync,
                onRetry: () => ref.invalidate(healthStatusProvider),
              ),
              const SizedBox(height: 16),
              const _RoadmapPreviewCard(),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.textTheme});

  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF281F5B), Color(0xFF12363B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Tahap 1 • Fondasi Proyek',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Nonton bareng lebih seru, sinkron dari HP Android.',
            style: textTheme.headlineSmall?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Kerangka Flutter (Riverpod) sudah aktif. MVP akan memakai tautan '
            'video publik dan legal berformat MP4/HLS.',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServerStatusCard extends StatelessWidget {
  const _ServerStatusCard({
    required this.healthAsync,
    required this.onRetry,
  });

  final AsyncValue<HealthStatus> healthAsync;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.dns_rounded, color: AppColors.secondary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Status Server Backend',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Cek Ulang'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Alamat API: ${AppEnv.apiBaseUrl}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            healthAsync.when(
              loading: () => const Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Menghubungi endpoint /health...',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
              error: (error, _) => _StatusBox(
                color: AppColors.warning,
                icon: Icons.cloud_off_rounded,
                title: 'Backend belum terhubung',
                subtitle: 'Pastikan server Node.js sudah berjalan dan alamat '
                    'API_BASE_URL sesuai jaringan HP Anda.',
              ),
              data: (health) => _StatusBox(
                color: health.isOk ? AppColors.success : AppColors.warning,
                icon: health.isOk
                    ? Icons.check_circle_rounded
                    : Icons.warning_amber_rounded,
                title: health.isOk ? 'Server Online' : 'Status: ${health.status}',
                subtitle:
                    'Layanan: ${health.service}\n'
                    'Mode: ${health.environment} • Database: '
                    '${health.databaseEngine} (${health.databaseStatus})',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBox extends StatelessWidget {
  const _StatusBox({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoadmapPreviewCard extends StatelessWidget {
  const _RoadmapPreviewCard();

  @override
  Widget build(BuildContext context) {
    const stages = [
      ('Tahap 2', 'Autentikasi akun & koneksi PostgreSQL', Icons.lock_outline_rounded),
      ('Tahap 3', 'Buat & gabung room dengan kode undangan', Icons.meeting_room_outlined),
      ('Tahap 4', 'Pemutar video MP4/HLS sinkron real-time', Icons.sync_rounded),
      ('Tahap 5', 'Chat & reaksi emoji dalam room', Icons.chat_bubble_outline_rounded),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Langkah Pengembangan Berikutnya',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            for (final (stage, description, icon) in stages) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: AppColors.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stage,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondary,
                            ),
                          ),
                          Text(
                            description,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
