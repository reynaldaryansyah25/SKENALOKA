# SKENALOKA Genesis 3D

## Persyaratan produk v0.1

| Bidang | Keterangan |
| --- | --- |
| Status | Draf untuk implementasi |
| Produk | Skenaloka Genesis |
| Platform awal | Desktop Windows |
| Kategori | Simulasi multiagen 3D dan eksperimen skenario |
| Pengembangan | Pengembang tunggal dengan bantuan AI |
| Arsitektur | Monorepo modular dengan Godot, Python, dan SQLite |

---

## 1. Product Overview

### 1.1 Definisi produk

Skenaloka adalah studio simulasi 3D interaktif yang memungkinkan pengguna menjelajahi lingkungan virtual berisi agen otonom, memahami dasar keputusan masing-masing agen, dan menguji konsekuensi perubahan kondisi dunia.

Rilis Genesis berfokus pada satu desa Indonesia dengan enam warga yang memiliki kebutuhan, tujuan, inventori, dan memori berbeda.

Skenaloka bukan sekadar game kehidupan desa. Dunia 3D berfungsi sebagai representasi visual dari mesin simulasi yang keadaannya dapat disimpan, diperiksa, dijalankan ulang, dan dibandingkan.

### 1.2 Product Vision

**Create Worlds. Give Them Intelligence. Simulate Futures.**

Mengembangkan lingkungan simulasi yang terasa hidup seperti game tetapi memiliki ketelitian dan keterlacakan yang dibutuhkan untuk eksperimen.

### 1.3 Problem Statement

Simulator konvensional sering menuntut pengguna memahami tabel, parameter, dan grafik sebelum dapat mengamati perilaku sistem.

Sebaliknya, game simulasi umumnya mengutamakan pengalaman bermain dan tidak selalu menyediakan kontrol eksperimen, inspeksi keputusan, serta reproduksi hasil.

Skenaloka menggabungkan pengalaman menjelajah 3D dengan kemampuan menguji perubahan secara terstruktur.

Ini adalah hipotesis nilai produk yang perlu diuji melalui demo dan pengguna awal.

### 1.4 Target pengguna

1. **AI Engineer dan Simulation Engineer:** mengevaluasi perilaku multi-agent, policy, dan reproducibility.
2. **Pengajar dan peneliti:** mendemonstrasikan hubungan keputusan individu dengan hasil sistem.
3. **Kreator simulasi dan pengembang game:** mempelajari perilaku NPC yang dapat diperiksa.
4. **Konsultan dan organisasi bisnis:** calon pengguna lanjutan untuk studi keputusan operasional.

**Pengguna utama MVP:** pengembang teknis dan penguji demo yang mampu menjalankan aplikasi desktop.

---

## 2. Goals dan Non-Goals

### 2.1 Tujuan MVP

**G-01 — Immersive 3D World**

Menghasilkan lingkungan desa 3D berskala manusia yang dapat dijelajahi menggunakan kamera interaktif.

**G-02 — Autonomous Agents**

Enam warga mampu mengamati lingkungan terbatas, memilih tindakan, berpindah lokasi, dan menggunakan sumber daya tanpa kendali manual per warga.

**G-03 — Explainable Decisions**

Pengguna dapat memeriksa kebutuhan, observasi, pilihan tindakan, serta faktor yang mendasari keputusan seorang warga.

**G-04 — Persistent Simulation**

Keadaan dunia tetap tersedia setelah aplikasi ditutup dan dibuka kembali.

**G-05 — Branchable Experiments**

Pengguna dapat membuat dua cabang dari checkpoint identik dan memberikan satu intervensi pada salah satunya.

**G-06 — Comparative Analytics**

Pengguna dapat membandingkan metrik dua cabang pada horizon simulasi yang sama.

### 2.2 Di luar scope v0.1

- Editor dunia 3D bebas dengan drag-and-drop bangunan.
- Interior seluruh rumah yang bisa dimasuki.
- Dunia open-world berskala besar.
- Sistem pertarungan, multiplayer, dan misi permainan.
- Simulasi masyarakat dengan ratusan atau ribuan warga.
- Percakapan bebas berbasis LLM.
- Reinforcement learning atau fine-tuning model.
- Integrasi BIM, GIS, IoT, dan data pelanggan.
- Cloud deployment, SaaS, autentikasi multi-user.
- Digital twin yang mengklaim merepresentasikan lokasi nyata.
- Portal pelanggan B2B.

