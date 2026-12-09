# Pemeriksaan visual desktop

Windows x64, Intel Core i5-10300H, NVIDIA GeForce GTX 1650 driver 610.91, Godot 4.5.1 Standard GL Compatibility, Python 3.12.10. Semua waktu lokal berikut merupakan sampel perangkat ini.

## Viewport 1280 × 720

Pytest membuka scene utama dan backend HTTP pada SQLite sementara. Kamera memandang enam warga atau ruas desa di replay. Penghitungan frame memakai waktu nyata sekitar tiga detik per pandangan sesudah pemanasan singkat, tanpa VSync atau batas FPS. Video direkam dalam proses berbeda pada langkah tetap 24 fps.

| Pandangan | Frame | FPS rata-rata | ms/frame rata-rata |
| --- | ---: | ---: | ---: |
| Enam warga dalam pandangan | 144 | 47.9 | 20.86 |
| Pagi, kamera tetap | 135 | 44.9 | 22.27 |
| Malam, kamera tetap dengan lampu | 132 | 43.8 | 22.85 |

Pada uji navigasi dengan simulasi berjalan, rata-rata 50.4 FPS. Studio siap dalam 4.49 s, termasuk satu respons 503 yang sengaja dikirim dalam uji pemulihan. Dari Studio, dunia siap dalam 674 ms dan Analytics dalam 303 ms. Sampel working set proses Godot 566.9 MiB. Memori video yang dilaporkan monitor Godot 689.8 MiB.

Median dari proses backend terpisah dengan seed 42 dan SQLite sementara:

| Operasi | ms |
| --- | ---: |
| Tick domain | 0.432 |
| Tick dengan commit SQLite | 6.398 |
| GET state loopback | 2.955 |
| Overview | 21.071 |
| Perbandingan A/B | 40.986 |

## Gerak dan pemilihan

- Backend merekam tick 0–156. Screenshot utama memakai rekaman aktual. Saat kembali dari replay, tes memeriksa head, versi, enam ID dan state Python.
- Pada tick 2 kelima warga menjalankan `work`, Wati `buy_food`. Setiap pekerjaan terikat pada lokasi dan tindakan Python. Pose istirahat, jalan dan kerja memakai rig yang sama.
- Selisih maksimum sendi distal jari tengah Budi ke permukaan ban kiri 1.37 mm dan gagang kunci kanan 3.00 mm pada 120 sampel pose. Pengecekan lima warga lain membandingkan penanda tangan dengan target benda. Sampel terendah tumit dan ujung sepatu keenam warga berselisih paling besar 3.03 mm dari tanah saat bekerja.
- Satu siklus langkah lurus menggunakan jarak per sampel 0,0106 m. Tes memeriksa kompensasi gerak akar saat kaki menopang dan tinggi angkat lebih dari 4 cm. Kontak kulit seluruh jari dan tekanan pada alat belum diukur.
- Kamera tur mengorbit Budi, memperlihatkan kedua tangan lalu menerima klik pada Budi dan motor. Rumah, pohon pisang dan sapi juga diuji melalui raycast. Video 673 bingkai berurutan, H.264, 1280 × 720, 24 fps.

## Hasil eksekusi

`74 passed in 79.23s (0:01:19)` dengan `SKENALOKA_GODOT` aktif, termasuk tes HTTP, SQLite, replay, fork A/B dan navigasi 1280 × 720 serta 1920 × 1080. File teks di bawah berisi keluaran aktual.

- [Regresi pytest](regresi.txt)
- [Viewport dan pengukuran kontak](warga.txt)
- [UI dengan API dan SQLite](dashboard.txt)
- [Smoke dua scene](scene.txt)
- [Pengukuran backend](python.json)
- [Lint dan format](ruff.txt)
