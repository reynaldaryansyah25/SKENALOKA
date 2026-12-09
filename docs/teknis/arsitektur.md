# Mesin persisten Desa Lembah

Godot menyajikan enam warga berdasarkan state dari Python. Satu berkas SQLite menyimpan pustaka proyek lokal. Satu jam backend menggerakkan run terpilih pada proyek aktif. Backend menyimpan ID proyek, seed, run aktif, versi, kecepatan, dan state terakhir. Membuka berkas yang pernah dijalankan mengembalikan pengguna ke run tersebut dalam keadaan dijeda. Seed CLI berlaku untuk proyek awal pustaka. Template Studio membuat proyek baru dengan seed 42.

## Dari tombol ke disk

1. Godot mengirim perintah dengan ID permintaan baru, ID run aktif, dan versi terakhir yang diterima. Selama konfirmasi tertunda, percobaan ulang memakai isi dan ID yang sama.
2. `Session` mengurutkan akses jam serta perintah melalui satu `Condition`. Di dalam `BEGIN IMMEDIATE`, backend mencari tanda terima sebelum memeriksa versi dan menjalankan tindakan. Versi proyek naik pada setiap commit, termasuk pergantian run. Ini mencegah perintah lama berlaku kembali setelah pengguna berpindah A → B → A.
3. Untuk satu tick, `simulation.step` menghasilkan world baru dan enam rekaman keputusan terurut. Store menambahkan frame lengkap serta event, memperbarui head, lalu menyimpan tanda terima perintah pengguna dalam transaksi yang sama. Kegagalan membatalkan seluruh transaksi. Clock internal memakai jalur penulisan tick yang sama.
4. Setelah commit, Godot membaca versi resmi. Pergantian run dan peninjauan rekaman menempatkan node warga di posisi tersimpan serta membersihkan antrean gerak. Kamera tetap menargetkan node warga yang sama. Saat live kembali bergerak, renderer meneruskan interpolasi antar-simpul seperti pada Phase 3.

Mode penguncian SQLite eksklusif mencegah dua backend memiliki jam aktif untuk proyek yang sama. Berhentikan backend sebelum menyalin berkas atau membukanya dengan klien SQLite lain. Selama backend berjalan, data dapat diperiksa melalui HTTP lokal.

## Tabel skema 2

| Tabel | Kunci dan isi |
| --- | --- |
| `studio` | Satu baris menyimpan ID proyek aktif. Pemilihan proyek dan tanda terima perintah menggunakan transaksi yang sama. |
| `projects` | `project_id`, nama, konfigurasi, seed, `active_run`, versi kontrol, Play/Pause, speed |
| `runs` | `run_id`, proyek, `parent_run_id`, `snapshot_id`, label, fork tick, head frame/tick/sequence dan hash event terakhir |
| `frames` | Primary key `(run_id, frame_no)`. Dokumen berisi world, konfigurasi, enam trace terakhir pada tick positif, dan jendela ringkas event. Indeks tick mendukung pencarian historis. |
| `events` | Primary key `(run_id, sequence)`, ID event unik, referensi frame, tick, warga, tipe, payload, hash sebelum dan sesudah, serta hash state tujuan |
| `snapshots` | `snapshot_id`, referensi frame yang tepat, versi skema dan skenario, tick, waktu UTC, hash state dan metadata |
| `commands` | `request_id` sebagai primary key sekaligus idempotency key. Payload kanonik serta receipt menyimpan hasil lintas restart. |
| `interventions` | Primary key `(run_id, kind)`, foreign key ke perintah. Pemberian pangan berikutnya pada B ditolak, termasuk yang memakai ID permintaan baru. |

State agen dan fasilitas disimpan bersama di dalam satu frame. Representasi ini menjaga satu batas transaksi untuk inventori, kredit, memori, posisi logis, tujuan, aktivitas, stok, waktu, dan trace. Satu aksi gerak menyelesaikan satu ruas dalam satu tick. Pada checkpoint, lokasi terakhir dan tujuan tersimpan cukup untuk melanjutkan perjalanan pada tick berikutnya. Progres interpolasi gambar dimiliki renderer.

Konfigurasi menyimpan versi aturan dan skenario, durasi tick, policy, aturan ekonomi dan identitas RNG. Utility AI v1 memakai BLAKE2s dari seed dan identitas kandidat untuk pemecah seri. Tidak ada kursor RNG yang bergerak, sehingga nilai `rng.state` tersimpan sebagai `null`.

## Integritas arsip

Nomor keputusan Phase 3 tetap enam per tick. Nomor audit terpisah dan dimulai dari 1 untuk setiap run. Audit juga mencatat pembentukan run, fork, intervensi, dan penolakan. Pada frame awal anak, Inspector mewarisi keputusan terakhir dari checkpoint. `source_event_id` menunjuk ke keputusan asli, sedangkan event audit pertama anak mencatat snapshot dan hash asal.

Hash SHA-256 dihitung atas JSON UTF-8 dengan kunci terurut, separator ringkas, karakter Unicode asli, dan angka hingga. Hash setiap event meliputi seluruh field kecuali `event_hash` itu sendiri. `previous_hash` adalah hash event sebelumnya atau 64 nol pada awal run. `state_hash` mengikat event ke frame sesudah transaksi tick. Beberapa event pada tick yang sama menunjuk frame yang sama. Trace menyimpan observasi, skor, proposal, hasil validasi, perubahan agen dan fasilitas untuk mengaudit tindakan individu.

Trigger SQLite menolak pembaruan atau penghapusan frame, event, snapshot, intervensi, dan tanda terima. Saat replay, store memverifikasi hash frame, urutan, rantai event, asal cabang, dan kesesuaian dengan head. Pemeriksaan ini mendeteksi kerusakan data. Hash lokal tidak memakai tanda tangan eksternal.

Urutan migrasi berada di `infrastructure/migrations.py`. `PRAGMA user_version` mencatat migrasi terakhir yang berhasil. Migrasi dan pembaruan versinya bersifat transaksional. Pembukaan skema yang lebih baru ditolak sebelum penulisan. Arsip aturan yang berbeda memerlukan dukungan versi model yang sesuai.

Langkah menjalankan percobaan tersedia di [panduan replay dan A/B](replay.md).

## Studio dan Analytics

Scene masuk `main/desktop.tscn` mengatur navigasi. Studio dan Analytics memakai Container dan Theme bersama. Dunia desa dibuat ketika pengguna masuk, kemudian node warga dan kamera dipertahankan saat melihat dashboard proyek yang sama. Komponen grafik menerima titik atau pasangan nilai yang sudah dihitung backend.

Migrasi 1 → 2 menambahkan penunjuk proyek aktif dan waktu simpan UTC. Perintah tulis memakai ID run aktif dan versi proyek, tanda terima tetap dapat dibaca setelah restart. Query run/snapshot dibatasi ke proyek terpilih. Waktu simpan lama yang belum tercatat ditampilkan sebagai data belum tersedia.

`application/metrics.py` merangkum state pada tick akhir, memfilter event berdasarkan run dan horizon, serta memeriksa bahwa pasangan A/B berasal dari checkpoint identik. SQLite memasok frame akhir tiap tick, indeks event dan detail trace. Membaca metrik tidak memanggil policy, mengaktifkan cabang, atau menulis ke database. [Definisi, endpoint, dan contoh eksperimen](../panduan/studio-analytics.md)
