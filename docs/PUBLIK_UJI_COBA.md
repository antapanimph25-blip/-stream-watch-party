# THRIDS PARTY — Panduan Uji Publik (Biaya Awal Nol)

THRIDS PARTY adalah aplikasi voice room + video room + watch party:
nonton film bareng, dengar musik bareng, ngobrol suara/video dengan kamera
bisa dinyalakan/dimatikan, chat, reaksi, koin, dan hadiah undangan teman.

## Yang sudah berfungsi

- Daftar/masuk email + password, profil, koin selamat datang.
- Beranda room publik, buat room publik/privat, gabung dengan kode 6 karakter.
- Chat room real-time, reaksi emoji, daftar peserta & status online.
- Watch party video legal MP4/HLS dan musik MP3/HLS dengan sinkronisasi
  play/pause/seek serta antrean bersama.
- Voice/video room WebRTC (mesh peer-to-peer): kamera on/off, mikrofon
  mute/unmute, ganti kamera depan/belakang.
- Host/moderator: kunci kontrol pemutaran, bisukan chat, keluarkan peserta,
  jadikan moderator; peserta bisa melaporkan pengguna.
- Koin referral: pengundang dapat koin saat teman undangan pertama kali
  bergabung ke room (bukan saat daftar), dengan batas harian dan cek
  perangkat yang sama sebagai anti-abuse dasar.
- Android dan iOS dari satu kode Flutter; layout menyesuaikan HP, tablet,
  iPhone, dan iPad (layar lebar = dua kolom).

## Batasan jujur mode awal (biaya nol)

- **Data server mode demo tersimpan di memori** (`in-memory-demo`): akun,
  room, chat, dan koin hilang saat server restart. Untuk publik sungguhan,
  hubungkan PostgreSQL (skema Prisma sudah disiapkan) dan ganti adapter store.
- **Login Google** hanya aktif bila `GOOGLE_CLIENT_ID` di server dan
  `GOOGLE_SERVER_CLIENT_ID` saat build aplikasi diisi dari Google Cloud
  Console milik pengelola. Tanpa itu tombol Google menampilkan pesan jujur.
- **Video call antar jaringan berbeda** kadang membutuhkan server TURN.
  STUN gratis sudah bawaan; TURN diisi lewat `TURN_URL/TURN_USERNAME/
  TURN_CREDENTIAL`. Tanpa TURN, sebagian koneksi (NAT ketat) bisa gagal.
- **Film/musik berhak cipta tidak disediakan.** Gunakan URL video/musik
  milikmu atau yang legal untuk dibagikan (MP4/HLS/MP3 publik).
- Layanan gratis (hosting/database) punya batas dan bisa berubah; tidak ada
  jaminan gratis selamanya.

## Menjalankan backend (lokal / server sendiri)

```bash
cd backend
npm install
cp .env.example .env   # isi JWT_SECRET acak minimal 32 karakter
npm run build
npm start              # http://localhost:3000, cek /health
```

Untuk uji publik, backend harus bisa diakses dari internet lewat HTTPS
(misalnya VPS/hosting Node yang kamu pilih). Aplikasi diarahkan ke alamat itu
lewat kolom "Alamat server" di layar masuk, atau saat build:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://api.domainmu.example
```

## Membuat & membagikan APK Android (link download)

Cara termudah tanpa komputer sendiri: GitHub Actions.

1. Buka tab **Actions** di repository ini → workflow **Build THRIDS PARTY**.
2. **Run workflow**, isi `api_base_url` dengan alamat server publikmu.
3. Setelah selesai, unduh artifact **thrids-party-apk**.
4. Bagikan file `app-release.apk` lewat link download pilihanmu.

Pengguna Android memasang APK dengan mengizinkan "install dari sumber tidak
dikenal" untuk browser/file manager mereka. APK ini ditandatangani kunci
debug (cukup untuk uji coba sideload, **bukan** untuk Google Play). Untuk
Play Store nanti perlu keystore rilis sendiri + akun Play Developer.

## iOS

Lihat [docs/IOS.md](IOS.md). Singkatnya: kode iOS siap dan terkompilasi,
tetapi distribusi ke iPhone publik membutuhkan TestFlight/App Store dengan
akun Apple Developer berbayar. Tidak ada link IPA publik yang sah tanpa itu.

## Keamanan & moderasi sebelum publik besar

- Isi `JWT_SECRET` kuat, batasi `CORS_ORIGIN` ke domainmu, pakai HTTPS/WSS.
- Aktifkan database persisten + backup sebelum mengundang banyak pengguna.
- Siapkan aturan komunitas, proses laporan, dan admin yang memeriksa laporan
  (`reports` tersimpan di server).
- Koin saat ini hanya poin di dalam aplikasi, bukan uang dan tidak bisa
  dicairkan. Jika nanti ada hadiah nyata, perlu aturan anti-fraud yang jauh
  lebih ketat dan peninjauan hukum.
