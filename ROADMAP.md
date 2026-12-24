# ROADMAP Pengembangan — Stream & Watch Party

Dokumen ini adalah peta jalan bertahap untuk membangun aplikasi **Stream & Watch Party** dari nol, disusun khusus agar mudah dipahami oleh **pemula** yang menggunakan **HP Android**.

> **Status saat ini:** THRIDS PARTY versi uji publik awal berfungsi end-to-end (auth, room, chat, watch party sinkron, voice/video WebRTC, koin referral) di Android & iOS dengan backend mode demo in-memory. Berikutnya: database persisten, deployment HTTPS publik, TURN, login Google aktif, dan distribusi TestFlight/Play Store bila diputuskan. Lihat docs/PUBLIK_UJI_COBA.md.  
> **Prinsip utama:** Kerjakan sedikit demi sedikit, uji setiap tahap, jangan langsung membuat seluruh aplikasi sekaligus.

---

## Ringkasan Konsep Aplikasi

**Stream & Watch Party** memungkinkan pengguna:
- Membuat atau bergabung ke sebuah *room* nonton bareng menggunakan **kode undangan**.
- Menonton video/streaming yang **sinkron** (saat host menekan *play*, *pause*, atau geser durasi, layar semua peserta ikut menyesuaikan).
- Berinteraksi secara real-time melalui **chat** dan **reaksi emoji** di dalam *room*.
- Mengatur akun, profil, dan daftar *room* aktif/riwayat tontonan.

> **Catatan penting untuk MVP (versi awal):**  
> Untuk menghindari masalah hak cipta dan DRM (seperti Netflix/Disney+ yang memblokir pemutaran ulang di dalam aplikasi lain), versi awal akan menggunakan **tautan video legal** (MP4/HLS publik, video *open-source*/domain publik, atau video milik sendiri).

---

## Hasil Pemeriksaan Awal Repository

| Item | Kondisi Saat Ini |
| :--- | :--- |
| Nama repository | `antapanimph25-blip/-stream-watch-party` (Private) |
| Branch utama | `main` (sinkron dengan `origin/main`) |
| Commit | 1 commit (`694c524` — `Initial commit`) |
| File tersedia | `README.md` (3 baris: judul & deskripsi singkat) |
| Konfigurasi proyek | Belum ada `pubspec.yaml`, `package.json`, `.gitignore`, `.env.example`, atau CI/CD |
| Lingkungan dev (cloud VM) | Flutter 3.50.0, Dart 3.14.0, Node.js v22.23.5, npm 12.2.2, Java 21, Android SDK (`android-34`, `35`, `36`), Docker 29.10.0 |

---

## Tahapan Pengembangan

### Tahap 0 — Perencanaan & Persiapan (Selesai)
**Tujuan:** Menyepakati arah proyek, arsitektur, dan struktur folder sebelum menulis kode.
- [x] Periksa isi repository dan lingkungan pengembangan.
- [x] Buat `ROADMAP.md`.
- [x] Buat dokumentasi arsitektur ([docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)).
- [x] Rancang struktur folder Flutter & Node.js ([docs/FOLDER_STRUCTURE.md](docs/FOLDER_STRUCTURE.md)).
- [x] Review dan persetujuan pengguna (Riverpod, MP4/HLS publik & legal, Node.js, PostgreSQL).

---

### Tahap 1 — Fondasi Repository & Proyek Kosong (Selesai)
**Tujuan:** Menyiapkan kerangka dasar Flutter & Node.js yang bisa dijalankan dan menghasilkan APK tes pertama.
- [x] Tambah `.gitignore` (root, Flutter, Node.js) agar file sensitif seperti `.env` dan file build tidak masuk Git.
- [x] Perbarui `README.md` dengan tautan dokumentasi dan tambah [docs/SETUP.md](docs/SETUP.md).
- [x] Buat folder `backend/` (Node.js + Express + TypeScript + endpoint `/health`).
- [x] Buat folder `mobile/` (proyek Flutter khusus Android dengan Riverpod).
- [x] Tambah `backend/.env.example` dan `mobile/.env.example` sebagai contoh konfigurasi lingkungan.
- [x] Verifikasi backend merespons `GET /health` dan Flutter berhasil dikompilasi menjadi APK debug pertama untuk dicoba di HP Android.

