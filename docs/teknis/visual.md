# Produksi dan pemeriksaan visual

Godot memuat enam model berkulit dengan 47 tulang per warga. Python menentukan lokasi, tindakan, dan waktu simulasi. Klien memakai keadaan tersebut untuk memilih pose, menggerakkan jari ke benda kerja, dan menerangi desa. Saat replay dijeda, warga tetap memperagakan tindakan pada tick yang dipilih.

## Model dan potret

| Berkas atau folder | Fungsi |
| --- | --- |
| `assets/karakter/<nama>/` | Potret, siluet, pose kerja, dan arahan watak untuk pembuatan model. |
| `scripts/art/build_budi.py` | Membangun satu GLB dari aset dasar MakeHuman dan foto warga. Nama folder potret menentukan warga yang dibangun. |
| `scripts/art/portrait_fit.py`, `hair_cards.py`, `fingernails.py`, `resident_clothing.py` | Penyesuaian bentuk wajah, helai rambut, kuku, dan panel pakaian. |
| `apps/desktop/agents/residents/catalog.gd` | Memasangkan ID warga dengan model dan potret yang digunakan inspektor. |
| `scripts/art/render_profiles.gd` | Merender potret persegi dari model yang sama dalam pencahayaan studio. |

Contoh berikut memakai sumber MakeHuman lokal di `.tools/visual` dan environment produksi aset dengan Pillow, NumPy, dan SciPy. Jalankan dari akar repositori. Sesudah membangun model, impor GLB sebelum merender potret, lalu impor hasil potret sebelum membuat paket.

```powershell
.\.tools\mesh-build\Scripts\python.exe scripts/art/build_budi.py .tools/visual assets/karakter/budi/potret.webp apps/desktop/agents/budi/budi.glb
$godot = (Resolve-Path '.tools/godot-4.5.1/*_console.exe').Path
& $godot --headless --path apps/desktop --import
& $godot --path apps/desktop --script (Resolve-Path scripts/art/render_profiles.gd).Path
& $godot --headless --path apps/desktop --import
```

## Desa dan waktu

`apps/desktop/world/village/` berisi denah, rumah, vegetasi, material, dan pencahayaan. Sembilan rumah memiliki variasi letak pintu, lebar teras, bentuk atap, dan fasad. Rumah Gerbang memakai atap limasan serta ventilasi terakota. Rumah Pematang memakai gedek di atas kaki dinding kapur. Waktu model berawal pukul 06.30. Pada interval lima menit, tick 0, 66, 129, dan 156 mewakili pukul 06.30, 12.00, 17.15, dan 19.30.

## Memeriksa hasil

- Periksa identitas warga dari sudut yang sebanding. Bayangan desa berubah menurut lokasi dan waktu. Garis rambut di pelipis dan jatuhnya kain di siku masih memperlihatkan perbedaan terhadap foto. [Wajah dan profil](../evidence/detail-warga-desa/wajah-dan-profil.jpg) · [Busana](../evidence/detail-warga-desa/busana.jpg)
- Periksa pose sepanjang siklus kerja. Pengujian mengukur pijakan dan jarak ke target. Pada Budi, Dewi, dan Agus, pengujian juga memeriksa sendi distal jari terhadap benda yang ditangani. Tekanan kulit pada benda dinilai melalui gambar. [Tangan](../evidence/detail-warga-desa/tangan.jpg)
- Bandingkan bentuk atap, skala pohon, serta keterbacaan jalan dari satu posisi kamera. [Rumah dan pepohonan](../evidence/detail-warga-desa/rumah-dan-pohon.jpg)

Untuk mengambil gambar baru, siapkan Godot seperti pada panduan pengembangan. Jalankan dari akar repositori.

```powershell
$env:SKENALOKA_GODOT = (Resolve-Path '.tools/godot-4.5.1/*_console.exe').Path
$env:SKENALOKA_CAST_DIR = (New-Item -Force -ItemType Directory '.tools/review/warga').FullName
.\.venv\Scripts\python.exe -m pytest -s backend/tests/test_godot_http.py -k resident_rigs
```

Tes menggunakan database sementara, meninjau empat waktu, mengambil potret pada jeda aktivitas, serta memeriksa kontak dan pemilihan objek. Untuk menyusun lembar pembanding dengan `scripts/art/visual_evidence.py`, berikan folder tangkapan warga, folder tangkapan dashboard yang memuat `perbandingan-1280.png`, dan direktori keluaran. Rekaman serta pengukuran terdahulu tersedia dalam [arsip pemeriksaan visual](../evidence/visual-dokumenter/verifikasi.md). [Sumber aset dan lisensi](aset.md) · [Pengujian paket](rilis.md)
