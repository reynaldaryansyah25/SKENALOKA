# Bukti penerimaan Phase 5

## Lingkungan dan metode

Pengujian dilakukan di Windows 11 Home Single Language pada Intel Core i5-10300H, RAM sekitar 16 GiB terpasang, dan NVIDIA GeForce GTX 1650 4096 MiB dengan driver 610.91. Godot Standard 4.5.1 memakai OpenGL Compatibility. Tes regresi berjalan dengan CPython 3.11.15 dan 3.12.10. Berkas tes dan fixture terpisah dari database pengguna.

Sebelum perubahan, 64 tes lulus dengan `SKENALOKA_GODOT` diaktifkan. Ini mencakup koneksi loopback, gerak warga pada 30/60 FPS, timeout dan retry, checkpoint, restore, replay, serta cabang A/B.

| Pemeriksaan akhir lokal | Hasil |
| --- | --- |
| CPython 3.12.10 / SQLite 3.49.1, dengan enam uji Godot–HTTP | 72 lulus dalam 56,58 detik |
| CPython 3.11.15 / SQLite 3.53.1, dengan enam uji Godot–HTTP | 72 lulus dalam 39,65 detik |
| Ruff 0.16.10 | Lint lulus, 38 file Python sesuai format |
| Import dan pemeriksaan scene | Godot 4.5.1 memuat 578 mesh. Smoke desa memeriksa graf 11 simpul/10 ruas, kamera, collision, animasi, dan rute. |
| Kit Windows | Validasi dua pembukaan dari ZIP dengan `python -I -S` dan hasil `integrity_check=ok` |

## Bukti perilaku

- Studio membaca data SQLite, membuat proyek dari template, menyimpan nama dan waktu, serta membuka kembali run tersimpan. Tes migrasi membuat arsip berstruktur v1, membukanya pada skema 2, lalu membandingkan world, ID proyek, dan hash snapshot asal.
- Uji metrik menjalankan aturan domain sebagai referensi independen, lalu membandingkan hasilnya dengan query analytics dari arsip. Tes mencakup tick kosong, tindakan ditolak, filter warga, halaman timeline, head berbeda, dan intervensi setelah horizon bersama. Pembacaan mempertahankan world, versi, dan penghitung write SQLite.
- Uji Godot memicu 503, memulihkan Studio, membuka desa enam warga, memilih Inspector dan Eksperimen, membaca line chart/bar chart, lalu membuka satu decision trace dalam replay 3D. Head serta versi live tetap sama sepanjang navigasi yang diuji.
- Kedua ukuran layar diperiksa melalui batas kontrol dan renderer nyata. [Studio 1280×720](../evidence/phase-5/studio-1280.png) · [Grafik 1280×720](../evidence/phase-5/perbandingan-1280.png) · [Studio 1920×1080](../evidence/phase-5/studio-1920.png) · [Grafik 1920×1080](../evidence/phase-5/perbandingan-1920.png)
- Video mengambil sampel viewport Godot saat navigasi dan menyandikannya menjadi MP4 10 FPS. [Demo Studio → Analytics → replay](../evidence/phase-5/studio-analytics.mp4)

## Profil referensi

| Pengukuran | Nilai aktual | Kondisi |
| --- | ---: | --- |
| Tick domain Python | 0,783 ms | Median 100 panggilan `step`, enam agen |
| Tick beserta commit SQLite | 7,627 ms | Median 100 perintah Step, tanda terima dan log lengkap |
| GET live | 3,562 ms | Median 15 permintaan baru HTTP lokal, termasuk pembacaan dan dekode JSON |
| Overview / perbandingan A/B | 21,621 / 43,237 ms | Median 15 permintaan per endpoint, run seed 42 pada tick 16 |
| FPS dunia 1280×720 | 237,7 FPS | Sampel 4 detik setelah pemanasan 1,5 detik, VSync dan pembatas FPS dilepas. Dunia dalam Play dan tick bergerak dari 17 ke 21. |
| Working set proses Godot | 259,4 MiB | Satu pembacaan Windows sesudah sampel Play |
| Alokasi video / memori statis yang dilaporkan Godot | 31,5 / 51,6 MiB | Monitor alokasi engine pada akhir sampel |
| Studio siap / masuk dunia tersimpan / Analytics lengkap | 205 / 160 / 214 ms | Satu alur 720p. Studio termasuk satu kegagalan baca yang disengaja dan percobaan ulang. Analytics menunggu overview, timeline, serta pasangan A/B. |
| Studio siap / masuk dunia / Analytics lengkap pada 1080p | 214 / 176 / 156 ms | Satu alur fullscreen 1920×1080 dengan renderer GTX 1650 |

