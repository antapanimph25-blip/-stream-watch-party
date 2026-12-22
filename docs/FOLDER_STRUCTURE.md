# Rancangan Struktur Folder — Flutter & Node.js

Repository ini dirancang sebagai **monorepo** (satu repository berisi aplikasi Android dan server backend sekaligus) agar pemula lebih mudah mengelola kode, dokumentasi, dan perubahan antar fitur di satu tempat.

> **Catatan:** Struktur di bawah ini masih berupa **rancangan (blueprint)**. Folder `mobile/` dan `backend/` **belum dibuat** sampai Anda menyetujuinya.

---

## 1. Struktur Tingkat Atas (Root Repository)

```text
-stream-watch-party/
├── README.md                  # Deskripsi singkat proyek (sudah ada)
├── ROADMAP.md                 # Peta jalan pengembangan bertahap
├── .gitignore                 # Daftar file yang tidak boleh di-commit (akan dibuat di Tahap 1)
├── docs/                      # Semua dokumentasi teknis & panduan
│   ├── ARCHITECTURE.md        # Desain sistem, API, Socket.IO, ERD, keamanan
│   └── FOLDER_STRUCTURE.md    # Dokumen ini
├── mobile/                    # Aplikasi Android (Flutter) — dibuat di Tahap 1
├── backend/                   # Server API & Real-time (Node.js) — dibuat di Tahap 1
└── .github/                   # Opsional (Tahap 6): Workflow otomatis GitHub Actions
    └── workflows/
        ├── backend-ci.yml     # Cek lint/build/test backend
        └── mobile-apk.yml     # Build APK debug/release Android otomatis di cloud
```

---

## 2. Struktur Folder Flutter (`mobile/`)

Menggunakan pendekatan **feature-first** (kode dikelompokkan berdasarkan fitur, bukan hanya jenis file) agar mudah dicari saat aplikasi mulai besar.

```text
mobile/
├── pubspec.yaml                       # Daftar package & aset Flutter
├── analysis_options.yaml              # Aturan kerapian kode Dart (lint)
├── android/                           # Konfigurasi native Android (dibuat otomatis oleh Flutter)
├── assets/
│   ├── images/                        # Logo, ilustrasi kosong, placeholder poster
│   └── icons/                         # Ikon kustom (bila perlu)
├── lib/
│   ├── main.dart                      # Titik awal aplikasi (bootstrap & ProviderScope)
│   ├── app.dart                       # Konfigurasi MaterialApp.router, tema, bahasa
│   ├── core/                          # Komponen umum yang dipakai banyak fitur
│   │   ├── config/
│   │   │   └── app_env.dart           # Alamat API & WebSocket (dev/staging/prod)
│   │   ├── constants/
│   │   │   ├── api_endpoints.dart     # Daftar path REST API
│   │   │   └── socket_events.dart     # Konstanta nama event Socket.IO
│   │   ├── network/
│   │   │   ├── dio_client.dart        # Konfigurasi Dio + interceptor JWT
│   │   │   └── socket_service.dart    # Koneksi, auto-reconnect, & wrapper Socket.IO
│   │   ├── router/
│   │   │   └── app_router.dart        # Pengaturan rute layar (go_router)
│   │   ├── storage/
│   │   │   └── token_storage.dart     # Simpan/baca JWT secara aman
│   │   ├── theme/
│   │   │   ├── app_colors.dart        # Palet warna (mode gelap nyaman untuk nonton)
│   │   │   └── app_theme.dart         # Tema Material 3
│   │   ├── utils/
│   │   │   ├── duration_formatter.dart # Format detik ke mm:ss / hh:mm:ss
│   │   │   └── validators.dart        # Validasi email, password, URL video, kode room
│   │   └── widgets/                   # Komponen UI bersama (tombol, loading, error view)
│   └── features/
│       ├── auth/                      # Fitur daftar, login, logout, sesi pengguna
│       │   ├── data/
│       │   │   ├── auth_api.dart
│       │   │   └── auth_repository.dart
│       │   ├── domain/
│       │   │   └── user_model.dart
│       │   └── presentation/
│       │       ├── auth_controller.dart
│       │       ├── splash_screen.dart
│       │       ├── login_screen.dart
│       │       └── register_screen.dart
│       ├── home/                      # Beranda: daftar room publik & gabung cepat
│       │   ├── data/
│       │   │   └── home_repository.dart
│       │   └── presentation/
│       │       ├── home_screen.dart
│       │       └── widgets/
│       │           ├── room_card.dart
│       │           └── join_by_code_sheet.dart
│       ├── room/                      # Fitur inti Watch Party
│       │   ├── data/
│       │   │   ├── room_api.dart
│       │   │   └── room_repository.dart
│       │   ├── domain/
│       │   │   ├── room_model.dart
│       │   │   ├── room_member_model.dart
│       │   │   └── playback_state_model.dart
│       │   └── presentation/
│       │       ├── create_room_screen.dart
│       │       ├── watch_party_screen.dart
│       │       ├── watch_party_controller.dart  # Logika sync play/pause/seek & drift
│       │       └── widgets/
│       │           ├── synced_video_player.dart
│       │           ├── members_bottom_sheet.dart
│       │           └── host_controls_bar.dart
│       ├── chat/                      # Fitur chat & reaksi emoji di dalam room
│       │   ├── data/
│       │   │   └── chat_repository.dart
│       │   ├── domain/
│       │   │   ├── chat_message_model.dart
│       │   │   └── reaction_event_model.dart
│       │   └── presentation/
│       │       ├── chat_controller.dart
│       │       └── widgets/
│       │           ├── chat_panel.dart
│       │           ├── message_bubble.dart
│       │           └── reaction_overlay.dart
│       └── profile/                   # Halaman profil & pengaturan dasar
│           └── presentation/
│               └── profile_screen.dart
└── test/                              # Pengujian otomatis Flutter
    ├── core/
    │   └── duration_formatter_test.dart
    └── features/
        └── room/
            └── sync_logic_test.dart
```