**Target selesai:** Anda bisa menjalankan tampilan awal aplikasi di HP Android dan melihat status "Server Online" (setelah backend dinyalakan).

---

### Tahap 2 — Autentikasi & Profil Dasar
**Tujuan:** Pengguna dapat masuk dan memiliki identitas di dalam aplikasi.
- [x] Siapkan konfigurasi awal **Prisma ORM** + **PostgreSQL Cloud Neon** (`prisma/schema.prisma`, `backend/src/config/prisma.ts`, dan `DATABASE_URL`/`DIRECT_URL` di `backend/.env.example` tanpa kredensial asli & tanpa migrasi produksi).
- [x] Definisikan skema awal `User`, `Room`, `RoomMember`, dan `ChatMessage` di `prisma/schema.prisma`.
- [ ] Sambungkan ke database branch development Neon & jalankan migrasi pertama setelah kredensial `.env` lokal disiapkan.
- [ ] Endpoint backend: `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/auth/me`.
- [ ] Keamanan dasar: hash password (`bcryptjs`), token JWT, validasi input (`zod`).
- [ ] Layar Flutter: Splash/Auth Check, Login, Register, dan halaman Profil sederhana.
- [ ] Simpan token dengan aman di HP memakai `flutter_secure_storage`.

**Target selesai:** Pengguna bisa daftar, login, logout, dan tetap login saat aplikasi ditutup-buka di HP.

---

### Tahap 3 — Manajemen Room Watch Party (REST API & UI)
**Tujuan:** Pengguna dapat membuat room, melihat daftar room, dan bergabung dengan kode room.
- [ ] Buat model data `Room` dan `RoomMember`.
- [ ] Endpoint backend:
  - `POST /api/rooms` (buat room baru + generate kode 6 karakter)
  - `GET /api/rooms` (daftar room publik aktif)
  - `GET /api/rooms/:code` (detail room)
  - `POST /api/rooms/:code/join` (bergabung ke room)
  - `POST /api/rooms/:code/leave` (keluar dari room)
- [ ] Layar Flutter:
  - Beranda (daftar room publik & tombol cepat **Buat Room** / **Gabung via Kode**).
  - Form Buat Room (judul, URL video tes MP4/HLS, opsi publik/privat).
  - Ruang tunggu / halaman Room dasar (menampilkan info room & daftar anggota).

**Target selesai:** Dua akun berbeda bisa masuk ke room yang sama menggunakan kode undangan.

---

### Tahap 4 — Pemutar Video & Sinkronisasi Real-Time (Inti MVP)
**Tujuan:** Video bisa diputar bersama dengan sinkronisasi *play/pause/seek* secara real-time.
- [ ] Pasang Socket.IO di backend dan `socket_io_client` di Flutter.
- [ ] Pasang pemutar video di Flutter (`video_player` + `chewie`) untuk URL MP4/HLS.
- [ ] Implementasikan model **Host-Authoritative Sync**:
  - Host mengirim event `playback:play`, `playback:pause`, `playback:seek`.
  - Server menyimpan posisi terbaru dan menyiarkannya ke semua peserta room.
  - Peserta menyesuaikan posisi bila selisih waktu (*drift*) melebihi ambang batas (mis. 1,5–2 detik).
  - Peserta yang baru masuk atau sempat putus sinyal otomatis mendapat state terbaru (`room:state`).
- [ ] Tangani kondisi khusus HP Android:
  - Aplikasi dipindah ke latar belakang / layar terkunci.
  - Koneksi internet seluler naik-turun (auto-reconnect).
  - Rotasi layar (portrait ↔ landscape / layar penuh).

