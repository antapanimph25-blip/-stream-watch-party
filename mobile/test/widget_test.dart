import 'package:flutter_test/flutter_test.dart';
import 'package:stream_watch_party/app.dart';

void main() {
  testWidgets('Splash THRIDS PARTY tampil saat aplikasi dibuka', (tester) async {
    await tester.pumpWidget(const ThridsPartyApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Menyiapkan pesta...'), findsOneWidget);
  });
}
