# Pengembangan lokal

Jalankan perintah dari akar repositori. Backend memerlukan Python 3.11 atau lebih baru dengan SQLite. CI menguji Python 3.11 dan 3.12. Klien desktop menggunakan Godot Standard 4.5.1 dengan renderer Compatibility.

## Instalasi

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -e "./backend[dev]"
```

Jika Python tersedia sebagai `python`, gunakan perintah tersebut untuk membuat environment. Pasang Godot Standard 4.5.1 atau ekstrak versi Windows ke `.tools/godot-4.5.1/`. Impor `apps/desktop/project.godot` sekali setelah checkout agar Godot membuat cache model dan tekstur. [Godot 4.5.1](https://godotengine.org/download/archive/4.5.1-stable/)

## Menjalankan aplikasi

```powershell
$godot = (Resolve-Path '.tools/godot-4.5.1/*_console.exe').Path
& $godot --headless --path apps/desktop --import
.\.venv\Scripts\python.exe scripts/launch.py
```

Peluncur menjalankan backend pada port lokal yang tersedia dan membuka Project Studio. Untuk lokasi Godot lain, teruskan `--godot "D:\Alat\Godot.exe"`. Untuk melihat tur bengkel, tambahkan `--lihat-budi`.

Untuk menguji kedua proses secara terpisah, jalankan backend di terminal pertama dan klien di terminal kedua. Server mandiri memakai port 8765 secara bawaan.

```powershell
.\.venv\Scripts\python.exe -m skenaloka_sim.api.local_server --seed 42
```

```powershell
& '.\.tools\godot-4.5.1\Godot_v4.5.1-stable_win64_console.exe' --path apps/desktop
```

## Menjalankan simulasi lewat CLI

```powershell
.\.venv\Scripts\python.exe -m skenaloka_sim --seed 42 --ticks 200
.\.venv\Scripts\python.exe -m skenaloka_sim --seed 42 --ticks 1 --inspect warga-01
.\.venv\Scripts\python.exe -m skenaloka_sim --seed 42 --ticks 2 --trace
```

Setiap perintah dimulai dari keadaan awal. Ringkasan menampilkan hasil tindakan per warga. Opsi `--inspect` memperlihatkan satu keputusan, dan `--trace` menghasilkan JSON per warga per tick.

## Uji Godot

```powershell
$env:SKENALOKA_GODOT = (Resolve-Path '.tools/godot-4.5.1/*_console.exe').Path
& $env:SKENALOKA_GODOT --headless --path apps/desktop --import
& $env:SKENALOKA_GODOT --headless --path apps/desktop --script res://tests/smoke_main.gd
& $env:SKENALOKA_GODOT --headless --path apps/desktop --fixed-fps 60 --script res://tests/smoke_village.gd
.\.venv\Scripts\python.exe -m pytest -q backend/tests
.\.venv\Scripts\python.exe -m ruff check backend scripts
.\.venv\Scripts\python.exe -m ruff format --check backend scripts
```

Variabel `SKENALOKA_GODOT` mengaktifkan pengujian desktop yang menjalankan server lokal dan database sementara. Suite juga memeriksa aturan domain, kontrak JSON, persistensi, replay, dan eksperimen A/B. [Arsitektur](arsitektur.md) · [Membangun paket Windows](rilis.md)
