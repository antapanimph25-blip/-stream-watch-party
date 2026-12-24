import 'package:flutter/material.dart';

class ThridsColors {
  static const bg = Color(0xFF120A2E);
  static const surface = Color(0xFF1E1445);
  static const card = Color(0xFF2A1B5E);
  static const primary = Color(0xFF7C3AED);
  static const accent = Color(0xFFEC4899);
  static const gold = Color(0xFFFDE047);
  static const cyan = Color(0xFF67E8F9);
  static const text = Color(0xFFF5F3FF);
  static const muted = Color(0xFFC4B5FD);
}

ThemeData thridsTheme() {
  const scheme = ColorScheme.dark(
    primary: ThridsColors.primary,
    secondary: ThridsColors.accent,
    surface: ThridsColors.surface,
    onPrimary: Colors.white,
    onSurface: ThridsColors.text,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: ThridsColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: ThridsColors.bg,
      foregroundColor: ThridsColors.text,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: ThridsColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ThridsColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      labelStyle: const TextStyle(color: ThridsColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ThridsColors.accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: ThridsColors.surface,
      labelStyle: const TextStyle(color: ThridsColors.text),
      side: BorderSide.none,
    ),
  );
}

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(compact ? 10 : 14),
          child: Image.asset(
            'assets/branding/thrids_party_icon.png',
            width: compact ? 38 : 54,
            height: compact ? 38 : 54,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'THRIDS PARTY',
              style: TextStyle(
                fontSize: compact ? 19 : 26,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                color: ThridsColors.text,
              ),
            ),
            if (!compact)
              const Text(
                'Nonton • Musik • Ngobrol Video Bareng',
                style: TextStyle(color: ThridsColors.muted, fontSize: 13),
              ),
          ],
        ),
      ],
    );
  }
}