Kemampuan tersebut menjadi kandidat pengembangan setelah MVP teruji.

---

## 3. Product Experience & User Interface

### 3.1 Struktur navigasi

Produk memiliki tiga layar utama:

| Layar | Jenis | Tujuan |
|---|---|---|
| Project Studio | Dashboard 1 | Membuat, memilih, dan membuka proyek simulasi |
| 3D Simulation World | Layar game | Menjelajahi desa, mengikuti warga, dan mengendalikan simulasi |
| Simulation Analytics | Dashboard 2 | Memeriksa hasil, riwayat, dan perbandingan A/B |

Agent Inspector, Experiment Panel, serta Timeline merupakan panel kontekstual, bukan dashboard tambahan.

### 3.2 Project Studio

**Fitur wajib:**
- Membuat proyek dari template `village_food`.
- Membuka proyek lokal yang sudah tersimpan.
- Menampilkan nama proyek dan status terakhir.
- Tombol **Masuk ke Dunia**.

Penyuntingan template dan galeri proyek kompleks tidak masuk MVP.

### 3.3 3D Simulation World

**Tampilan:**
- Lingkungan desa mendominasi layar.
- Kamera bebas dan kamera mengikuti agen.
- Kontrol Play, Pause, Step, Reset, dan Speed.
- Informasi waktu simulasi.
- Label karakter saat dipilih.
- Panel agen yang dapat dibuka dan ditutup.
- Akses ke Experiment Panel dan Analytics.

**Interaksi wajib:**
- Pengguna dapat memilih warga dengan klik.
- Kamera dapat mengikuti warga terpilih.
- Panel agen mengikuti identitas agen meskipun posisi berubah.
- Ketika panel ditutup, dunia tetap terlihat penuh.
- Simulasi tetap berjalan saat pengguna menggerakkan kamera.
- Pause menghentikan kemajuan waktu logis.

### 3.4 Agent Inspector

Menampilkan:

- Identitas dan peran.
- Lokasi, tujuan, dan aktivitas.
- Lapar, inventori pangan, dan kredit.
- Observasi serta memori terakhir.
- Kandidat tindakan dan dasar pemilihannya.
- Hasil tindakan terakhir, termasuk penolakan.

Panel tidak boleh mengarang alasan keputusan. Data penjelasan berasal dari rekaman keputusan mesin simulasi.

### 3.5 Simulation Analytics

Menampilkan:
- Identitas dan checkpoint asal cabang A/B.
- Intervensi yang diterapkan.
- Waktu atau tick pembandingan.
- Jumlah warga lapar.
- Stok pangan gudang.
- Jumlah pangan yang dikonsumsi.
- Jumlah transaksi.
- Selisih metrik A terhadap B.
- Akses ke event yang mendasari metrik.

Data sintetis harus ditandai sebagai simulasi, bukan statistik desa nyata.

---

## 4. World Design Requirements

### 4.1 Lingkungan awal

**Nama lingkungan:** Desa Lembah

**Tempat fungsional:**
- Ladang.
- Gudang pangan.
- Kios desa.
- Bengkel.

**Elemen lingkungan:**
- Beberapa rumah.
- Jalan dan persimpangan.
- Halaman dan pagar.
- Pohon serta vegetasi tropis.
- Area aktivitas warga.
- Pencahayaan pagi dengan bayangan sederhana.

Lingkungan harus menyerupai desa Indonesia yang masuk akal dalam skala dan tata ruang, bukan maket isometrik.

### 4.2 Aturan peta

- Setiap fasilitas memiliki ID stabil.
- Setiap fasilitas memiliki titik interaksi.
- Jalan direpresentasikan sebagai jaringan titik atau node.
- Agen hanya menggunakan rute yang terhubung.
- Data jalan logis menggunakan koordinat yang konsisten dengan world space Godot.
- Bangunan harus memiliki collision yang tidak menghalangi rute resmi.
- Rute dan titik interaksi dapat diperiksa melalui mode debug pengembangan.

### 4.3 Visual Target

**Target visual:** grounded semi-realistic Indonesian village.

