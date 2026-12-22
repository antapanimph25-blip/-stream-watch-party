import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/home/presentation/home_screen.dart';

/// Root widget aplikasi Stream & Watch Party.
class StreamWatchPartyApp extends StatelessWidget {
  const StreamWatchPartyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stream & Watch Party',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const HomeScreen(),
    );
  }
}
