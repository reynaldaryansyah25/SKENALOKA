# Project Studio dan Simulation Analytics

## Membuka desa

Project Studio membaca katalog SQLite melalui backend lokal. Pilih proyek untuk melihat skenario, tick terakhir, jumlah warga, dan waktu simpan UTC. **Masuk ke dunia 3D** melanjutkan run aktif. Untuk membuat proyek terpisah, isi nama, pilih **Desa Lembah**, lalu tekan **Buat proyek**. Template `village_food` dimulai pada tick 0 dengan seed 42. Berkas SQLite baru juga memiliki proyek Desa Lembah awal untuk alur kompatibilitas Phase 4.

Dari desa, pilih warga atau klik karakternya untuk membuka Inspector. Tekan **F** untuk kamera pengikut dan **Esc** untuk melepaskan kursor. **Jurnal** dan **Eksperimen** membuka panel sesuai kebutuhan. Gunakan **Project Studio** untuk kembali ke katalog, atau **Analytics** untuk memeriksa run. Navigasi mempertahankan jam backend. Jika Play masih aktif, jam terus berjalan. Membuka proyek berbeda menjeda proyek yang ditinggalkan dan membuka head tersimpan proyek tujuan.

## Membaca hasil

Pilih run di kanan atas. **Segarkan** mengambil pengukuran terbaru. Riwayat aktivitas merujuk tick yang ditampilkan pada ringkasan.

| Tab | Penggunaan |
| --- | --- |
| Ringkasan | Lihat nama proyek, skenario, ID run aktif dan run terpilih, waktu model, warga, stok serta hasil tindakan. Garis menghubungkan stok akhir gudang yang direkam pada tiap tick dalam run. |
| Aktivitas | Pilih warga berdasarkan ID, atau lihat semua event. Pilih satu baris untuk membuka perubahan lapar dan energi, alasan keputusan, kandidat, hasil validasi, dan payload. **Lebih lama** menelusuri halaman 40 event. **Lihat di dunia 3D** membuka frame terakhir pada tick event. **Kembali live** kembali ke head aktif. |
| Eksperimen | Pilih baseline A dan B yang memiliki snapshot asal sama. Pilih indikator untuk grafik batang. Angka menunjukkan nilai A, B dan selisih mutlak. Jika head berbeda, aplikasi menampilkan kedua head dan membatasi pembandingan ke tick terakhir yang dimiliki keduanya. |
| Arsip | Periksa parent, snapshot asal, rentang tick, intervensi dan daftar checkpoint. ID event pada Aktivitas menautkan tindakan ke log audit. |

## Definisi metrik

| Metrik | Satuan dan sumber |
| --- | --- |
| Warga / warga lapar | Orang pada frame terpilih. Ambang pelaporan lapar adalah `hunger >= 6` pada skala 0–12. Ambang ini hanya memengaruhi laporan. |
| Stok fasilitas / gudang | Unit pangan pada frame. Total menjumlahkan ladang, kios dan gudang. Gudang memakai fasilitas `gudang`. Inventori warga tersimpan terpisah. |
| Pangan dikonsumsi | Satu unit per tindakan `eat` yang diterima sesuai aturan domain v1. |
| Transaksi pembelian | Satu transaksi per `buy_food` yang diterima. |
| Tindakan sah / ditolak | Jumlah event keputusan warga yang diterima atau ditolak. Event pembentukan run, fork, dan intervensi ada dalam timeline desa. |
| Perubahan kebutuhan | Nilai observasi sebelum tindakan dan state agen sesudahnya dari trace. Tick 0 belum mempunyai keputusan. |
| Horizon | Level stok dan lapar memakai frame pada tick akhir. Penghitung arus memakai event yang benar-benar dieksekusi sejak pembentukan run itu sampai tick akhir inklusif. Anak mewarisi state checkpoint. Keputusan induk sebelum fork hanya dihitung pada induk. |

Untuk membandingkan dua cabang pada tick yang sama, gunakan skenario pangan Desa Lembah. [Eksperimen A/B dan replay](eksperimen.md)