Aset dipilih agar memiliki gaya, skala, dan kualitas material yang konsisten. Animasi serta gerakan karakter harus masuk akal.

Model GLB/glTF siap pakai diperbolehkan, selama lisensi sesuai dan dicatat.

Blender tidak diwajibkan pada tahap pertama.

---

## 5. Multi-Agent Intelligence Requirements

### 5.1 Model agen

Masing-masing warga memiliki:

| Properti | Keterangan |
|---|---|
| `agent_id` | Identitas unik dan stabil |
| `role` | Peran warga |
| `position` | Posisi logis |
| `hunger` | Kebutuhan makan, skala 0–12 |
| `food_inventory` | Pangan yang dibawa |
| `credits` | Kredit virtual |
| `current_goal` | Tujuan saat ini |
| `current_action` | Aktivitas yang sedang dijalankan |
| `memory` | Observasi terakhir yang diketahui |
| `policy_state` | Data internal policy yang diperlukan |

### 5.2 Decision Engine

**Metode v0.1:** deterministic Utility AI berbasis aturan dan skor.

Setiap agen:
1. Menerima observasi lokal.
2. Memperbarui memori.
3. Mengidentifikasi kebutuhan yang relevan.
4. Membentuk kandidat tindakan.
5. Menghitung skor keputusan.
6. Memilih kandidat dengan aturan tie-break stabil.
7. Mengirim usulan tindakan ke validator dunia.
8. Menerima hasil dan memperbarui keadaan.

Tindakan minimal:
- `move`
- `eat`
- `collect_food`
- `work`
- `buy_food`
- `wait`

Keputusan yang tidak valid harus ditolak tanpa membuat perubahan state ilegal.

### 5.3 Memory System

Memori tahap awal berbentuk data terstruktur, bukan vector database.

Contoh isi:
- Lokasi yang pernah dikunjungi.
- Stok terakhir yang diamati.
- Waktu pengamatan.
- Hasil pembelian atau pekerjaan terakhir.

Memori hanya boleh diperbarui oleh observasi dan kejadian yang diketahui agen.

### 5.4 Movement & Animation

Python mengendalikan posisi logis dan kemajuan perjalanan.

Godot bertanggung jawab terhadap:
- Interpolasi posisi karakter.
- Rotasi arah berjalan.
- Animasi idle, berjalan, dan beraktivitas.
- Kamera mengikuti karakter.

Hasil simulasi tidak boleh bergantung pada frame rate grafis.

### 5.5 Ekstensi AI di masa depan

Struktur policy harus dapat diperluas menjadi:
- Rule-based Policy.
- Utility Policy.
- LLM-assisted Planning.
- Learned Policy.

**LLM tidak diwajibkan untuk rilis v0.1.**

Setiap policy baru harus dapat diuji terhadap skenario, metrik, dan batasan dunia yang sama.

---

## 6. Simulation Engine Requirements

### 6.1 Source of Truth

Python menjadi satu-satunya sumber kebenaran untuk:
- Tick dan waktu model.
- Kebutuhan serta keadaan agen.
- Posisi dan perjalanan logis.
- Inventori, kredit, dan persediaan.
- Aturan transaksi.
- Hasil keputusan.
- Riwayat eksperimen.

Godot bertindak sebagai presenter visual dan antarmuka pengguna.

### 6.2 Simulation Loop

Urutan utama setiap tick:

**Observe → Propose → Validate → Apply → Record → Publish State**

Aturan:
- Tick meningkat secara konsisten.
- Aksi diproses dengan urutan deterministik.
- Nilai stok dan kredit tidak boleh negatif.
- Perubahan stok mengikuti operasi yang sah.
- Satu sumber daya terakhir tidak boleh diterima dua agen sekaligus.
- Seed dan state generator acak disimpan bila dipakai.

### 6.3 Action & Event

Sistem membedakan:
- `ActionProposal`: tindakan yang diinginkan agen.
- `ActionResult`: diterima atau ditolak beserta alasan.
- `WorldEvent`: perubahan yang benar-benar terjadi.

Setiap event memiliki identitas run, urutan, tick, pelaku, dan payload.

---

## 7. Snapshot, Replay & Experiment Requirements

### 7.1 Snapshot

