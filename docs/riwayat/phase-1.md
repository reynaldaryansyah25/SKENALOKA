# Phase 1 · Desa Lembah

Pada fase ini penguji dapat menempuh jalan desa dari ketinggian mata, bertemu satu warga yang sedang berjalan, mengikutinya, dan kembali ke posisi jelajah semula. [Rekaman langsung dari Godot, 5,83 detik](../evidence/phase-1/jelajah-dan-ikuti.mp4) · [Kamera jelajah](../evidence/phase-1/jelajah.png) · [Kamera pengikut](../evidence/phase-1/mengikuti.png)

## Tata ruang dan sumber gerak

Area jelajah berukuran sekitar 52 × 52 meter. Satu unit Godot mewakili satu meter. Jalan tanah bercabang ke sawah, kios, gudang pangan, dan bengkel. Setiap fasilitas memiliki satu `Marker3D` dengan nama yang cocok dengan ID fasilitas di preset Python. Rumah, teras, tiang, dan pagar mengapit jalan. Batas fisik menjaga penjelajah tetap di area yang ditata.

Sebelas marker dan sepuluh ruas membentuk graf jalan. Lebar dan posisi ruas yang sama membentuk permukaan jalan pada shader tanah. Tombol **G** menampilkan garis tengah ruas dan nama marker di dunia. Posisi marker dapat diedit dalam [scene desa](../../apps/desktop/world/village/village.tscn), sedangkan koneksi dan lebar ruas ada di [roads.gd](../../apps/desktop/world/village/roads.gd).

Sari memulai perjalanan di jalan selatan. Sumber gerak demonstrasi mengirim sampel posisi visual melalui graf ke ladang, bengkel, gudang, lalu kios. Kecepatan langkah 1,35 m/detik dan jeda 1,6 detik memberi kesempatan untuk memeriksa siklus jalan dan idle. Presenter memutar tubuh ke arah gerak, mengganti klip animasi, dan menempatkan telapak penopang di permukaan. Saat integrasi, pembaca state Python dapat menggantikan sumber sampel di [preview_walk.gd](../../apps/desktop/main/preview_walk.gd). Tick, lokasi logis, stok, dan memori tetap menjadi milik domain Python.

Penjelajah memakai kapsul fisik dan kamera setinggi 1,65 meter. Kamera pengikut memakai lengan sepanjang 3 meter yang berputar mengikuti arah warga dan memendek saat menyentuh geometri lingkungan. Kedua kamera memiliki transform sendiri agar posisi penjelajah tersimpan selama mengikuti Sari. [Dokumentasi SpringArm3D](https://docs.godotengine.org/en/4.5/classes/class_springarm3d.html)

## Sumber dan penggantian aset

| Aset placeholder | Asal | Saat mengganti |
| --- | --- | --- |
| Rumah, warung, gudang, bengkel, atap, dan papan nama | Mesh primitif Godot dan shader yang ditulis di repositori | Pertahankan orientasi fasad, tapak collider, dan ruang kosong di titik layanan |
| Sawah, pohon kelapa, pagar bambu, pepohonan jauh, dan perbukitan | Mesh prosedural lokal. Rumpun padi memakai MultiMesh | Pertahankan skala meter dan keterbacaan jalan dari kamera jelajah |
| Sari dengan caping, baju, dan sepatu | Rig primitif, klip `walk` dan `idle` dalam scene warga | Gunakan asal di telapak, sumbu depan −Z, dan antarmuka `present_position` |
| Teks HUD dan papan | Font bawaan Godot | Jaga keterbacaan pada resolusi 1280 × 720 |

Seluruh model, material, dan animasi visual desa dibuat untuk proyek ini. Daftar aset impor pihak ketiga pada Phase 1 kosong. Fasilitas menyediakan titik kedatangan visual. Transaksi, pelayanan, dan keputusan otonom masih menjadi pekerjaan fase simulasi.

## Pemeriksaan penerimaan

| Pemeriksaan | Hasil aktual |
| --- | --- |
| Impor dari salinan sumber tanpa direktori `.godot` | Impor selesai, scene masuk dapat dimuat, dan smoke test perilaku lulus |
| Integritas scene | Kamera aktif dan 599 node MeshInstance3D memiliki resource mesh |
| Jaringan jalan | Keempat fasilitas dapat dicapai dari gerbang. Kapsul penjelajah dapat disapu sepanjang setiap ruas resmi tanpa mengenai penghalang |
| Kamera jelajah | Input W memindahkan penjelajah, tombol panah mengubah arah pandang, dan gerak menuju kios tertahan collision teras |
| Kamera pengikut dan debug | F mengaktifkan kamera yang ikut berpindah dan menjaga warga di dalam bingkai. F berikutnya mengembalikan transform jelajah. G menampilkan dan menyembunyikan rute |
| Animasi dan kedatangan | Rentang ayun kaki yang terukur 1,05 radian. Smoke test mengamati idle di ladang, bengkel, gudang, dan kios, lalu mengamati warga berjalan kembali |
| Regresi backend | 10 tes lulus pada Python 3.11.15 dan 3.12.10. Ruff lint dan format lulus |

Pemeriksaan grafis dijalankan di Windows memakai Godot 4.5.1 Standard, OpenGL Compatibility, dan NVIDIA GeForce GTX 1650. Pada startup biasa di 1280 × 720 dengan V-Sync aktif dan satu karakter, tiga sampel `--print-fps` yang tercatat adalah 131, 144, dan 144 FPS. Pada pengambilan gambar terpisah dalam mode pengikut, Godot melaporkan 29,3 MiB melalui penghitung memori video renderer. Angka tersebut berlaku untuk scene dan kondisi uji ini. Performa enam agen, pemakaian VRAM seluruh proses, dan sesi jelajah panjang masih perlu diukur.

## Reproduksi dan pemeriksaan manual

Jalankan kedua smoke test dari [quickstart](../teknis/pengembangan.md#uji-godot). Untuk mengulang pengambilan frame dan sampel FPS, gunakan PowerShell dari root repositori. Perintah penangkapan membuka jendela Godot dan menyimpan dua PNG di folder alat lokal.

```powershell
$godot = ".\.tools\godot-4.5.1\Godot_v4.5.1-stable_win64_console.exe"
$out = (New-Item -ItemType Directory -Force .tools/qa-phase1).FullName
& $godot --path apps/desktop --resolution 1280x720 --fixed-fps 30 --script res://tests/smoke_village.gd -- "--capture-dir=$out"
& $godot --path apps/desktop --resolution 1280x720 --print-fps --quit-after 720
```

1. Tekan **F5** di editor. Berjalan dari papan Desa Lembah menuju persimpangan. Klik kiri, arahkan pandangan ke sawah, lalu tekan **Esc** untuk melepas kursor.
2. Datangi kios dari arah jalan dan terus berjalan ke arah fasad. Penjelajah harus tertahan oleh teras. Tekan **G** untuk memeriksa bahwa garis rute berakhir di depan fasilitas.
3. Tekan **F** ketika Sari berjalan. Amati ayunan kaki, putaran tubuh di belokan, serta jeda di titik layanan. Gunakan panah untuk mengorbit tubuhnya.
4. Tekan **F** lagi. Kamera harus kembali ke posisi jelajah tempat Anda meninggalkannya. Tekan **F8** untuk keluar.
