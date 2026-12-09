# Aset desktop dan asalnya

## Studi Warung Sari dan Budi

| Aset dalam aplikasi | Sumber dan perubahan |
| --- | --- |
| Tubuh Budi dan rig | Mesh manusia hm08, kelompok sendi, bobot default dan mesh mata dari MakeHuman. Bentuk kepala, iris, kelopak, UV kulit dan proporsi disesuaikan untuk Budi. Rig runtime memiliki 47 tulang. [Repositori MakeHuman](https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data) · [Lisensi aset inti CC0](https://static.makehumancommunity.org/about/license.html) |
| Kemeja kerja, celana, sepatu, rambut | Aset sistem MakeHuman `male_casualsuit03`, `shoes01`, `short02`, `high-poly` dan material dasarnya. Lengan dipendekkan, kantong dan jahitan ditambah. Belahan, garis pelipis dan lapisan ikal dibuat mengikuti acuan. [Paket aset sistem](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) |
| Wajah, rambut, busana dan panel perbandingan | Acuan proyek yang diberikan pengguna di `assets/karakter/budi/`. Piksel potret dipakai pada atlas permukaan wajah, rambut dan mata. Siluet menjadi acuan katun. Hak atas gambar acuan berasal dari proyek dan terpisah dari CC0 mesh dasarnya. Izin publikasi gambar acuan dan turunannya perlu dikonfirmasi pemilik sebelum distribusi publik. |
| Jalan, rumput dan bangunan | Peta warna, normal OpenGL dan kekasaran dalam ukuran lokal. [Brown Mud](https://polyhaven.com/a/brown_mud) · [Aerial Grass Rock](https://polyhaven.com/a/aerial_grass_rock) · [Brown Planks 03](https://polyhaven.com/a/brown_planks_03) · [Plastered Wall 04](https://polyhaven.com/a/plastered_wall_04) · [Roof Tiles 14](https://polyhaven.com/a/roof_tiles_14) |
| Pepohonan, semak dan langit | Model yang diperkecil untuk renderer Compatibility, tajuk dengan daun berkelompok dan panorama untuk langit. [Island Tree 02](https://polyhaven.com/a/island_tree_02) · [Shrub 03](https://polyhaven.com/a/shrub_03) · [Kloofendal 48d Partly Cloudy Pure Sky](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) · [Lisensi Poly Haven CC0](https://polyhaven.com/license/) |
| Properti dan lingkungan | Meja, ban, pelek, jari-jari, kunci, genteng geometri, rumah, jalan, sawah, bukit dan palem dibentuk dalam proyek. Model warga lain dijelaskan di bawah. |

## Desa Lembah dan keenam warga

| Aset yang ikut dalam PCK | Sumber, lisensi dan penggunaan |
| --- | --- |
| Sari, Joko, Wati, Dewi dan Agus | Mesh hm08, mata, busana sistem dan sepatu memakai sumber MakeHuman CC0 pada tabel di atas. Penyesuaian wajah, atlas UV, caping, pet, sanggul, celemek, rompi, laras sepatu, properti kerja dan koreografi dibuat untuk proyek. Setiap model memiliki skin dan 47 tulang. |
| Wajah, pakaian dan inspektor | Potret serta siluet masing-masing warga berasal dari `assets/karakter/<nama>/`. Gambar pose dan profil menjadi acuan untuk gerak. Izin distribusi publik gambar dari proyek serta turunannya mengikuti hak yang dipegang pemilik proyek. |
| Model GLB pekarangan dari pustaka Mint | Model dari katalog Mint, disimpan lokal dengan tekstur di GLB. Ukuran, orientasi, penempatan dan collider ditentukan di `world/village/yard.gd`. [Katalog dan keterangan CC0](https://mint.gg/free-3d-models) · [Sapi](https://mint.gg/free-3d-models/brown-jersey-cow) · [Beringin](https://mint.gg/free-3d-models/banyan-tree) · [Gerobak](https://mint.gg/free-3d-models/wooden-garden-wagon-cart) · [Motor](https://mint.gg/free-3d-models/black-moped) |
| Arsitektur, kebun dan langit | Modul asli Godot dengan material Poly Haven di atas. Atap perisai warung, lembar seng, kusen, plester dengan bekas air, petak sawah, pematang, pagar, kandang, lapisan bukit serta lampu teras dipasang pada scene yang sama. |
| Dashboard | Tiga gambar pengguna di `assets/dashboard/` menjadi acuan tata letak. Pratinjau Studio menggunakan tangkapan viewport Godot. Kontrol, grafik dan inspektor dirender langsung oleh Godot. |

## Sumber aset pada revisi visual

| Asset | Asal dan pembuatan |
| --- | --- |
| Kelapa dan rumpun pisang yang tampil di halaman | Model 3D asli dalam `world/village/foliage/`. `scripts/art/tropical_plants.py` membentuk batang, pelepah, anak daun, sobekan lamina dan buah. Tekstur batang memakai pindaian Island Tree 02, CC0. Model kelapa dan pisang Mint yang sebelumnya dipakai tercatat di [katalog kelapa](https://mint.gg/free-3d-models/tropical-coconut-palm) dan [katalog pisang](https://mint.gg/free-3d-models/banana-plant-tree). |
| Pepohonan dekat, jauh dan hutan di bukit | `scripts/art/foliage.py` memilih kelompok daun dari mesh, albedo, alpha dan normal Island Tree 02. Bentuk tajuk jarak jauh diturunkan dari distribusi daun yang sama. [Island Tree 02](https://polyhaven.com/a/island_tree_02) · [Lisensi Poly Haven](https://polyhaven.com/license/) |
| Jalan, warung dan bukit | `scripts/art/village_surfaces.py` mengambil cuplikan kecil permukaan pada gambar milik proyek, termasuk kerikil, papan, seng, noda plester, dedaunan, kemasan dan anyaman. Aplikasi memetakan setiap bahan ke geometri dan menyinarinya di dalam scene. Hak sumber mengikuti gambar proyek. |
| Warga, rambut dan busana | `build_budi.py`, `hair_cards.py`, `portrait_fit.py` dan `resident_clothing.py` membangun rig, bentuk, lapisan serat, normal kulit dan panel baju. Kaus Wati memakai geometri `female_casualsuit01` dan kaus di bawah rompi Agus memakai `male_casualsuit06` dari paket inti MakeHuman CC0. Jala tutup kepala Sari dan Joko dibentuk khusus. File GLB serta atlas ada di `apps/desktop/agents/`. NumPy, SciPy dan Pillow digunakan saat pembuatan aset. Runtime memakai Godot dan pustaka standar backend. |
| Ikon navigasi dan indikator | Vektor asli `ui/components/lambang.svg` dan `ui/components/simbol.svg`. Satu atlas dipakai Studio, Analytics dan HUD. |

## Aplikasi dan distribusi

Tema, grafik dan panel memakai resource Godot di `apps/desktop/ui/`. Bukti visual di `docs/evidence/warung/` berasal dari viewport aplikasi. Gambar berlabel **Acuan** pada lembar perbandingan berasal dari gambar desain pengguna.

Kit Windows menyertakan Godot Standard 4.5.1 x86_64 beserta kredit mesin dan komponen dependensinya di `engine/NOTICES.txt`. Pengguna menyediakan Python 3.11+ dengan SQLite. NumPy, SciPy, dan Pillow digunakan saat membangun ulang model. [Lisensi Godot](https://godotengine.org/license/) · [Binary resmi](https://godotengine.org/download/archive/4.5.1-stable/)