Snapshot menyimpan keadaan yang diperlukan untuk melanjutkan simulasi, meliputi:
- Versi skenario dan aturan.
- Tick.
- Semua agen dan memori.
- Stok, kredit, dan transaksi terkait.
- Rute atau perjalanan aktif.
- Keadaan generator acak.
- Referensi riwayat asal.

### 7.2 Replay

Replay membaca keadaan yang telah direkam tanpa meminta policy memilih ulang.

Replay tidak boleh mengubah head run aktif.

### 7.3 Branching

Skenario demonstrasi pertama:

**Eksperimen: Penambahan Pangan Desa**

- Jalankan desa sampai tick 4.
- Buat snapshot.
- Fork A: tanpa intervensi.
- Fork B: tambahan 12 unit pangan pada gudang.
- Jalankan kedua cabang 12 tick.
- Bandingkan hasil pada tick 16.

Intervensi hanya boleh terjadi satu kali pada B.

### 7.4 Persistence

Gunakan SQLite lokal untuk menyimpan:
- Proyek.
- Run dan parent run.
- Event.
- Snapshot.
- Command/idempotency key.
- Metadata versi skenario.

Penulisan event dan pembaruan head dilakukan dalam satu transaksi database.

---

## 8. Technical Architecture

### 8.1 Technology Stack

| Layer | Teknologi |
|---|---|
| Desktop 3D | Godot 4.x |
| Scripting visual | GDScript |
| Simulation Engine | Python 3.11+ |
| Decision System | Python Utility AI |
| Memory | Python structured state |
| Local API | HTTP/JSON, loopback |
| Persistence | SQLite |
| Testing | pytest, Ruff, Godot headless |
| CI | GitHub Actions |
| Version Control | Git |
| 3D Assets | GLB/glTF dan scene Godot |

Versi dependency dan Godot yang dipakai harus dipastikan kompatibel, kemudian dicatat dalam dokumentasi proyek.

### 8.2 Repository Contract

