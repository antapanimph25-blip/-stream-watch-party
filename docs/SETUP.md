# Panduan Instalasi & Pengembangan — Stream & Watch Party

Panduan ini menjelaskan cara menyiapkan, menjalankan, dan menguji fondasi **Tahap 1** dengan bahasa yang sederhana untuk pemula.

---

## 1. Prasyarat

Jika menjalankan di komputer/laptop:
- **Node.js** versi `22` LTS atau lebih baru (`node -v`)
- **npm** (`npm -v`)
- **Flutter** versi `3.x` stabil (`flutter --version`)
- **Android SDK** & Java JDK 17/21 (untuk build APK Android)
- *(Mulai Tahap 2)* **PostgreSQL** lokal atau layanan cloud gratis seperti Neon / Supabase

> **Catatan untuk pengguna HP Android:**  
> Jika Anda belum memiliki laptop, proses `npm` dan build APK Flutter dapat dijalankan di lingkungan cloud (seperti VM ini atau GitHub Actions). HP Android Anda cukup dipakai untuk **memasang dan menguji file APK**.

---

## 2. Konfigurasi Environment (Keamanan Wajib)

Aturan penting:
- **Jangan pernah** memasukkan password asli, API key, JWT secret, atau token ke repository GitHub.
- File `.env` sudah masuk ke [.gitignore](../.gitignore) agar tidak ikut ter-commit.

### Backend (`backend/.env.example`)
Salin file contoh menjadi `.env`:
```bash
cd backend
cp .env.example .env
```
Lalu sesuaikan nilai di `.env` (file `.env` otomatis diabaikan Git):
- `DATABASE_URL` = connection string **pooled** dari dashboard Neon (host mengandung `-pooler`), dipakai saat server berjalan.
- `DIRECT_URL` = connection string **direct** dari dashboard Neon (tanpa `-pooler`), dipakai khusus saat menjalankan migrasi Prisma di lingkungan development.
- `JWT_SECRET` = string acak minimal 32 karakter (aktif mulai Tahap 2).

> **Penting:** Belum ada migrasi database produksi yang dijalankan. Selama **Tahap 1**, endpoint `/health` tetap berjalan tanpa perlu mengisi kredensial database asli.

Untuk memvalidasi skema Prisma dan membuat Prisma Client (tanpa menyentuh database produksi):
```bash
cd backend
npm run prisma:validate
npm run prisma:generate
```

### Mobile (`mobile/.env.example`)
Aplikasi Flutter **tidak** menyimpan file rahasia `.env` di dalam APK. Alamat server diatur lewat flag `--dart-define`:
- **Android Emulator** ke backend lokal: `http://10.0.2.2:3000` (default)
- **HP Android fisik** (satu jaringan Wi-Fi dengan komputer): `http://<IP-LOKAL-KOMPUTER>:3000`
- **Server Cloud (Produksi)**: `https://api-anda.example.com`

---

## 3. Menjalankan & Menguji Backend (Node.js)

Masuk ke folder `backend/`:
```bash
cd backend
npm install
```

### Jalankan mode pengembangan (auto-reload saat file diubah)
```bash
npm run dev
```

### Uji endpoint `/health`
Buka browser atau jalankan di terminal lain:
```bash
curl http://localhost:3000/health
```
Contoh respons normal:
```json
{
  "status": "ok",
  "service": "stream-watch-party-api",
  "environment": "development",
  "timestamp": "2026-12-22T16:45:00.000Z",
  "uptimeSeconds": 4.21,
  "database": {
    "engine": "postgresql",
    "configured": false,
    "status": "pending_tahap_2"
  }
}
```
> Status `pending_tahap_2` wajar di Tahap 1 karena koneksi PostgreSQL (Prisma/migrasi) baru diaktifkan di **Tahap 2**.

### Perintah pemeriksaan backend lainnya
```bash
npm run typecheck   # Cek error TypeScript
npm run build       # Kompilasi TypeScript ke folder dist/
npm test            # Jalankan pengujian otomatis (GET /health & 404)
npm start           # Jalankan hasil build produksi (dist/server.js)
```

---

## 4. Menjalankan & Menguji Aplikasi Flutter Android

Masuk ke folder `mobile/`:
```bash
cd mobile
flutter pub get
```

### Cek kerapian kode & jalankan tes
```bash
flutter analyze
flutter test
```

### Jalankan di Emulator Android
```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

### Jalankan di HP Android fisik (Wi-Fi yang sama)
1. Cek alamat IP lokal komputer yang menjalankan backend (mis. `192.168.1.15`).
2. Pastikan firewall mengizinkan port `3000`.
3. Jalankan atau build APK dengan alamat IP tersebut:
```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.15:3000
```

### Build APK Debug (untuk dipasang langsung di HP Android)
```bash
flutter build apk --debug --dart-define=API_BASE_URL=http://<IP-ATAU-DOMAIN>:3000
```
File APK akan muncul di:
```text
mobile/build/app/outputs/flutter-apk/app-debug.apk
```
> Folder `mobile/build/` dan semua file `*.apk` diabaikan oleh `.gitignore` agar ukuran repository tetap ringan.  
> **Catatan keamanan HTTP vs HTTPS:** Build `debug` mengizinkan `http://` lokal untuk memudahkan uji coba awal. Build `release` tetap mewajibkan `https://`.

---

## 5. Cara Kerja Riverpod di Kerangka Awal

Alur pengecekan status server di aplikasi Flutter:
1. [main.dart](../mobile/lib/main.dart) membungkus aplikasi dengan `ProviderScope`.
2. [dio_client.dart](../mobile/lib/core/network/dio_client.dart) menyediakan `dioProvider` dengan `baseUrl` dari `AppEnv.apiBaseUrl`.
3. [health_repository.dart](../mobile/lib/features/home/data/health_repository.dart) memanggil `GET /health` lalu mengubah JSON menjadi `HealthStatus`.
4. [health_controller.dart](../mobile/lib/features/home/presentation/health_controller.dart) mengekspos `healthStatusProvider` (`FutureProvider`).
5. [home_screen.dart](../mobile/lib/features/home/presentation/home_screen.dart) menampilkan status **Loading / Server Online / Backend belum terhubung** serta tombol **Cek Ulang**.

---

## 6. Masalah Umum & Solusinya (Troubleshooting)

| Masalah | Kemungkinan Penyebab | Solusi |
| :--- | :--- | :--- |
| HP menampilkan **Backend belum terhubung** | Menggunakan `localhost` di HP Android atau server belum nyala | Pastikan `npm run dev` berjalan; gunakan `10.0.2.2` di emulator atau IP lokal/HTTPS di HP fisik |
| `npm run dev` gagal karena port dipakai | Aplikasi lain memakai port `3000` | Ubah `PORT=3001` di `backend/.env` dan sesuaikan `API_BASE_URL` |
| `flutter pub get` gagal | Koneksi internet terputus | Pastikan koneksi stabil lalu jalankan ulang `flutter pub get` |
| Build APK rilis gagal menghubungi server `http://` | Android memblokir HTTP tanpa enkripsi di build rilis | Gunakan alamat `https://` saat backend sudah di-deploy ke server cloud |

---

## 7. Keputusan Proyek yang Sudah Disepakati

- **State Management:** Flutter Riverpod
- **Sumber Video MVP:** Video publik dan legal berformat MP4/HLS
- **Backend & Database:** Node.js (Express + TypeScript) & PostgreSQL
- **Keamanan Awal:** Tidak ada password/API key/secret di repository, tidak ada transaksi uang atau sistem pembayaran sungguhan.
