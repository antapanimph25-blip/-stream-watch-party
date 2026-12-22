# Dokumentasi Arsitektur Aplikasi — Stream & Watch Party

Dokumen ini menjelaskan rancangan teknis aplikasi **Stream & Watch Party** dengan bahasa yang mudah dipahami oleh pemula. Seluruh pilihan teknologi di bawah ini masih berupa **usulan awal** dan dapat disesuaikan setelah Anda menyetujuinya.

---

## 1. Gambaran Umum Sistem

Aplikasi menggunakan arsitektur **Client–Server** dalam satu repository (**monorepo**):
- **Client (`mobile/`)**: Aplikasi Android yang dibangun dengan **Flutter**. Bertugas menampilkan layar, memutar video, mengirim perintah user, dan menampilkan chat/reaksi.
- **Server (`backend/`)**: Server **Node.js + Express + Socket.IO**. Bertugas mengurus akun, daftar room, penyimpanan data, serta menyinkronkan waktu putar video dan chat antar peserta secara real-time.
- **Database**: Menyimpan data permanen seperti pengguna, room, keanggotaan, dan riwayat chat.
- **Sumber Video (MVP)**: Tautan video MP4/HLS legal (mis. video *open-source*/domain publik atau video milik sendiri) yang diputar langsung oleh aplikasi Flutter agar beban bandwidth server Node.js tetap ringan dan murah.

```mermaid
flowchart LR
    subgraph Android["Aplikasi Android (Flutter)"]
        Host["HP Host"]
        Viewer["HP Peserta"]
    end

    subgraph Backend["Backend Server (Node.js)"]
        API["REST API (Express)"]
        WS["Real-Time Server (Socket.IO)"]
        Sync["Room Sync Manager (In-Memory)"]
    end

    subgraph Data["Penyimpanan Data"]
        DB["Database (PostgreSQL / SQLite)"]
        Redis["Redis (Fase Lanjutan)"]
    end

    Video["Sumber Video / CDN (MP4 / HLS)"]

    Host -->|"HTTPS (Auth & Room)"| API
    Viewer -->|"HTTPS (Auth & Room)"| API
    Host <-->|"WebSocket (Play/Pause/Chat)"| WS
    Viewer <-->|"WebSocket (Play/Pause/Chat)"| WS
    API --> DB
    WS --> Sync
    WS --> DB
    Sync -.->|"Opsional saat scale"| Redis
    Host -->|"Streaming Video"| Video
    Viewer -->|"Streaming Video"| Video
```

> **Mengapa video tidak dialirkan lewat server Node.js pada MVP?**  
> Jika semua video melewati server Node.js, server akan cepat lambat dan mahal. Dengan memutar langsung URL MP4/HLS dari CDN/hosting video, server Node.js cukup mengirim pesan teks kecil (*JSON*) seperti `"play di detik 120"` — jauh lebih ringan, murah, dan ramah untuk proyek pemula.

---

## 2. Pilihan Teknologi (Usulan)

| Lapisan | Teknologi Usulan | Alasan Cocok untuk Pemula & Android | Alternatif |
| :--- | :--- | :--- | :--- |
| **Aplikasi Mobile** | Flutter 3.x + Dart | Satu kode untuk Android (bisa diperluas ke iOS/Web), UI mulus, sudah terpasang di environment ini. | React Native |
| **State Management** | Riverpod | Rapi, mudah dites, dan mencegah banyak bug state saat data room berubah real-time. | Provider (lebih sederhana) |
| **Navigasi Mobile** | `go_router` | Mendukung pindah layar & *deep link* kode undangan room. | Navigator bawaan |
| **HTTP Client** | `dio` | Mendukung interceptor token JWT, timeout, dan penanganan error yang rapi. | `http` |
| **Real-Time Mobile** | `socket_io_client` | Pasangan langsung Socket.IO di Node.js, punya fitur *auto-reconnect*. | WebSocket murni |
| **Video Player** | `video_player` + `chewie` | Resmi/populer di Flutter, mendukung MP4 dan HLS di Android. | `media_kit` (fitur lebih berat) |
| **Keamanan Token** | `flutter_secure_storage` | Menyimpan token login dengan aman di Keystore Android. | `shared_preferences` (kurang aman untuk token) |
| **Backend Runtime** | Node.js 22 LTS | Populer, komunitas besar, ekosistem Express & Socket.IO sangat matang. | — |
| **Bahasa Backend** | TypeScript | Membantu menangkap salah ketik/bug lebih awal sebelum dijalankan. | JavaScript (lebih sedikit konfigurasi awal) |
| **REST Framework** | Express | Ringan, mudah dipelajari untuk pemula. | Fastify |
| **Real-Time Server** | Socket.IO | Punya konsep *room* bawaan, *event* jelas, dan *reconnect* otomatis. | `ws` |
| **Validasi Input** | Zod | Memastikan data dari HP (email, judul room, pesan chat) selalu valid. | Joi |
| **Database MVP** | PostgreSQL + Prisma ORM | Terstruktur, aman, Prisma memudahkan baca/tulis database tanpa SQL rumit. | SQLite (paling simpel untuk belajar) |
| **Auth** | JWT + `bcryptjs` | Standar untuk aplikasi mobile, tidak bergantung cookie browser. | Session |