Pohon berikut merekam rancangan v0.1. Struktur implementasi saat ini tersedia pada [peta repositori](../../README.md#isi-repositori).

```text
skenaloka/
├── apps/desktop/
│   ├── project.godot
│   ├── main/
│   ├── world/village/
│   ├── agents/villager/
│   ├── ui/
│   ├── assets/
│   └── integration/
├── backend/
│   ├── pyproject.toml
│   ├── src/skenaloka_sim/
│   │   ├── domain/
│   │   ├── application/
│   │   ├── infrastructure/
│   │   └── api/
│   └── tests/
├── contracts/v1/
├── scenarios/village_food/
├── docs/
├── scripts/
├── .github/workflows/
├── README.md
└── LICENSE
```

**Aturan dependency:**
- Domain tidak mengimpor Godot, SQLite, HTTP, atau framework API.
- Application menggunakan domain dan interface penyimpanan.
- Infrastructure mengimplementasikan akses SQLite.
- API menerjemahkan perintah dan respons ke kontrak v1.
- Godot menggunakan kontrak API tanpa mengubah data resmi secara sepihak.
- Data runtime pengguna tidak disimpan dalam Git.

### 8.3 Local API

Operasi awal:
- Membuat atau membuka proyek.
- Membaca keadaan dunia.
- Menjalankan atau menjeda simulasi.
- Memajukan sejumlah tick.
- Membuat snapshot.
- Melakukan restore/fork.
- Membaca event dan metrik.
- Membandingkan cabang.

API hanya mendengarkan pada `127.0.0.1` untuk MVP lokal. Setiap operasi mutasi memvalidasi input, versi head, serta identitas permintaan.

### 8.4 Data Contracts

Semua payload lintas Godot–Python memiliki `schema_version`.

Kontrak minimum:
- `commands.schema.json`
- `world_state.schema.json`
- `events.schema.json`

Perubahan yang mematahkan kompatibilitas membutuhkan versi skema baru.

---

## 9. Functional Acceptance Criteria

| ID | Kriteria kelulusan |
|---|---|
| AC-01 | Proyek berhasil dibuka sesuai README pada instalasi pengembangan yang bersih. |
| AC-02 | Desa 3D memiliki fasilitas fungsional, jalan terhubung, kamera jelajah, dan collision. |
| AC-03 | Enam agen dapat menjalankan keputusan mandiri selama minimal 200 tick tanpa invariant domain gagal. |
| AC-04 | Memilih warga menampilkan identitas, kebutuhan, tujuan, observasi, dan dasar keputusan yang sesuai state. |
| AC-05 | Agen terlihat mencapai titik layanan sebelum tindakan yang mensyaratkan kedatangan dijalankan. |
| AC-06 | Play, Pause, Step, dan Speed memengaruhi waktu model dengan benar; frame rate tidak memengaruhi hasil logis. |
| AC-07 | Transaksi stok dan kredit valid; aksi ilegal tidak memberikan efek samping. |
| AC-08 | Menutup lalu membuka ulang proyek memulihkan tick, agen, persediaan, dan state perjalanan secara konsisten. |
| AC-09 | Replay menghasilkan state rekaman yang cocok tanpa menjalankan ulang policy. |
| AC-10 | Fork A/B memakai checkpoint identik; intervensi +12 hanya masuk B dan tidak terduplikasi. |
| AC-11 | Run A/B tanpa intervensi tambahan menghasilkan state logis yang setara dengan seed, konfigurasi, dan horizon identik. |
| AC-12 | Analytics menggunakan tick setara dan metrik yang dapat ditelusuri ke event. |
| AC-13 | Tes unit, integrasi, regresi, dan smoke test Godot yang telah ditetapkan lulus. |
| AC-14 | README, dokumentasi arsitektur, lisensi aset, dan rekaman demo tersedia. |

---

## 10. Non-Functional Requirements

**Performance**

Sasaran awal: 30 FPS pada resolusi 720p dan setelan grafis yang sesuai dengan laptop GTX 1650, untuk desa dan enam agen.

Ini merupakan target pengujian, bukan angka performa yang sudah terverifikasi. Ukur pula waktu tick, RAM, VRAM, dan FPS pada perangkat aktual.

**Reliability**

- State database tidak rusak akibat kegagalan transaksi.
- Save/restart memiliki hasil konsisten.
- Permintaan berulang tidak menghasilkan efek ganda.
- Replay mendeteksi data yang tidak sesuai dengan checksum atau hash yang ditetapkan.

**Usability**

- Pengguna dapat masuk ke desa, memilih warga, dan mengamati aktivitas tanpa membaca dokumentasi teknis.
- Informasi teknis bisa disembunyikan.
- Kesalahan API atau penyimpanan menampilkan pesan yang dapat ditindaklanjuti.

**Security & Privacy**

- Offline-first.
- Tidak membutuhkan akun cloud.
- Tidak mengirim data simulasi tanpa tindakan eksplisit pengguna.
- Tidak menyimpan API key dalam repository.
- Aset hanya digunakan sesuai lisensinya.

**Maintainability**

- Modul mempunyai tanggung jawab jelas.
- Fungsi domain utama dapat diuji tanpa menjalankan engine 3D.
- Perubahan skema terdokumentasi.
- Keputusan arsitektur penting dicatat sebagai ADR.

---

## 11. Development Roadmap

Estimasi berikut merupakan anggaran perencanaan awal, bukan hasil pengukuran proyek.

| Fase | Deliverable | Perkiraan usaha |
|---|---|---:|
| 0. Foundation | Repo, environment, kontrak awal, CI dasar | 8–15 jam |
| 1. 3D Vertical Slice | Lingkungan desa kecil, kamera, karakter dan animasi | 30–50 jam |
| 2. Agent Intelligence | State, Utility AI, memori, validasi tindakan, tes | 25–40 jam |
| 3. Integration | API lokal, sinkronisasi state, inspector dan kontrol | 20–35 jam |
| 4. Experiment Engine | SQLite, snapshot, replay, A/B, regression tests | 35–55 jam |
| 5. Analytics & Release | Dashboard, profiling, QA, dokumentasi dan demo | 30–55 jam |

**Total indikatif: 148–250 jam.**

Dengan konsistensi 1–2 jam sehari, ini proyek beberapa bulan. Kualitas aset 3D, debugging integrasi, dan kemampuan hardware dapat membuat realisasinya lebih lama.

### Urutan prioritas

**P0:** Satu karakter berjalan dengan benar di desa 3D.

**P1:** Karakter memilih tujuan sendiri dan dunia mencatat akibat tindakannya.

**P2:** Enam agen, inspeksi keputusan, dan save/restart.

**P3:** Snapshot, A/B, dan analitik perbandingan.

**P4:** Penyempurnaan visual, distribusi, serta pengujian pengguna.

---

## 12. Success Metrics

### Product Metrics

- Penguji dapat menjelajahi desa.
- Penguji dapat mengikuti minimal satu agen dan memahami alasan tindakan tertentu melalui rekamannya.
- Penguji dapat menyelesaikan eksperimen A/B tanpa mengubah database atau kode secara manual.
- Hasil simulasi dan skenario dapat direproduksi pada versi program dan konfigurasi yang sama.

### Engineering Metrics

- CI utama berhasil.
- Seluruh invariant domain dan pengujian regresi lulus.
- Tidak ada perubahan state ilegal selama uji 200 tick.
- Replay dan restore konsisten.
- Performa di perangkat target dicatat secara terukur.

### Business Validation

- Minimal tiga calon pengguna dapat memahami manfaat demo.
- Tercatat keputusan nyata apa yang ingin mereka uji.
- Ada pembandingan terhadap alat yang mereka pakai saat ini.
- Kesediaan membayar diuji terpisah, tanpa menyimpulkan bahwa ketertarikan pada visual sama dengan permintaan komersial.

---

## 13. Risks & Mitigation

| Risiko | Mitigasi |
|---|---|
| Target grafis melampaui kemampuan laptop | Batasi luas peta, gunakan aset teroptimasi, profil FPS/VRAM sejak fase 1 |
| Integrasi Godot–Python rumit | Mulai dengan satu kontrak state dan satu perintah advance |
| Scope terlalu luas | Kunci jumlah agen, fasilitas, dan intervensi untuk MVP |
| Agen terlihat hidup tetapi keputusan tidak valid | Jadikan domain validator dan regression tests sebagai syarat utama |
| Replay tidak konsisten | Pisahkan waktu model dari frame render; simpan keadaan RNG dan policy |
| Waktu pengembangan membengkak | Selesaikan satu vertical slice sebelum menambah fitur |
| Aset tidak boleh didistribusikan | Simpan sumber/lisensi aset dan gunakan placeholder bila hak pakai belum jelas |

---

## 14. Definition of Done

Skenaloka Genesis 3D v0.1 dianggap selesai jika pengguna dapat:

1. Membuka proyek Desa Lembah.
2. Menjelajahi lingkungan 3D seperti game.
3. Mengamati enam warga yang melakukan aktivitas mandiri.
4. Memilih dan mengikuti satu warga.
5. Memeriksa dasar serta hasil keputusannya.
6. Menyimpan dan membuka kembali keadaan dunia.
7. Membuat dua cabang eksperimen dari checkpoint yang sama.
8. Menambahkan 12 pangan hanya pada cabang B.
9. Membandingkan metrik kedua cabang pada tick yang sama.
10. Mereproduksi demonstrasi melalui dokumentasi dan tes yang tersedia.

**Batas klaim:** MVP membuktikan kemampuan simulator sintetis. Produk belum dikategorikan sebagai digital twin atau alat prediksi keadaan desa nyata tanpa kalibrasi dan validasi data lapangan.

---

**Dokumen:** SKENALOKA-PRD-001  
**Versi:** 0.1 — Initial Implementation Draft  
**Status keputusan:** Usulan rancangan untuk disepakati sebelum implementasi besar.
## Catatan penerimaan Phase 5

Kriteria AC-12 menggunakan horizon bersama dan penghitung tindakan sejak awal cabang. Warga lapar didefinisikan untuk pelaporan sebagai agen dengan lapar minimal 6 dari 12. Ringkasan stok mencakup fasilitas pemasok pangan. Nilai pembelian dan konsumsi dihitung dari hasil tindakan sah. [Definisi metrik](../panduan/studio-analytics.md)

Studio, dunia desa, dan Analytics merupakan tiga tujuan navigasi dalam satu aplikasi Godot. Skema SQLite 2 menyimpan beberapa proyek dalam satu pustaka pengguna dengan satu jam aktif. Bukti penerimaan lokal, profil perangkat, dan status kandidat tersedia pada [hasil Phase 5](../riwayat/verification-phase5.md) dan [catatan rilis](../teknis/rilis.md).