**Penjelasan singkat pola per fitur (`data` / `domain` / `presentation`):**
- `domain/`: Bentuk data (model), mis. struktur `Room` atau `ChatMessage`.
- `data/`: Komunikasi ke luar (REST API, Socket.IO, storage lokal).
- `presentation/`: Tampilan layar (`*_screen.dart`), komponen kecil (`widgets/`), dan pengatur state (`*_controller.dart`).

---

## 3. Struktur Folder Node.js (`backend/`)

Menggunakan pola berlapis sederhana (**module-based**) dengan TypeScript (atau bisa disesuaikan ke JavaScript jika Anda memilih opsi yang lebih ringan di awal).

```text
backend/
├── package.json                       # Daftar package & script (dev, build, test, migrate)
├── tsconfig.json                      # Konfigurasi TypeScript
├── .env.example                       # Contoh variabel lingkungan (tanpa rahasia asli)
├── prisma/
│   ├── schema.prisma                  # Skema tabel database (User, Room, Member, Chat)
│   └── migrations/                    # Riwayat perubahan struktur database
├── src/
│   ├── server.ts                      # Titik awal: jalankan HTTP server + Socket.IO
│   ├── app.ts                         # Konfigurasi Express (CORS, JSON, route, error handler)
│   ├── config/
│   │   ├── env.ts                     # Baca & validasi variabel .env dengan Zod
│   │   ├── logger.ts                  # Pencatat log yang rapi
│   │   └── prisma.ts                  # Instance koneksi database (Prisma Client)
│   ├── middleware/
│   │   ├── auth.middleware.ts         # Verifikasi token JWT untuk REST API
│   │   ├── error.middleware.ts        # Format error JSON yang konsisten
│   │   ├── rate-limit.middleware.ts   # Batasi request berlebih (anti-spam)
│   │   └── validate.middleware.ts     # Validasi body/params request dengan Zod
│   ├── modules/
│   │   ├── health/
│   │   │   └── health.routes.ts       # GET /health
│   │   ├── auth/
│   │   │   ├── auth.routes.ts         # Daftar endpoint auth
│   │   │   ├── auth.controller.ts     # Terima request & kirim response
│   │   │   ├── auth.service.ts        # Logika register, login, hash password, JWT
│   │   │   └── auth.schema.ts         # Skema validasi Zod
│   │   ├── rooms/
│   │   │   ├── room.routes.ts         # Endpoint buat/list/detail/join/leave room
│   │   │   ├── room.controller.ts
│   │   │   ├── room.service.ts        # Logika kode unik, hak akses host, member
│   │   │   └── room.schema.ts
│   │   └── chat/
│   │       ├── chat.routes.ts         # Endpoint ambil riwayat pesan room
│   │       ├── chat.service.ts        # Simpan & ambil pesan dari database
│   │       └── chat.schema.ts
│   ├── realtime/                      # Semua logika WebSocket / Socket.IO
│   │   ├── socket.ts                  # Inisialisasi Socket.IO & auth handshake JWT
│   │   ├── room-state.store.ts        # Penyimpanan sementara state playback & user online
│   │   └── handlers/
│   │       ├── room.handler.ts        # Event room:join, room:leave, room:state
│   │       ├── playback.handler.ts    # Event playback:play, pause, seek
│   │       ├── chat.handler.ts        # Event chat:send & rate limit pesan
│   │       └── reaction.handler.ts    # Event reaction:send
│   └── utils/
│       ├── app-error.ts               # Helper class error (400, 401, 403, 404)
│       ├── generate-room-code.ts      # Pembuat kode room 6 karakter acak
│       └── url-validator.ts           # Validasi URL video aman
└── tests/                             # Pengujian otomatis backend
    ├── health.test.ts
    └── room-code.test.ts
```

---

## 4. Konvensi Penamaan File

| Bagian | Gaya Penamaan | Contoh |
| :--- | :--- | :--- |
| File Flutter / Dart | `snake_case.dart` | `watch_party_screen.dart` |
| Class Dart & TypeScript | `PascalCase` | `WatchPartyController`, `RoomService` |
| File Backend Node.js | `kebab-case.<peran>.ts` | `room.service.ts`, `auth.middleware.ts` |
| Nama Event Socket.IO | `domain:aksi` | `playback:pause`, `chat:new` |
| Variabel Lingkungan | `UPPER_SNAKE_CASE` | `JWT_SECRET`, `DATABASE_URL` |

---

## 5. Cara Mengikuti Struktur Ini Tanpa Kewalahan

Saat mulai coding nanti, kita **tidak perlu langsung membuat semua file di atas**. Kita hanya membuat file yang dibutuhkan pada tahap yang sedang dikerjakan:
- **Tahap 1:** Hanya `backend/src/server.ts`, `app.ts`, `health.routes.ts`, dan kerangka awal `mobile/`.
- **Tahap 2:** Tambah modul `auth/` dan layar login/register.
- **Tahap 3:** Tambah modul `rooms/` dan layar beranda/room.
- **Tahap 4:** Tambah `realtime/` (playback) dan `synced_video_player.dart`.
- **Tahap 5:** Tambah modul `chat/` dan reaksi emoji.