---

## 3. Alur Kerja Fitur Utama

### A. Autentikasi & Masuk Room
1. Pengguna mendaftar atau login lewat REST API (`POST /api/auth/register` / `POST /api/auth/login`).
2. Server mengembalikan `accessToken` (JWT) yang disimpan aman di HP Android.
3. Host membuat room (`POST /api/rooms`) dan mendapat kode unik 6 karakter (mis. `WP7K2M`).
4. Peserta memasukkan kode tersebut untuk bergabung (`POST /api/rooms/:code/join`).
5. Setelah berhasil masuk, aplikasi membuka koneksi Socket.IO dengan membawa token JWT untuk autentikasi.

### B. Mekanisme Sinkronisasi Watch Party (Host-Authoritative)
Agar semua HP menonton di detik yang sama, digunakan pola **Host-Authoritative** (Host menjadi patokan utama, server menjadi penengah waktu):

```mermaid
sequenceDiagram
    participant H as HP Host
    participant S as Server Socket.IO
    participant V as HP Peserta

    H->>S: room:join (roomCode)
    V->>S: room:join (roomCode)
    S-->>V: room:state (videoUrl, isPlaying, positionMs, serverTime)
    Note over V: Peserta menyesuaikan posisi video ke state terbaru

    H->>S: playback:play (positionMs: 45000)
    S->>S: Simpan state room + timestamp server
    S-->>V: playback:updated (isPlaying: true, positionMs: 45000, serverTime)
    Note over V: Hitung selisih waktu (drift). Jika > 1.5 detik, seekTo()

    H->>S: playback:pause (positionMs: 72000)
    S->>S: Simpan state room
    S-->>V: playback:updated (isPlaying: false, positionMs: 72000, serverTime)
    Note over V: Pause video di detik 72

    V->>S: chat:send (text: "Keren banget!")
    S->>S: Validasi + cek rate limit + simpan DB
    S-->>H: chat:new (sender, text, sentAt)
    S-->>V: chat:new (sender, text, sentAt)
```

**Aturan Koreksi Drift (Agar Video Tidak Patah-Patah):**
- Server selalu menyertakan `serverTime` agar posisi target bisa dikompensasi terhadap jeda jaringan.
- Jika selisih posisi HP peserta dengan target `< 1.5 detik`: **biarkan berjalan** supaya pemutaran tetap halus.
- Jika selisih `>= 1.5 detik`: lakukan `seekTo(targetPosition)` secara otomatis.
- Jika peserta sempat kehilangan sinyal seluler dan kembali terhubung (*reconnect*), aplikasi otomatis meminta ulang `room:state`.

---

## 4. Kontrak API & Event Real-Time (Rancangan Awal)

### REST API (`http(s)://<server>/api/...`)
| Method | Endpoint | Fungsi | Akses |
| :--- | :--- | :--- | :--- |
| `GET` | `/health` | Cek apakah server hidup | Publik |
| `POST` | `/api/auth/register` | Daftar akun baru | Publik |
| `POST` | `/api/auth/login` | Login & dapat JWT | Publik |
| `GET` | `/api/auth/me` | Ambil profil pengguna aktif | Login |
| `GET` | `/api/rooms` | Daftar room publik yang aktif | Login |
| `POST` | `/api/rooms` | Buat room baru | Login |
| `GET` | `/api/rooms/:code` | Ambil detail room | Login |
| `POST` | `/api/rooms/:code/join` | Gabung ke room lewat kode | Login |
| `POST` | `/api/rooms/:code/leave` | Keluar dari room | Login |
| `GET` | `/api/rooms/:code/messages` | Ambil riwayat chat room | Anggota room |

