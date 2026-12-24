# THRIDS PARTY 🎉

Voice room + video room + watch party untuk Android & iOS:
nonton film bareng, dengar musik bareng, ngobrol suara/video dengan kamera
bisa dinyalakan/dimatikan, chat, reaksi, koin, dan hadiah undangan teman.

## Status

Versi uji publik awal (biaya nol) sudah berfungsi end-to-end:

- Daftar/masuk email + password (login Google siap diaktifkan lewat konfigurasi)
- Room publik/privat + kode undangan, presence, chat real-time, reaksi
- Watch party video MP4/HLS & musik sinkron play/pause/seek + antrean
- Voice/video WebRTC: kamera on/off, mute, ganti kamera
- Host/moderator, laporan pengguna, koin referral anti-abuse dasar
- Ikon & splash THRIDS PARTY, layout HP/tablet/iPhone/iPad

Batasan mode awal dan cara uji publik: **[docs/PUBLIK_UJI_COBA.md](docs/PUBLIK_UJI_COBA.md)**
Khusus iOS: **[docs/IOS.md](docs/IOS.md)** · Peta jalan: [ROADMAP.md](ROADMAP.md)

## Struktur

- `mobile/` — aplikasi Flutter (Android + iOS)
- `backend/` — API Node.js/Express/TypeScript + Socket.IO realtime +
  signaling WebRTC; skema Prisma/PostgreSQL untuk produksi
- `.github/workflows/build.yml` — test backend, build APK, cek kompilasi iOS

## Menjalankan cepat (pengembangan)

```bash
cd backend && npm install && npm run dev     # server di :3000
cd mobile && flutter pub get && flutter run  # aplikasi
```

Data mode awal tersimpan di memori server (hilang saat restart). Untuk
publik sungguhan hubungkan PostgreSQL dan HTTPS — lihat panduan uji publik.
