import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/api.dart';
import '../core/theme.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _referral = TextEditingController();
  final _server = TextEditingController(text: AppEnv.defaultBaseUrl);
  bool _isRegister = false;
  bool _busy = false;
  bool _googleEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    try {
      await Api.instance.loadConfig();
      if (mounted) {
        setState(() => _googleEnabled = Api.instance.config['googleLoginEnabled'] == true);
      }
    } catch (_) {
      // Server belum terjangkau; pengguna bisa mengubah alamat server di bawah.
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await Api.instance.setServerUrl(_server.text);
      await action();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    await _run(() async {
      final google = GoogleSignIn(
        serverClientId: AppEnv.googleServerClientId.isEmpty
            ? null
            : AppEnv.googleServerClientId,
        scopes: ['email', 'profile'],
      );
      final account = await google.signIn();
      if (account == null) throw Exception('Masuk dengan Google dibatalkan.');
      final auth = await account.authentication;
      if (auth.idToken == null) {
        throw Exception(
            'Google tidak memberi ID token. Periksa GOOGLE_SERVER_CLIENT_ID saat build.');
      }
      await Api.instance.loginGoogle(auth.idToken!);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrandHeader(),
                  const SizedBox(height: 28),
                  Text(
                    _isRegister ? 'Buat akun gratis 🎉' : 'Selamat datang kembali 👋',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Masuk untuk membuat room, nonton bareng, dengar musik, dan ngobrol video.',
                    style: TextStyle(color: ThridsColors.muted),
                  ),
                  const SizedBox(height: 20),
                  if (_isRegister) ...[
                    TextField(
                      controller: _username,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        prefixIcon: Icon(Icons.alternate_email),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _displayName,
                      decoration: const InputDecoration(
                        labelText: 'Nama tampil (opsional)',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password (min. 8 karakter)',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  if (_isRegister) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _referral,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Kode undangan teman (opsional, dapat koin)',
                        prefixIcon: Icon(Icons.card_giftcard),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                              if (_isRegister) {
                                await Api.instance.register(
                                  username: _username.text.trim(),
                                  email: _email.text.trim(),
                                  password: _password.text,
                                  displayName: _displayName.text.trim(),
                                  referralCode: _referral.text.trim(),
                                );
                              } else {
                                await Api.instance.login(
                                    _email.text.trim(), _password.text);
                              }
                            }),
                    child: Text(_busy
                        ? 'Memproses...'
                        : (_isRegister ? 'Daftar & Masuk' : 'Masuk')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _google,
                    icon: const Icon(Icons.g_mobiledata, size: 28),
                    label: Text(_googleEnabled
                        ? 'Masuk dengan Google'
                        : 'Masuk dengan Google (perlu konfigurasi server)'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _isRegister = !_isRegister),
                    child: Text(_isRegister
                        ? 'Sudah punya akun? Masuk'
                        : 'Belum punya akun? Daftar gratis'),
                  ),
                  const Divider(height: 32),
                  TextField(
                    controller: _server,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Alamat server THRIDS PARTY',
                      helperText:
                          'Untuk uji publik, isi alamat server yang diberikan pengelola.',
                      prefixIcon: Icon(Icons.dns_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
