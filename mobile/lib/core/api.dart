import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Konfigurasi server THRIDS PARTY.
///
/// Urutan prioritas alamat server:
/// 1. `--dart-define=API_BASE_URL=https://...` saat build,
/// 2. alamat yang disimpan pengguna di layar masuk,
/// 3. default pengembangan (emulator Android / simulator iOS).
class AppEnv {
  const AppEnv._();

  static const String _defined = String.fromEnvironment('API_BASE_URL');
  static const String googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  static String get defaultBaseUrl {
    if (_defined.isNotEmpty) return _defined;
    return 'https://thrids-party-api-production.up.railway.app';
  }
}

class Api {
  Api._();
  static final Api instance = Api._();

  String baseUrl = AppEnv.defaultBaseUrl;
  String? token;
  Map<String, dynamic>? user;
  Map<String, dynamic> config = {};

  Dio get _dio => Dio(BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
          'X-Device-Id': _deviceId,
        },
      ));

  String _deviceId = 'device-unknown';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('server_url');
    baseUrl = (savedUrl == null ||
            savedUrl.contains('10.0.2.2') ||
            savedUrl.contains('localhost'))
        ? AppEnv.defaultBaseUrl
        : savedUrl;
    token = prefs.getString('token');
    _deviceId = prefs.getString('device_id') ??
        'dev-${DateTime.now().microsecondsSinceEpoch}';
    await prefs.setString('device_id', _deviceId);
  }

  Future<void> setServerUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/$'), '');
    baseUrl = (cleaned.contains('10.0.2.2') || cleaned.contains('localhost'))
        ? AppEnv.defaultBaseUrl
        : cleaned;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', baseUrl);
  }

  Future<void> _saveSession(Map<String, dynamic> data) async {
    token = data['token'] as String?;
    user = (data['user'] as Map).cast<String, dynamic>();
    final prefs = await SharedPreferences.getInstance();
    if (token != null) await prefs.setString('token', token!);
  }

  Future<void> logout() async {
    token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
  }

  String _error(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['error'] is Map) {
        return data['error']['message']?.toString() ?? 'Terjadi kesalahan.';
      }
      return 'Tidak bisa terhubung ke server ($baseUrl). Periksa alamat server dan koneksi internet.';
    }
    return e.toString();
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    try {
      final r = await _dio.post(path, data: body);
      return (r.data as Map).cast<String, dynamic>();
    } catch (e) {
      throw Exception(_error(e));
    }
  }

  Future<Map<String, dynamic>> _get(String path) async {
    try {
      final r = await _dio.get(path);
      return (r.data as Map).cast<String, dynamic>();
    } catch (e) {
      throw Exception(_error(e));
    }
  }

  Future<void> loadConfig() async {
    config = await _get('/api/config');
  }

  Future<void> register({
    required String username,
    required String email,
    required String password,
    String? displayName,
    String? referralCode,
  }) async {
    final data = await _post('/api/auth/register', {
      'username': username,
      'email': email,
      'password': password,
      if (displayName != null && displayName.isNotEmpty) 'displayName': displayName,
      if (referralCode != null && referralCode.isNotEmpty) 'referralCode': referralCode,
    });
    await _saveSession(data);
  }

  Future<void> login(String email, String password) async {
    final data = await _post('/api/auth/login', {'email': email, 'password': password});
    await _saveSession(data);
  }

  Future<void> loginGoogle(String idToken) async {
    final data = await _post('/api/auth/google', {'idToken': idToken});
    await _saveSession(data);
  }

  Future<bool> restoreSession() async {
    if (token == null) return false;
    try {
      final data = await _get('/api/auth/me');
      user = (data['user'] as Map).cast<String, dynamic>();
      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> rooms() async {
    final data = await _get('/api/rooms');
    return (data['rooms'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createRoom({
    required String title,
    required String description,
    required String category,
    required bool isPrivate,
  }) async {
    final data = await _post('/api/rooms', {
      'title': title,
      'description': description,
      'category': category,
      'isPrivate': isPrivate,
    });
    return (data['room'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> joinRoom(String code) async {
    final data = await _post('/api/rooms/${code.toUpperCase()}/join', {});
    return (data['room'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> roomDetail(String code) async {
    final data = await _get('/api/rooms/$code');
    return (data['room'] as Map).cast<String, dynamic>();
  }

  Future<List<Map<String, dynamic>>> messages(String code) async {
    final data = await _get('/api/rooms/$code/messages');
    return (data['messages'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> addToQueue(String code, String kind, String title, String url) async {
    await _post('/api/rooms/$code/queue', {'kind': kind, 'title': title, 'url': url});
  }

  Future<Map<String, dynamic>> nextInQueue(String code) async {
    return _post('/api/rooms/$code/queue/next', {});
  }

  Future<Map<String, dynamic>> coins() => _get('/api/me/coins');

  Future<void> moderate(String code, String targetUserId, String action) async {
    await _post('/api/rooms/$code/moderate', {'targetUserId': targetUserId, 'action': action});
  }

  Future<void> report(String code, String targetUserId, String reason) async {
    await _post('/api/rooms/$code/report', {'targetUserId': targetUserId, 'reason': reason});
  }
}
