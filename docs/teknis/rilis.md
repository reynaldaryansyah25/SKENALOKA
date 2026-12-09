# Membangun paket Windows

Gunakan checkout dengan environment Python aktif dan Godot Standard 4.5.1 x64. Builder memerlukan executable GUI Godot untuk paket distribusi. Wrapper `_console.exe` digunakan saat menjalankan uji pengembangan. [Menyiapkan lingkungan](pengembangan.md)

## Build dan verifikasi

```powershell
$zip = 'dist/Skenaloka-Desa-Lembah-Visual-win64.zip'
.\.venv\Scripts\python.exe scripts/build_candidate.py --godot '.tools/godot-4.5.1/Godot_v4.5.1-stable_win64.exe' --output $zip
.\.venv\Scripts\python.exe scripts/verify_candidate.py $zip
```

Builder mengimpor proyek desktop dan mengekspor `Skenaloka.pck`. ZIP menyertakan mesin Godot dengan pemberitahuan lisensinya, backend Python, kontrak, skenario, panduan pengguna, asal aset, dan perbandingan visual yang ditautkan panduan. Opsi `--output` menentukan nama ZIP. Jika dihilangkan, builder memakai versi dari `project.godot`.

Verifikator mengekstrak ZIP ke direktori sementara, membuat proyek demonstrasi A/B, dan membuka Studio, desa, serta Analytics dua kali. Setelah setiap pembukaan, verifikator memeriksa integritas SQLite serta tick ketiga run. Pemeriksaan terakhir menjalankan tur bengkel dan menguji kamera potret.

## Memeriksa tampilan hasil ekspor

Tetapkan `SKENALOKA_PACKED_CAPTURE` ke direktori kosong yang sudah ada sebelum menjalankan verifikator. Godot akan menyimpan gambar Studio, desa, Analytics, dan tur Budi di sana.

Paket ini menggunakan Python milik pengguna. Distribusi lokal berupa ZIP Windows x64 tanpa tanda tangan digital. [Panduan pengguna Windows](../panduan/windows.md) · [Sumber dan lisensi aset](aset.md) · [Hasil pengujian Phase 5](../riwayat/verification-phase5.md)
