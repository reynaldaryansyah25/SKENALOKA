# Warung Sari dan Budi di Godot

## Melihat hasil di Windows

Dari root repo jalankan perintah berikut. Launcher membuka scene utama desktop dengan backend Python di loopback, memilih proyek contoh sementara dan mengirim dua perintah Step. Pada seed 42, warga mekanik `warga-04` sedang bekerja di bengkel pada tick 2. Menutup jendela mengakhiri contoh ini. Peluncuran biasa tetap membuka Project Studio dan menyimpan proyek pengguna ke SQLite.

```powershell
.\.venv\Scripts\python.exe scripts/launch.py --lihat-budi
```

Pada kit pratinjau yang telah diekstrak, jalankan **Lihat Budi.cmd** dengan Python 3.11+ terpasang. Setelah tur, tekan **P** untuk mendekati kepala. Seret dengan tombol kanan untuk melihat pelipis, profil dan tengkuk. Roda mouse mengatur jarak. **B** mengulang tur atap–bengkel, **T** beralih kamera taktis/jelajah, dan **F** mengikuti warga pilihan. Klik Budi atau bangunan Warung Sari untuk membuka inspektor. Tombol Step, Replay dan Live menggunakan backend yang sama seperti saat masuk melalui Studio.

## Bukti dari viewport

| Yang diperiksa | Berkas |
| --- | --- |
| Kemiripan saat diam | [Potret acuan dan Godot pada tinggi kamera yang dipadankan](../evidence/warung/wajah-acuan-godot.jpg) · [Depan, tiga perempat, profil dan tengkuk](../evidence/warung/wajah-sudut.jpg) |
| Wajah dari semua sisi | [Orbit dekat dalam mode Potret](../evidence/warung/orbit-wajah.mp4) |
| Atap, jalan, tangan dan alat | [Perbandingan dengan acuan asli](../evidence/warung/jalan-acuan-godot.jpg) · [Tur kontinu saat Budi bekerja](../evidence/warung/atap-ke-budi.mp4) · [Kontak tangan pada roda dan kunci](../evidence/warung/kontak.png) |
| Seleksi dan keadaan awal | [Inspektor Budi](../evidence/warung/inspektor-budi.png) · [Inspektor Warung Sari](../evidence/warung/inspektor-warung.png) · [Viewport sebelum perubahan](../evidence/warung/sebelum.png) |

Tur kerja direkam pada tick 2. Untuk membandingkan wajah dengan foto, pengujian membuka replay tick 0 dari run yang sama sehingga tubuh dan kepala dapat diperiksa dalam pose diam. Orbit dan tur masing-masing direkam dalam satu pengambilan dari renderer Godot. Lembar perbandingan hanya mengubah ukuran, memangkas tepi bingkai dan memberi label. Sumber PNG penuh ada dalam direktori yang sama.

## Implementasi

Mesh Budi memiliki kulit, kelopak, mata, rambut, seragam dan sepatu yang terikat pada skeleton. Penyesuaian bentuk muka memakai titik ukur wajah dan pengaruh halus ke tulang pipi, kelopak, hidung serta rahang. Tekstur kulit menggunakan proyeksi yang memeriksa permukaan yang terlihat dari kamera acuan. Belahan rambut mengikuti garis pelipis dan arah ikal. Rendering tetap menggunakan geometri saat kamera berpindah. Bagian belakang kepala ditafsirkan dari volume tengkorak.

Meja kerja memuat roda horizontal. Titik tumpu kiri berada di tepi ban, titik genggam kanan mengikuti kunci saat mur diputar. IK dua ruas per lengan dan sendi jari menggerakkan rig. Animasi kerja mengikuti tindakan `work` dan lokasi `bengkel` dari Python. Kamera dan animasi tidak mengubah tick. Pemeriksaan jarak mengukur penanda telapak ke titik kontak alat dalam meter. Kontak kulit tiap ruas jari masih perlu dinilai secara visual.

## Reproduksi pemeriksaan

```powershell
$env:SKENALOKA_GODOT = (Get-ChildItem .tools/godot-4.5.1/*console.exe).FullName
& $env:SKENALOKA_GODOT --headless --path apps/desktop --import
.\.venv\Scripts\python.exe -m pytest -q backend/tests
$env:SKENALOKA_VISUAL_DIR = (Resolve-Path docs/evidence/warung).Path
.\.venv\Scripts\python.exe -m pytest -q -s backend/tests/test_godot_http.py -k warung
```

Untuk mengambil ulang video, atur `SKENALOKA_VISUAL_FRAMES` dan `SKENALOKA_PORTRAIT_FRAMES` ke dua direktori kosong yang sudah dibuat. Jalankan tes Warung kembali. FFmpeg dapat merangkai setiap urutan JPEG dengan input 24 fps dan codec H.264. Smoke test membuka Studio, menunggu enam warga, menggerakkan kamera, menguji kontak, memilih dua objek dan memverifikasi replay serta kembalinya head.

Model siap pakai tersimpan di `apps/desktop/agents/budi/budi.glb`. Untuk membangun kembali, siapkan environment authoring dengan NumPy, SciPy dan Pillow, lalu satukan `base.obj`, `default_weights.mhw` (dengan nama lokal `weights.json`), OBJ dan MHCLO model `high-poly`, `male_casualsuit03`, `short02`, `shoes01`, tekstur diffuse/normal/AO sesuai paket, `brown_eye.png` serta `young_lightskinned_male_diffuse3.png` dalam folder sumber. Data ukur ada di `scripts/art/budi_fit.json`. [Sumber dan lisensi](../teknis/aset.md)

```powershell
python scripts/art/build_budi.py D:\Aset\hm08 assets/karakter/budi/potret.webp apps/desktop/agents/budi/budi.glb
```

## Batas studi

Pada Windows, Godot 4.5.1 GL Compatibility dan GeForce GTX 1650 (driver 610.91), viewport 1280×720 dengan VSync dimatikan mencatat 497 frame dalam 3,002 detik dari atap (165,6 FPS, 6,04 ms/frame). Dari posisi dengan enam warga terlihat, tercatat 465 frame dalam 3,001 detik (154,9 FPS, 6,45 ms/frame). Keduanya sampel pendek dengan simulasi siang dijeda di tick 2. Profil pencahayaan malam belum tersedia.

Dalam rekaman 529 frame kerja, jarak maksimum penanda telapak kiri dari target ban adalah 9,60 mm. Untuk tangan kanan pada kunci, hasilnya kurang dari 0,01 mm. Tur berdurasi 22,04 detik dan orbit potret 8,04 detik, keduanya 1280×720 pada 24 fps.

Potret tunggal memberi kepastian paling tinggi pada sudut acuan. Detail telinga, pelipis sisi jauh, tengkuk dan jatuhnya rambut dari samping masih memerlukan pembanding. Dibandingkan acuan desa, tepi jalan lebih teratur, bukit lebih sederhana dan rak warung lebih kosong. Hasil integrasi enam karakter, empat waktu dan ketiga dashboard tersedia di [catatan Desa Lembah](../teknis/visual.md).