### Event Socket.IO
| Arah | Nama Event | Isi Data Utama | Keterangan |
| :--- | :--- | :--- | :--- |
| Client → Server | `room:join` | `{ roomCode }` | Masuk ke kanal real-time room |
| Client → Server | `room:leave` | `{ roomCode }` | Keluar dari kanal real-time room |
| Server → Client | `room:state` | `{ isPlaying, positionMs, videoUrl, playbackRate, serverTime, members }` | Kondisi terbaru room saat join/reconnect |
| Server → Client | `room:members` | `{ members[] }` | Pembaruan daftar penonton online |
| Client → Server | `playback:play` | `{ roomCode, positionMs }` | Host/izinkan mulai putar video |
| Client → Server | `playback:pause` | `{ roomCode, positionMs }` | Host/izinkan jeda video |
| Client → Server | `playback:seek` | `{ roomCode, positionMs }` | Host/izinkan lompat durasi |
| Server → Client | `playback:updated` | `{ isPlaying, positionMs, playbackRate, serverTime, updatedBy }` | Siaran pembaruan pemutaran ke semua anggota |
| Client → Server | `chat:send` | `{ roomCode, content }` | Kirim pesan chat |
| Server → Client | `chat:new` | `{ id, roomCode, user, content, createdAt }` | Pesan chat baru |
| Client → Server | `reaction:send` | `{ roomCode, emoji }` | Kirim reaksi emoji cepat |
| Server → Client | `reaction:new` | `{ emoji, userId, createdAt }` | Tampilkan animasi emoji melayang |
| Server → Client | `room:error` | `{ code, message }` | Pesan kesalahan (mis. bukan host, room penuh) |

---

## 5. Rancangan Database Awal (ERD)

```mermaid
erDiagram
    USER ||--o{ ROOM : hosts
    USER ||--o{ ROOM_MEMBER : joins
    ROOM ||--o{ ROOM_MEMBER : has
    USER ||--o{ CHAT_MESSAGE : sends
    ROOM ||--o{ CHAT_MESSAGE : contains

    USER {
        uuid id PK
        string username UK
        string email UK
        string passwordHash
        string avatarUrl
        datetime createdAt
    }

    ROOM {
        uuid id PK
        string code UK
        string title
        string videoUrl
        uuid hostId FK
        boolean isPrivate
        boolean hostOnlyControl
        string status
        boolean isPlaying
        int lastPositionMs
        datetime stateUpdatedAt
        datetime createdAt
    }

    ROOM_MEMBER {
        uuid id PK
        uuid roomId FK
        uuid userId FK
        string role
        datetime joinedAt
        datetime leftAt
    }

    CHAT_MESSAGE {
        uuid id PK
        uuid roomId FK
        uuid userId FK
        string content
        datetime createdAt
    }
```

---

## 6. Pertimbangan Khusus Android

1. **Koneksi Seluler Tidak Stabil:** Socket.IO dikonfigurasi untuk mencoba menyambung ulang (*auto-reconnect*) dan langsung meminta `room:state` terbaru.
2. **Siklus Hidup Aplikasi (*Lifecycle*):** Jika pengguna pindah ke aplikasi lain atau mengunci layar, aplikasi tetap menyimpan status terakhir dan menyinkronkan ulang saat kembali aktif.
3. **Orientasi Layar:** Mendukung mode *portrait* (video di atas, chat di bawah) dan *landscape* (video layar penuh dengan panel chat opsional).
4. **Ukuran & Performa:** Daftar chat memakai `ListView.builder`, animasi emoji dibatasi agar HP spesifikasi menengah tetap lancar.
5. **Izin Android Minimal:** Di tahap MVP hanya membutuhkan izin `INTERNET` (tidak meminta akses kamera, mikrofon, atau galeri dulu).

---

## 7. Keamanan Dasar

- **Jangan pernah menyimpan password asli:** Gunakan hashing `bcryptjs` / `argon2`.
- **Rahasia di `.env`:** `JWT_SECRET`, `DATABASE_URL`, dan konfigurasi lainnya wajib masuk `.env` (diabaikan oleh `.gitignore`), sedangkan yang masuk Git hanya `.env.example`.
- **Otorisasi sisi server:** Validasi `hostOnlyControl` wajib dicek di backend (bukan hanya menyembunyikan tombol di Flutter).
- **Validasi URL video:** Hanya izinkan skema `https://` (atau `http://` saat mode development lokal) agar mencegah tautan berbahaya.
- **Anti-spam chat:** Batasi panjang pesan (mis. maksimal 300 karakter) dan jeda antar pesan per user (*rate limit*).
- **Produksi wajib HTTPS/WSS:** Agar token login dan pesan chat terenkripsi saat melewati internet.

---

## 8. Strategi Pengembangan Lanjutan (Pasca-MVP)

Saat aplikasi berkembang melebihi 1 server:
- Tambahkan **Redis** dengan `@socket.io/redis-adapter` agar pesan room tersinkronisasi antar beberapa instance server.
- Tambahkan penyimpanan objek (**Cloudflare R2 / AWS S3**) + **FFmpeg** bila ingin mendukung upload video sendiri atau transcoding HLS.
- Gunakan **LiveKit / WebRTC** bila ingin menambah fitur *voice chat*, *video call*, atau *screen sharing* di dalam room.
