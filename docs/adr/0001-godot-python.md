# ADR 0001 · Godot untuk dunia 3D dan Python untuk state simulasi

**Status** Disepakati untuk implementasi Phase 0 berdasarkan [PRD v0.1](../produk/PRD.md).

## Konteks

Desa Lembah harus bisa dijelajahi pada laptop target GTX 1650. Eksperimen juga harus bisa diulang pada konfigurasi yang sama meskipun kecepatan render berubah. Pengembang perlu menguji aturan dunia secara mandiri dari editor 3D.

## Keputusan Phase 0

- Python memiliki state resmi. Fungsi `create_initial_world(run_id=..., seed=...)` membangun state tick 0 menggunakan dataclass beku dan tuple. Domain hanya memakai pustaka standar Python.
- Preset `village_food` menentukan enam ID warga, empat ID fasilitas, lokasi awal dan persediaan dalam urutan tetap. Nilai pangan, lapar, dan kredit adalah parameter simulasi sintetis. Pemanggil memberi ID run secara eksplisit sehingga dua run dapat berbagi seed. Seed berupa integer 32-bit tak bertanda. Inisialisasi ini belum memerlukan undian acak.
- `world_state_v1` menghasilkan salinan untuk pertukaran JSON. Payload memuat `schema_version: 1`. Konsumen dapat mengabaikan field tambahan. Mengganti nama, tipe, atau makna field wajib memerlukan versi kontrak baru. Kontrak menyatakan bentuk dan rentang nilai. Tes domain memeriksa keunikan ID dan kecocokan referensi lokasi.
- Godot 4.5.1 Standard memakai GL Compatibility dengan satuan scene satu meter dan sumbu Y ke atas. Scene pembuka memuat kamera, cahaya, serta geometri bawaan. Papan nama dan jalur menjadi referensi skala yang dapat diganti bertahap saat vertical slice. Aset pihak ketiga yang kelak ditambahkan memerlukan catatan sumber dan lisensi.

## Konsekuensi untuk fase berikutnya

Saat integrasi, Godot akan meminta dan menampilkan state melalui HTTP/JSON pada `127.0.0.1`. Pengiriman perintah membutuhkan serialisasi tambahan, tetapi batas ini memungkinkan pengujian domain dan penggantian presenter secara terpisah. Laju render akan mengatur interpolasi visual. Kemajuan tick tetap menjadi tanggung jawab mesin Python.

Saat siklus agen tersedia, policy akan mengajukan tindakan, validator dunia memeriksanya, lalu mesin menerapkan hasil dan merekam event. Saat persistence tersedia, SQLite akan menyimpan event serta pembaruan head dalam satu transaksi, dengan pemeriksaan versi dan idempotensi. Replay akan membaca rekaman. Direktori application, infrastructure, serta data skenario eksternal akan ditambahkan ketika memiliki implementasi yang membutuhkannya.
