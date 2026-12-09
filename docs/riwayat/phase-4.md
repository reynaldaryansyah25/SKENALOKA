# Phase 4 · Persistensi, checkpoint, dan replay

Pengukuran dan daftar berkas berikut mencatat implementasi pada Phase 4. [Kontrak replay dan checkpoint](../teknis/replay.md)

## Reproduksi dan bukti

```powershell
$env:SKENALOKA_GODOT = (Resolve-Path '.tools/godot-4.5.1/*console.exe').Path
.\.venv\Scripts\python.exe -m pytest -q -s backend/tests/test_persistent_runs.py
.\.venv\Scripts\python.exe -m pytest -q -s backend/tests/test_godot_http.py -k checkpoint
.\.venv\Scripts\python.exe -m pytest -q backend/tests
```

Fixture menetapkan seed 42, checkpoint tick 4, intervensi 12, dan horizon 12 tick. Uji memakai database sementara. Pada eksekusi lokal, cabang kontrol tanpa intervensi menghasilkan seluruh state logis yang sama pada tick 16. Stok gudang akhir adalah 4 pada keduanya. Pada percobaan berintervensi, stok akhir A adalah 4 dan B adalah 16. Uji Godot juga membuka kembali berkas SQLite dan memeriksa kedua head setelah klien ditutup. [Fixture eksperimen](../../scenarios/village_food/experiment.json) · [Rekaman tampilan Godot saat replay A tick 4](../evidence/phase-4/replay-a-t4.png)

| Pemeriksaan aktual di Windows | Hasil |
| --- | --- |
| Regresi awal Godot–HTTP Phase 3 sebelum perubahan | 3 lulus, termasuk 30 FPS, 60 FPS dan gangguan transport |
| Suite akhir pada CPython 3.12.10 / SQLite 3.49.1 | 64 lulus, 38,66 detik |
| Suite akhir pada CPython 3.11.15 / SQLite 3.53.1 | 64 lulus, 34,83 detik |
| Ruff 0.16.10 | Lint lulus dan 30 berkas Python sesuai format |
| Godot 4.5.1 | Import dan dua smoke scene lulus. Scene utama memuat 578 mesh. Eksperimen dengan renderer OpenGL Compatibility pada GTX 1650 menghasilkan gambar di atas. |
| Restart proses CLI setelah commit checkpoint | Proses baru mengembalikan world yang sama pada tick 4, keenam agen dan seed 42. Retry checkpoint mengembalikan receipt semula. |

## Berkas implementasi Phase 4

| Lokasi | Berkas baru atau diperbarui |
| --- | --- |
| `backend/src/skenaloka_sim/infrastructure/` | `sqlite_store.py`, `migrations.py` |
| `backend/src/skenaloka_sim/application/` | `session.py`, `branching.py`, `records.py` |
| `backend/src/skenaloka_sim/api/` | `local_server.py`, `inspection.py`, `world_state.py`. Dua modul terakhir meneruskan representasi bersama agar impor Phase 3 tetap tersedia. |
| `contracts/v1/` | `commands.schema.json`, `events.schema.json`, `session.schema.json`, `persistence.schema.json` |
| `apps/desktop/` | `main/main.tscn`, `integration/api_client.gd`, `integration/wire.gd`, `integration/live_world.gd`, `ui/simulation_panel.gd`, `ui/simulation_panel.tscn`, `ui/experiment_panel.gd`, `ui/experiment_panel.tscn`, `tests/smoke_history.gd` beserta UID pada dua skrip baru |
| `backend/tests/` | `test_archive_integrity.py`, `test_persistent_runs.py`, `test_local_api.py`, `test_godot_http.py` |
| Skenario dan panduan | `scenarios/village_food/experiment.json`, `README.md`, `docs/riwayat/phase-3.md`, `docs/teknis/arsitektur.md`, `docs/teknis/replay.md`, `docs/evidence/phase-4/replay-a-t4.png` |

Implementasi menyimpan frame lengkap per tick dan memverifikasi rantai run pada pembacaan arsip. Kapasitas disk dan latensi untuk sesi panjang belum diukur. Skema serta format hash tersedia di [arsitektur penyimpanan](../teknis/arsitektur.md) dan [kontrak persistence v1](../../contracts/v1/persistence.schema.json).
