# -stream-watch-party
Social Streaming and Watch Party App

## Dokumentasi Proyek
- [ROADMAP.md](ROADMAP.md) — Peta jalan pengembangan bertahap (Tahap 0–7)
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — Arsitektur sistem, API, Socket.IO, dan keamanan dasar
- [docs/FOLDER_STRUCTURE.md](docs/FOLDER_STRUCTURE.md) — Rancangan struktur folder Flutter & Node.js
- [docs/SETUP.md](docs/SETUP.md) — Panduan instalasi, konfigurasi `.env.example`, dan pengujian

## Stack yang Disepakati
- **Mobile (Android):** Flutter + Riverpod + Dio (MVP video publik & legal MP4/HLS)
- **Backend:** Node.js + Express + TypeScript
- **Database:** PostgreSQL Cloud Neon + Prisma ORM (konfigurasi awal siap; belum ada migrasi produksi)
