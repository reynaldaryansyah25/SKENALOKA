# Memulai di Windows

Paket memerlukan Windows x64 dan Python 3.11 atau lebih baru dengan SQLite. Godot, model 3D, tekstur, dan mesin simulasi sudah tersedia dalam ZIP.

## Membuka Desa Lembah

1. Ekstrak seluruh ZIP ke folder yang dapat Anda tulis.
2. Buka folder **Skenaloka**, lalu klik **Mulai Skenaloka.cmd**. Peluncur mencari Python melalui `py`, `python`, atau instalasi pengguna di `%LOCALAPPDATA%\Programs\Python`.
3. Tunggu hingga **Python terhubung** muncul di Project Studio. Pilih proyek lokal atau tekan **Buat proyek** untuk memulai simulasi baru.
4. Tekan **Masuk ke dunia 3D**. Untuk melihat contoh pekerjaan warga di bengkel, buka **Lihat Budi.cmd** dari folder yang sama. Tur memakai sesi sementara tersendiri.

[Menjelajahi desa](desa.md) · [Membaca hasil simulasi](studio-analytics.md)

## Data proyek

SQLite menyimpan proyek, checkpoint, dan riwayat di `%LOCALAPPDATA%\Skenaloka\desa-lembah.sqlite3`. Menutup jendela aplikasi juga menutup server lokalnya. Saat dibuka kembali, proyek melanjutkan data tersimpan dalam keadaan dijeda.

Untuk membuat cadangan, tutup aplikasi lalu salin berkas database. Untuk memakai pustaka terpisah, buka PowerShell di folder **Skenaloka** dan jalankan peluncur dengan lokasi pilihan.

```powershell
& '.\Mulai Skenaloka.cmd' --db 'D:\Data\skenaloka-eksperimen.sqlite3'
```
