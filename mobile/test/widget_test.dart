import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stream_watch_party/app.dart';
import 'package:stream_watch_party/features/home/domain/health_status_model.dart';
import 'package:stream_watch_party/features/home/presentation/health_controller.dart';

void main() {
  testWidgets('Menampilkan status Server Online saat /health berhasil', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          healthStatusProvider.overrideWith(
            (ref) async => const HealthStatus(
              status: 'ok',
              service: 'stream-watch-party-api',
              environment: 'test',
              databaseEngine: 'postgresql',
              databaseStatus: 'pending_tahap_2',
              databaseConfigured: false,
              uptimeSeconds: 1.2,
            ),
          ),
        ],
        child: const StreamWatchPartyApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Stream & Watch Party'), findsOneWidget);
    expect(find.text('Server Online'), findsOneWidget);
    expect(find.textContaining('postgresql'), findsOneWidget);
  });

  testWidgets('Menampilkan pesan ramah saat backend belum terhubung', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          healthStatusProvider.overrideWith(
            (ref) async => throw Exception('offline'),
          ),
        ],
        child: const StreamWatchPartyApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Backend belum terhubung'), findsOneWidget);
    expect(find.text('Cek Ulang'), findsOneWidget);
  });
}
