# Pengukuran viewport Desa Lembah

Pengambilan lokal pada Windows dengan Intel Core i5-10300H, NVIDIA GeForce GTX 1650, driver 610.91, Godot Standard 4.5.1 dan OpenGL Compatibility. Python 3.12.10. Resolusi viewport 1280 × 720. Enam rig terpasang. VSync dan batas FPS dinonaktifkan saat pengukuran. Setelah kamera menetap, tes menghitung jumlah frame selama sekitar tiga detik per sudut. Nilai berikut merupakan rerata satu pengambilan pada perangkat ini.

| Tampilan | Bingkai | FPS | Waktu per bingkai |
| --- | ---: | ---: | ---: |
| Enam warga dalam frustum dan garis pandang bebas | 349 | 116,0 | 8,62 ms |
| Ruas utama pukul 06.30 | 353 | 117,3 | 8,53 ms |
| Sudut yang sama pukul 19.30 dengan lampu teras | 312 | 103,8 | 9,64 ms |

Tes UI dengan simulasi berjalan mengukur 131,5 FPS dari tick 17 ke 21. Saat itu working set proses Godot sebesar 490.639.360 byte dan penggunaan memori video yang dilaporkan renderer sebesar 682.318.619 byte. Membuka dunia dari proyek tersimpan memerlukan 642 ms. Membaca dan menampilkan Analytics lengkap memerlukan 303 ms. Waktu siap Studio 4.353 ms mencakup startup dan satu respons 503 yang disengaja dalam pengujian pemulihan. Angka ini tidak mewakili seluruh komputer GTX 1650 atau waktu frame terburuk.

Profil terpisah `scripts/profile_local.py` menggunakan run sementara. Median tick domain 0,449 ms, tick dengan penyimpanan SQLite 6,215 ms, GET state lokal 3,530 ms, overview 35,152 ms dan perbandingan A/B 65,405 ms.

## Kontak dan rekaman

Untuk lima pekerjaan baru, tes menjalankan 160 sampel per warga dengan interval 1/30 detik. Setelah tangan mencapai pose kerja, jarak antara marker pangkal jari dan target pada alat paling jauh sekitar 0,001 mm. Pengukuran ini menguji constraint IK yang dipasang. Penampilan setiap jari perlu diperiksa di rekaman. Uji Budi memeriksa marker telapak terhadap titik di pelek dan gagang kunci dengan batas 12 mm.

Sampel deformasi empat vertex telapak sepatu per warga memakai bind pose, bobot kulit dan pose tulang dari mesh yang diimpor. Jarak vertikal terbesar pada masing-masing warga dalam pengujian kerja adalah Sari 2,75 mm, Joko 2,94 mm, Wati 2,78 mm, Budi 3,03 mm, Dewi 2,84 mm dan Agus 2,97 mm terhadap bidang tanah y=0.

Rekaman tur terdiri dari 673 bingkai viewport pada 24 fps. Kamera melewati Warung Sari, mendekati wajah Budi, mengorbit, mendekati roda, memilih Budi dan berakhir dengan motor yang dipilih. Pada tes terpisah, klik melalui raycast juga berhasil untuk sapi, rumpun pisang, rumah dan warung. Sudut pandang empat waktu menggunakan kamera `(-0.6, 6.8, 21.8)` meter, target `(0.2, 1, 1.6)` dan FOV 56°.

## Log

- [Profil viewport dan kontak](profil-godot.txt)
- [Studio, Analytics, grafik A/B dan pemakaian memori](dashboard-qa.txt)
- [Uji genggaman, kamera dan klik Budi](budi-qa.txt)
- [Regresi backend dan desktop](regresi.txt)
