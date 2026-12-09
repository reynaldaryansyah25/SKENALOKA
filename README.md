# SKENALOKA Genesis 3D

SKENALOKA adalah aplikasi desktop untuk mengamati enam warga Desa Lembah dan menguji perubahan pada simulasi mereka. Godot menampilkan desa dalam 3D. Python menjalankan keputusan warga, dan SQLite menyimpan proyek, riwayat, serta cabang eksperimen.

![Desa Lembah dilihat dari kamera taktis](docs/evidence/penataan-ui/dunia.png)

## Menjalankan aplikasi

**Dari paket Windows.** Ekstrak ZIP, buka folder **Skenaloka**, lalu klik **Mulai Skenaloka.cmd**. Pilih proyek di **Project Studio** dan tekan **Masuk ke dunia 3D**. Klik warga untuk melihat profil dan aktivitasnya. [Panduan Windows](docs/panduan/windows.md)

**Dari kode sumber.** Setelah Python dan Godot tersedia, jalankan perintah berikut dari akar repositori. [Instalasi dan pengujian](docs/teknis/pengembangan.md)

```powershell
.\.venv\Scripts\python.exe scripts/launch.py
```

## Isi repositori

| Lokasi | Isi |
| --- | --- |
| `apps/desktop/` | Proyek Godot, antarmuka, kamera, model warga, lingkungan, dan uji adegan |
| `backend/` | Mesin simulasi, API lokal, penyimpanan SQLite, dan pengujian Python |
| `contracts/v1/` | Skema JSON untuk komunikasi antara aplikasi dan mesin simulasi |
| `scenarios/` | Skenario Desa Lembah dan pengaturan eksperimen |
| `assets/` | Foto acuan, pose, profil desain, dan gambar untuk pembuatan material |
| `scripts/` | Peluncur, alat build dan verifikasi, generator demo, serta alat produksi aset |
| `docs/` | Panduan, dokumentasi teknis, persyaratan produk, riset, dan arsip pengujian |
| `dist/` | ZIP dan hasil ekstraksi paket Windows lokal |

[Pusat dokumentasi](docs/README.md) · [Menjelajahi desa](docs/panduan/desa.md) · [Membandingkan dua simulasi](docs/panduan/eksperimen.md)