Angka FPS adalah rata-rata frame per waktu dinding pada kamera dan desa pengujian. Latensi dashboard merupakan sampel alur UI, sedangkan latensi HTTP merupakan median. Belum ada pengukuran sesi berjam-jam, persentil frame terburuk, atau model desa dengan jumlah warga lebih besar.

## Reproduksi lokal

```powershell
$env:SKENALOKA_GODOT = (Resolve-Path '.tools/godot-4.5.1/*console.exe').Path
.\.venv\Scripts\python.exe -m pytest -q backend/tests
.\.venv\Scripts\python.exe -m ruff check backend scripts
.\.venv\Scripts\python.exe -m ruff format --check backend scripts
.\.venv\Scripts\python.exe scripts/profile_local.py
```

Untuk merender screenshot dan mengukur FPS, isi `SKENALOKA_DASH_CAPTURE` dengan direktori keluaran yang ada, lalu jalankan `python -m pytest -q -s backend/tests/test_godot_http.py -k studio`. Tanpa variabel tersebut, suite menjalankan smoke test headless. Untuk memeriksa ZIP, gunakan `scripts/verify_candidate.py` dengan path arsip. Alat ini mengekstraknya ke direktori sementara, membuat fixture dari kit, lalu memulai dan menutup desktop dua kali dengan Python terisolasi (`-I -S`). Setiap penutupan diikuti `PRAGMA integrity_check` serta pembacaan ketiga head.

## Perubahan repositori

| Lokasi | Berkas dan tanggung jawab |
| --- | --- |
| `backend/src/skenaloka_sim/` | `application/metrics.py`, `application/session.py`, `api/local_server.py`, `infrastructure/migrations.py`, `infrastructure/sqlite_store.py` untuk katalog, transaksi proyek, analytics dan API |
| `contracts/v1/` | `dashboard.schema.json`, `commands.schema.json`, `session.schema.json` |
| `apps/desktop/` | `project.godot`, `export_presets.cfg`, `main/desktop.{gd,tscn}`, `integration/dashboard_{api,wire}.gd`, `integration/{api_client,live_world}.gd`, `ui/project_studio/studio.{gd,tscn}`, `ui/simulation_analytics/analytics.{gd,tscn}`, `ui/components/{desktop_theme.tres,metric_chart.gd}`, `ui/simulation_panel.{gd,tscn}`, serta UID yang dihasilkan Godot |
| QA | `backend/tests/test_{studio,metrics,local_api,archive_integrity,godot_http}.py` dan `apps/desktop/tests/smoke_{dashboard,main,live,history}.gd`. Smoke lama tetap membuka scene desa secara eksplisit. Smoke baru membuka scene masuk aplikasi. |
| Run dan distribusi | `scripts/launch.py`, `demo.py`, `profile_local.py`, `build_candidate.py`, `verify_candidate.py`, `engine_notices.gd`, `smoke_release.gd`, `ruff.toml`, `.github/workflows/python.yml` |
| Panduan dan bukti | `README.md`, `docs/produk/PRD.md`, `architecture.md`, `replay.md`, `analytics.md`, `assets.md`, `release.md`, `verification-phase5.md`, `docs/evidence/phase-5/` |

[Skema dan keputusan arsitektur](../teknis/arsitektur.md) · [Catatan rilis dan known issues](../teknis/rilis.md)
