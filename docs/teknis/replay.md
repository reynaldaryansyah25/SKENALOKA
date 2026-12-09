# Checkpoint, replay, dan eksperimen pangan Desa Lembah

Run menyimpan riwayat satu simulasi. Checkpoint merekam keadaan pada tick tertentu dan menjadi asal untuk restore atau pembentukan dua cabang. [Percobaan di aplikasi](../panduan/eksperimen.md) · [Pengembangan lokal](pengembangan.md)

## Operasi HTTP/JSON v1

Semua path di bawah menggunakan `http://127.0.0.1:8765`. Header POST adalah `Content-Type: application/json`.

| Operasi | Respons |
| --- | --- |
| `GET /v1/projects`, `/v1/runs`, `/v1/snapshots` | Daftar entitas proyek yang terbuka. Metadata run mencakup asal, fork tick, head dan intervensi. |
| `GET /v1/state` atau `/v1/active` | Head aktif, versi, mode live, world, trace, ringkasan event dan katalog. Cursor keputusan Phase 3 tetap tersedia melalui `?run_id=…&after=N`. |
| `GET /v1/snapshots/{id}` | Verifikasi dan baca metadata beserta frame checkpoint lengkap. |
| `GET /v1/runs/{id}/state` | Frame terakhir run pilihan, termasuk cabang yang sedang tidak aktif. |
| `GET /v1/runs/{id}/history?tick=N` | Frame terakhir yang direkam pada tick N serta hingga 30 event audit pada atau sebelum tick itu. Mode respons adalah replay. |
| `GET /v1/runs/{id}/events?after=N` | Halaman hingga 128 event audit terurut dengan payload penuh. Lanjutkan dari `sequence` terakhir hingga `head_sequence`. |
| `POST /v1/commands` | Perintah dasar `play`, `pause`, `step`, `reset`, `speed` beserta operasi di bawah. |

| `command` | Field tambahan | Hasil |
| --- | --- | --- |
| `checkpoint` | — | `details.snapshot_id` merujuk frame aktif |
| `restore` | `snapshot_id` | `run_id` menunjuk anak baru yang aktif dan dijeda |
| `fork_ab` | `snapshot_id` | `details.A` dan `details.B` berisi ID baru. Run aktif dijeda. |
| `switch_run` | `target_run_id` | Run tujuan aktif dan dijeda |
| `add_food_12` | — | Gudang pada B aktif menerima 12 pangan tepat sekali |

Contoh PowerShell ini **membuat satu checkpoint** di head live. Gunakan ID serta versi dari pembacaan aktual. Simpan nilai `$body` untuk mengulang permintaan yang konfirmasinya hilang.

```powershell
$api = 'http://127.0.0.1:8765/v1'
$head = Invoke-RestMethod "$api/active"
$body = @{
  schema_version = 1
  command = 'checkpoint'
  request_id = [guid]::NewGuid().ToString('N')
  run_id = $head.world.run_id
  expected_version = $head.version
} | ConvertTo-Json
$receipt = Invoke-RestMethod "$api/commands" -Method Post -ContentType 'application/json' -Body $body
Invoke-RestMethod "$api/snapshots/$($receipt.details.snapshot_id)"
```

Payload `fork_ab` berikut menggambarkan field lengkap. Ganti ID contoh dan versi sesuai proyek.

```json
{"schema_version":1,"request_id":"fork-pangan-01","run_id":"run-induk","expected_version":5,"command":"fork_ab","snapshot_id":"checkpoint-t4"}
```

Perintah yang sudah commit mengembalikan tanda terima identik setelah retry, termasuk setelah restart. Benturan versi, pemakaian ulang ID untuk payload berbeda, dan intervensi kedua menghasilkan HTTP 409. Field salah menghasilkan 400, ID/tick yang belum tersimpan menghasilkan 404, dan kegagalan SQLite atau integritas arsip menghasilkan 503. Setelah konflik versi, baca kembali head sebelum menerbitkan perintah baru. Godot dapat mengulang permintaan Pause setelah konflik terkonfirmasi selama run tujuan masih aktif dan berjalan.

Riwayat tiap anak dimulai pada fork tick. Gunakan ID parent untuk membaca tick sebelum percabangan. Bila intervensi terjadi pada tick yang sama dengan checkpoint, pembacaan historis berdasarkan tick menunjukkan keadaan terakhir pada tick tersebut. Pembacaan checkpoint memakai nomor frame spesifik dan tetap menunjukkan keadaan saat disimpan. Memanggil endpoint riwayat membaca rekaman tanpa menjalankan policy atau mengubah run aktif.

[Pengujian persistensi pada Phase 4](../riwayat/phase-4.md) · [Arsitektur penyimpanan](arsitektur.md)
