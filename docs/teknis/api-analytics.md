# API Project Studio dan Analytics

Gunakan prefix `http://127.0.0.1:8765/v1` di development. Launcher memilih port loopback kosong. Kontrak permintaan, tanda terima, dan data tersedia pada `contracts/v1/{commands,session,dashboard}.schema.json`.

| Path | Respons |
| --- | --- |
| `GET /projects`, `GET /projects/{id}` | Katalog, proyek aktif, template, atau satu project summary. Arsip v1 yang dimigrasikan menampilkan waktu simpan lama sebagai `null` hingga commit berikutnya. |
| `POST /commands` | `create_project` membutuhkan `name` dan `template: "village_food"`. `open_project` membutuhkan `project_id`. Keduanya memakai `schema_version`, `request_id`, `run_id`, dan `expected_version` dari proyek aktif. Receipt memuat ID run tujuan, versi pada proyek tujuan, dan `details.project_id`. |
| `GET /analytics/{run}/overview?tick=N` | Identitas, ringkasan, metrik, warga dan seri stok hingga N. Tanpa query, memakai head. |
| `GET /analytics/{run}/timeline?agent=ID&before=S&tick=N` | Semua parameter opsional. Halaman terbaru dahulu, cursor eksklusif, total sah/ditolak pada horizon terpilih, dan perubahan kebutuhan. |
| `GET /analytics/{run}/event?sequence=S` | Event audit lengkap dan trace keputusan bila event dihasilkan warga. |
| `GET /analytics/{A}/compare?other={B}` | Metadata checkpoint, horizon bersama, intervensi aktual, nilai per cabang dan selisih mutlak. |
| `GET /runs`, `/snapshots`, `/runs/{id}/history?tick=N` | Navigasi arsip Phase 4 pada proyek aktif. |

Pembacaan Analytics memverifikasi arsip di bawah kunci sesi yang sama dengan tick, sehingga satu respons memiliki batas waktu model yang konsisten. Run proyek lain menghasilkan 404. Pasangan cabang tidak sesuai menghasilkan 400. Kegagalan integritas arsip menghasilkan 503. Coba **Segarkan** setelah backend tersedia kembali. Perintah yang konfirmasinya terputus dapat diulang dengan ID dan body semula.


## Mengisi database demo dari repositori

Dari root repositori, pilih nama berkas **baru** di lokasi yang dapat ditulis. Generator menolak menimpa proyek yang sudah ada.

```powershell
$demo = "$env:LOCALAPPDATA\Skenaloka\demo-pangan.sqlite3"
.\.venv\Scripts\python.exe scripts/demo.py --db $demo
.\.venv\Scripts\python.exe scripts/launch.py --db $demo
```

Pada ZIP yang sudah diekstrak, jalankan `py -3 scripts/demo.py --db $demo` dan `py -3 launch.py --db $demo` dari folder **Skenaloka**.

Buka **Masuk ke dunia 3D → Analytics → Eksperimen**. Kedua cabang dimulai di tick 4 dan berakhir pada tick 16. Pada run verifikasi, gudang A/B berisi 4/16 pangan, konsumsi 6/6 unit, pembelian 1/1, dan warga lapar 0/0. Hasil di aplikasi berasal dari database yang dibuka. [Langkah membuat cabang sendiri](../panduan/eksperimen.md)
