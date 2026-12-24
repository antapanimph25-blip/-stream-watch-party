import 'package:flutter/material.dart';

import 'core/api.dart';
import 'core/theme.dart';
import 'features/auth_screen.dart';
import 'features/home_screen.dart';

class ThridsPartyApp extends StatelessWidget {
  const ThridsPartyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'THRIDS PARTY',
      debugShowCheckedModeBanner: false,
      theme: thridsTheme(),
      home: const SplashScreen(),
    );
  }
}

/// Layar loading masuk aplikasi dengan identitas THRIDS PARTY.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Api.instance.init();
    var loggedIn = false;
    try {
      await Api.instance.loadConfig();
      loggedIn = await Api.instance.restoreSession();
    } catch (_) {
      loggedIn = false;
    }
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => loggedIn ? const HomeScreen() : const AuthScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            landscape
                ? 'assets/branding/thrids_party_splash_landscape.png'
                : 'assets/branding/thrids_party_splash.png',
            fit: BoxFit.cover,
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 56,
            child: Column(
              children: [
                CircularProgressIndicator(color: Colors.white),
                SizedBox(height: 14),
                Text(
                  'Menyiapkan pesta...',
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
