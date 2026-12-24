# Panduan Deploy Balay Rust (`balay-api-rs` & `balay-core`)

> Shared hosting may not support a persistent Rust service. Use a VPS or container host for the Rust API.

## 1. Pilihan Hosting untuk `balay-api-rs` (Backend Rust)
- **Hostinger VPS** (KVM 1/2 Ubuntu 24.04): upload folder `balay_rust/`, salin `deploy/.env.example` → `deploy/.env`, isi `DATABASE_URL` & `AI_API_KEY` baru, lalu jalankan:
  ```bash
  cd balay_rust/deploy
  docker compose up -d --build
  ```
  Lalu pasang `nginx-balay.conf` + SSL (`certbot --nginx`) dan arahkan subdomain `api.domainkamu.com`.
- **Alternatif tanpa VPS (`systemd`)**: build `cargo build --release --bin balay-api-rs` di Linux, salin binary ke `/opt/balay/`, dan aktifkan `balay-api.service`.
- **Kompatibilitas Penuh**: `balay-api-rs` memakai skema tabel MySQL yang sama persis dengan PHP v11 dan mendukung hash password PHP `$2y$` secara otomatis, sehingga semua akun lama tetap bisa login!
- **Endpoint Real-Time Baru**: `GET /api/ws?token=<SESSION_TOKEN>` (WebSocket push untuk panggilan masuk & pesan instan!).

## 2. Engine `balay-core` (Android `.so` & WebAssembly `.wasm`)
`crates/balay-core` berjalan lokal **tanpa server** dan sudah mendukung:
- Filter anti-drift & anti-teleport GPS + jarak Haversine + penyederhanaan rute **Douglas-Peucker**
- Kalkulator gizi, **gula (gram & sendok teh)**, natrium, glikemik, dan skor sehat
- Kalender berulang (`Sen–Jum`, `Setiap hari`, dll.)
- Parser perintah bot `@balay`
- Ekspor C ABI (`extern "C"`) untuk Android `libbalay_core.so` & WebAssembly `balay_core.wasm`
