/// Konfigurasi alamat server untuk aplikasi Flutter.
///
/// Nilai dapat diganti saat run/build memakai:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000`
class AppEnv {
  const AppEnv._();

  /// Default mengarah ke localhost komputer host dari Android Emulator.
  /// Untuk HP Android fisik di Wi-Fi yang sama, isi IP lokal komputer.
  /// Untuk produksi, gunakan alamat HTTPS.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );
}
