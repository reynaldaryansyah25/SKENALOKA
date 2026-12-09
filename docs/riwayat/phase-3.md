# Phase 3 · Desa Lembah terhubung ke Python

Dokumen ini merekam integrasi Phase 3 saat sesi masih berada di memori. Untuk versi persisten, prosedur restart, konflik Pause, dan eksperimen tersedia di [panduan Phase 4](../teknis/replay.md).

Scene utama membuka desa dan menunggu sesi pada `127.0.0.1:8765`. Begitu pembacaan pertama berhasil, enam karakter muncul di simpul resmi masing-masing. Tombol **Play** memulai jam backend. Simulasi dapat dijalankan dengan [dua terminal PowerShell](../teknis/pengembangan.md#menjalankan-aplikasi).

## Aliran data

1. `Session` memiliki satu world, satu jam monoton, versi head, dan kunci bersama untuk scheduler dan perintah pengguna. Satu tick memanggil fungsi `step` Phase 2 tepat sekali. Semua kebutuhan, waktu model, perpindahan logis dan hasil validasi berasal dari fungsi itu.
2. `GET /v1/state` membaca satu versi konsisten. Respons menggabungkan world state v1, mode kontrol, enam keputusan terakhir saat tick sudah berjalan, dan ringkasan event. Warga menyimpan ID yang sama sepanjang run.
3. `api_client.gd` mengirim satu HTTPRequest pada satu waktu. Poll berikutnya dijadwalkan 220 ms setelah pembacaan selesai. Respons terhadap perintah memicu pembacaan segera. Validasi memeriksa bentuk payload, ID, rentang kebutuhan, koordinat terhadap marker desa, serta urutan event sebelum memperbarui tampilan.
4. Godot menggunakan ID untuk memperbarui model dan Inspector yang tepat. Antarsimpul, karakter menginterpolasi posisi melalui jalan, berputar ke arah gerak, dan memainkan animasi langkah. Aktivitas makan, mengambil, membeli, dan bekerja menggunakan satu klip gerakan tangan. Root model berada pada lintasan resmi. Mesh dan area klik mendapat sedikit jarak visual agar warga pada simpul yang sama dapat dibedakan.
5. Jurnal menampilkan peristiwa menurut `sequence`. Inspector menampilkan waktu observasi, memori, kandidat dan faktor skor, lalu hasil validasi yang diterima dari Python. Dalam mode pengikut, kamera mengikuti warga terpilih. Scene `main/preview.tscn` menggunakan lingkungan dan kamera bersama untuk menjalankan kembali koreografi Phase 1.

## Kontrak HTTP

| Operasi | Perilaku |
| --- | --- |
| `GET /v1/state` | Mengambil head saat ini. Selama run masih berada di tick 0, `latest` dan `events` kosong. |
| `GET /v1/state?run_id=…&after=N` | Mengambil head dan event sesudah N. Cursor untuk run sebelumnya mulai kembali dari nol pada run aktif. `gap=true` menandakan bagian awal riwayat sudah keluar dari jendela. |
| `POST /v1/commands` | Body JSON memuat `schema_version`, `request_id`, `run_id`, `expected_version`, dan `command`. Perintah `speed` juga membutuhkan integer `speed` bernilai 1, 2, atau 4. Respons sukses memuat ID permintaan, ID run hasil, dan versi commit. |

`play` menjadwalkan tick pertama setelah satu interval. `pause` menghentikan jadwal di bawah kunci yang sama dengan tick. `step` berlaku saat dijeda. `reset` membuat run baru pada tick 0, dijeda pada 1×, dengan seed yang sama. Satu tick adalah lima menit model. Laju dasar adalah satu tick per detik waktu nyata.

ID permintaan yang sama dengan payload yang sama mengembalikan tanda terima semula. Pemakaian ID yang sama untuk isi berbeda, versi lama, dan Step saat Play menghasilkan HTTP 409. Pada konflik versi, klien memperlihatkan pesan dan membaca ulang head. Pengguna dapat mengirim perintah baru setelah melihat state terbaru. JSON atau query tidak valid menghasilkan 400, endpoint tidak dikenal 404, metode tidak didukung 405, body terlalu besar 413, dan tipe media keliru 415. [Kontrak perintah](../../contracts/v1/commands.schema.json) · [Kontrak respons](../../contracts/v1/session.schema.json) · [State](../../contracts/v1/world_state.schema.json) · [Rekaman keputusan](../../contracts/v1/events.schema.json)

## Pemeriksaan manual

1. Jalankan backend dengan seed 42 dan buka scene utama. Pastikan status **Dijeda · Tick 0** dan daftar pilihan menampilkan enam nama.
2. Pilih **Budi** dari daftar atau klik karakternya di bengkel. Tekan **F** untuk mengikuti, lalu **Step**. Tick harus menjadi 1. Periksa energi, hasil keputusan, dan alasan skor di Inspector.
3. Tekan **Reset**. Majukan ke tick 13. Gunakan **Step** pada tick 14–17 untuk mengikuti perpindahan Budi melalui utara, simpang, barat, dan ladang. Pada tick 18, Budi mengambil satu pangan. Jurnal mencantumkan event Budi pada urutan 106.
4. Pilih **4×**, tekan **Play**, lalu **Pause**. Biarkan jendela terbuka. Tick saat dijeda harus tetap sama. **Step** berikutnya menambah tepat satu.
5. Hentikan server dengan **Ctrl+C**. Status koneksi berubah dan kontrol mutasi terkunci. Mulai server kembali. ID run baru memicu sinkronisasi ulang dan membersihkan jurnal lama.

## Hasil yang diverifikasi

| Pemeriksaan lokal | Hasil |
| --- | --- |
| pytest pada Python 3.11.15 dan 3.12.10 | Masing-masing 52 tes lulus, termasuk tiga E2E Godot dengan backend loopback pada port sementara. Ruff lint dan format lulus. |
| Request paralel, retry dan konflik | Empat pengiriman Step dengan ID identik menghasilkan satu tick. Retry setelah Reset mengembalikan tanda terima lama tanpa memajukan run baru. |
| Clock dan kontrol | Play memajukan tick saat klien berhenti membaca. Pause menahan tick, Step menambah satu, Reset kembali ke tick 0. Hasil state setara dengan mesin Python murni pada horizon yang sama. |
| Godot, batas render 30 dan 60 FPS | Klik 3D memilih Budi, kamera mengikutinya, dan polling mempertahankan enam instance. Uji memeriksa posisi antara saat bergerak, kedatangan di setiap simpul, animasi jalan, animasi aktivitas, serta isi Inspector. Seluruh state akhir pada tick 18 cocok dengan eksekusi domain untuk seed yang sama. |
| Transaksi pangan pada tick 18 | Budi tiba di ladang pada tick 17. `collect_food` diterima pada tick 18, inventori naik dari 0 ke 1 dan stok saat giliran Budi turun dari 40 ke 39. Memori Budi masih mencatat 38 saat observasi awal tick. Sari memanen dua pangan pada event 103, sebelum giliran Budi pada event 106. Lihat rekaman kandidat dan hasil dalam [frame Godot dari GTX 1650](../evidence/phase-3/inspector-tick-18.png). |
| Gangguan HTTP terkontrol | Klien menerima JSON rusak, koordinat salah, HTTP 503, koneksi ditutup, dan konfirmasi Step yang ditunda 3,4 detik setelah commit. State terakhir tetap tersedia. Retry menggunakan ID yang sama, menghasilkan satu tick dan enam event. State dari versi lama ditolak. |
| Regresi desa | Smoke scene utama dan smoke desa Phase 1 lulus. Uji desa mencakup collision, kamera jelajah dan pengikut, animasi serta rute. |

Untuk menjalankan suite lengkap di Windows dari root repositori, gunakan instalasi lokal dalam README.

```powershell
$env:SKENALOKA_GODOT = (Resolve-Path ".tools/godot-4.5.1/*console.exe").Path
& $env:SKENALOKA_GODOT --headless --path apps/desktop --import
.\.venv\Scripts\python.exe -m pytest -q backend/tests
.\.venv\Scripts\python.exe -m ruff check backend
.\.venv\Scripts\python.exe -m ruff format --check backend
```

E2E memulai dan menghentikan server sendiri. Tanpa variabel `SKENALOKA_GODOT`, pytest menandai tiga tes desktop sebagai dilewati. Untuk membuat kembali gambar, tetapkan `SKENALOKA_CAPTURE` ke path absolut PNG dalam direktori yang ada, lalu jalankan `pytest -s backend/tests/test_godot_http.py -k 60`. [Tes HTTP dan kontrak](../../backend/tests/test_local_api.py) · [Pengendali E2E](../../backend/tests/test_godot_http.py) · [Skenario uji Godot](../../apps/desktop/tests/smoke_live.gd)

## Batas sesi

Seluruh data ada di RAM. Memulai ulang server menghasilkan run baru. Server menyimpan 96 ringkasan event terakhir untuk pengiriman dan 4.096 tanda terima perintah terakhir. Setelah tanda terima kedaluwarsa, retry lama ditolak oleh pemeriksaan run atau versi. HUD menampilkan maksimal 30 entri. Setelah koneksi lama terputus, Godot menandai celah event dan menyusul posisi resmi melalui graf desa. Inspector memperlihatkan state pada tick terbaru meskipun model 3D masih menyelesaikan interpolasi.

Port bawaan dapat diganti dengan `--port` pada server dan variabel `SKENALOKA_PORT` bernilai sama di terminal Godot. Backend yang sedang Play terus berjalan saat jendela Godot ditutup. Gunakan Pause sebelum menutup jendela jika tick harus berhenti.
