# THRIDS PARTY di iOS (iPhone & iPad)

Kode Flutter yang sama mendukung Android dan iOS:

- Izin kamera & mikrofon iOS ada di `mobile/ios/Runner/Info.plist`
  (`NSCameraUsageDescription`, `NSMicrophoneUsageDescription`).
- Nama tampil **THRIDS PARTY**, ikon dan splash sama dengan Android.
- Layout layar lebar (iPad / landscape) memakai dua kolom: panggung +
  chat/peserta.
- Workflow GitHub Actions `ios-check` mengompilasi target iOS
  (`flutter build ios --no-codesign`) di runner macOS untuk memastikan kode
  iOS tidak rusak.

## Batasan distribusi iOS yang harus dipahami

Berbeda dengan Android, **iOS tidak mengizinkan membagikan file IPA lewat
link download biasa** untuk dipasang publik. Pilihan resminya:

1. **TestFlight** — untuk uji coba publik terbatas. Membutuhkan akun
   **Apple Developer Program** (berbayar tahunan), Mac/Xcode atau layanan
   build macOS, sertifikat & provisioning profile, lalu undangan TestFlight.
2. **App Store** — rilis publik penuh. Membutuhkan akun Apple Developer yang
   sama, peninjauan Apple, kebijakan privasi, dan kepatuhan pedoman
   (termasuk moderasi konten buatan pengguna: laporan, blokir, filter).
3. **Build sendiri di Mac** — dengan Apple ID gratis, aplikasi hanya bisa
   dipasang ke perangkat sendiri dan kedaluwarsa dalam hitungan hari;
   tidak bisa dibagikan ke publik.

Karena itu, untuk tahap uji publik awal tanpa biaya:

- Android: bagikan APK lewat link download (lihat PUBLIK_UJI_COBA.md).
- iOS: kode sudah siap; distribusi menunggu keputusan akun Apple Developer.
  Jangan mengklaim ada IPA publik sebelum TestFlight benar-benar dibuat.

## Build iOS di Mac (setelah punya akun developer)

```bash
cd mobile
flutter pub get
open ios/Runner.xcworkspace   # atur Team & Bundle Identifier di Xcode
flutter build ipa --release --dart-define=API_BASE_URL=https://api.domainmu.example
```

Bundle Identifier bawaan: `com.thridsparty.app` (ganti bila perlu di Xcode
dan `ios/Runner.xcodeproj`). Unggah hasil IPA ke App Store Connect untuk
TestFlight.