**Target selesai:** Dua HP Android memutar video yang sama secara sinkron ketika host menekan pause, play, atau menggeser durasi.

---

### Tahap 5 — Fitur Sosial: Chat, Reaksi, & Moderasi Dasar
**Tujuan:** Pengalaman nonton bareng terasa hidup dan aman.
- [ ] Model data `ChatMessage` (riwayat pesan di room).
- [ ] Event real-time `chat:send`, `chat:new`, `reaction:send`, `reaction:new`.
- [ ] Batasan spam sederhana (*rate limiting* pesan & panjang karakter).
- [ ] Daftar penonton aktif (indikator *online* dan label **Host**).
- [ ] Fitur host dasar: kunci kontrol video (hanya host / semua peserta), keluarkan peserta (*kick*), dan tutup room.
- [ ] UI Flutter: panel chat di bawah video (portrait) dan overlay chat tipis / toggle (landscape), tombol reaksi emoji melayang.

**Target selesai:** Peserta dapat nonton bareng sambil mengirim chat dan emoji tanpa mengganggu pemutaran video.

---

### Tahap 6 — Pengujian, Build Android, & Deployment MVP
**Tujuan:** Aplikasi siap diuji bersama teman di luar lingkungan pengembangan.
- [ ] Pengujian otomatis dasar (unit test backend & test widget penting Flutter).
- [ ] Siapkan workflow GitHub Actions (opsional) untuk cek kode otomatis & build APK debug/release secara cloud.
- [ ] Deploy backend ke layanan cloud ramah pemula (mis. Railway / Render / Fly.io) + database cloud (mis. Neon / Supabase) dengan HTTPS/WSS.
- [ ] Konfigurasi URL produksi di aplikasi Flutter.
- [ ] Buat APK rilis yang ditandatangani (*signed APK*) untuk dipasang di HP Android teman-teman.

**Target selesai:** Aplikasi bisa dipasang di beberapa HP Android dan dipakai nonton bareng lewat internet (bukan hanya jaringan lokal).

---

### Tahap 7 — Pengembangan Lanjutan (Pasca-MVP)
Fitur opsional setelah MVP benar-benar stabil:
- [ ] **Live streaming / upload video sendiri:** Integrasi FFmpeg/HLS, penyimpanan objek (Cloudflare R2 / S3), atau layanan streaming terkelola.
- [ ] **Obrolan suara / video call:** WebRTC / LiveKit agar penonton bisa ngobrol langsung.
- [ ] **Antrean video (Playlist / Queue):** Peserta mengusulkan video berikutnya.
- [ ] **Notifikasi push (FCM):** Pengingat saat teman membuka watch party.
- [ ] **Mode Picture-in-Picture (PiP)** di Android.
- [ ] **Skalabilitas backend:** Redis Adapter untuk Socket.IO jika jumlah room dan pengguna makin besar.

---

## Panduan Singkat untuk Pemula yang Menggunakan HP Android

Karena Anda menggunakan HP Android (tanpa harus langsung punya laptop spesifikasi tinggi):
1. **Pengembangan kode & dokumentasi** bisa kita kerjakan bersama secara bertahap langsung di repository ini.
2. **Pembuatan APK** bisa dilakukan di lingkungan cloud ini atau otomatis lewat GitHub Actions, sehingga HP Anda cukup dipakai untuk **mengunduh, memasang, dan menguji APK**.
3. **Uji coba backend** nantinya bisa menggunakan server cloud (HTTPS) agar HP Anda dapat langsung terhubung ke API & Socket.IO dari mana saja.
4. **Tips hemat waktu:** Jangan langsung mengejar fitur rumit seperti *live camera*, *voice chat*, atau DRM di awal. Fokus selesaikan alur inti: **Login → Buat/Masuk Room → Nonton Sinkron → Chat**.
