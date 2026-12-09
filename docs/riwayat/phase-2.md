# Phase 2 · Enam warga mengambil keputusan

Dari tick 0, setiap warga memakai keadaan dirinya dan ingatan tentang fasilitas yang pernah ia datangi. Pada run `desa-demo` dengan seed 42, keenam warga mengambil masing-masing 200 keputusan dalam 1.000 menit model. Wati membeli pangan empat kali. Budi menempuh 40 ruas jalan. Sari dan Joko tetap di ladang, tempat mereka dapat bekerja dan memperoleh pangan. [Keluaran CLI untuk 200 tick](../evidence/phase-2/run-200.txt)

## Reproduksi

Setelah [instalasi lokal](../teknis/pengembangan.md#instalasi), gunakan PowerShell dari root repositori.

```powershell
$python = ".\.venv\Scripts\python.exe"
& $python -m skenaloka_sim --run-id desa-demo --seed 42 --ticks 200
& $python -m skenaloka_sim --run-id desa-demo --seed 42 --ticks 1 --inspect warga-01
& $python -m skenaloka_sim --run-id desa-demo --seed 42 --ticks 1 --trace
& $python -m pytest -q backend/tests
```

Perintah inspeksi memperlihatkan pilihan Sari pada tick 1. Ia melihat 6 pangan di ladang. Mengumpulkan pangan dan bekerja masing-masing mendapat skor 18. Kunci pemecah seri untuk mengumpulkan pangan bernilai lebih kecil. Validator menerima usulan tersebut. Stok ladang turun dari 6 ke 5 dan inventori Sari naik dari 1 ke 2. Pada tick yang sama, Joko memilih beristirahat dengan energi awal 4. [Enam rekaman asli tick 1 dalam JSON Lines](../evidence/phase-2/keputusan-tick-1.jsonl)

## Aturan satu tick

1. Seluruh warga mengamati **state awal tick**. Observasi berisi state pribadi dan fasilitas pada simpul yang sedang ditempati. Di ruas perjalanan, agen berhenti pada sebuah simpul jalan dan observasi fasilitas bernilai `null`. Tata jalan, letak fasilitas, tempat kerja sesuai peran, dan harga beli adalah pengetahuan publik.
2. Agen memperbarui entri stok dan waktu pengamatan di lokasi itu. Entri lokasi lain mempertahankan nilai terakhir. Ingatan tentang lokasi kosong yang berumur 12 tick dapat memicu kunjungan ulang. Setiap agen juga menyimpan hasil tindakannya yang terakhir.
3. Policy membentuk kandidat yang masuk akal berdasarkan informasi tersebut. Setiap kandidat membawa tujuan, tujuan akhir perjalanan, usulan untuk tick ini, serta faktor bernama dengan kontribusi skor bilangan bulat. Kebutuhan pangan, rasa lapar, kelelahan, bekal, penghasilan, pengetahuan stok, harga, dan jarak memengaruhi pilihan. Tiap ruas menuju tujuan mengurangi skor sebesar 4.
4. Policy memilih skor tertinggi. Saat seri, ia memilih kunci BLAKE2s terkecil dari seed, ID warga, tujuan, dan fasilitas tujuan. Nama tujuan dan ID tujuan memecahkan seri jika kunci hash juga sama. Kunci dan skor semua kandidat tersimpan dalam rekaman.
5. Validator memproses usulan menurut **ID warga menaik** menggunakan stok, kredit, energi, dan posisi aktual saat giliran warga itu tiba. Hasil ditolak menyimpan kode alasan. Aksi yang ditolak tidak menghabiskan energi, pangan, atau kredit. Waktu dan metabolisme tetap maju untuk semua warga.
6. Setiap tick bernilai lima menit model. Setiap tick ketiga menambah lapar satu poin setelah resolusi tindakan, sampai batas 12. Event memuat run, nomor urut, tick, pelaku, observasi, memori saat memilih, keputusan, hasil, state warga sesudahnya, serta kondisi fasilitas lokal sebelum dan sesudah resolusi.

| Tindakan diterima | Syarat dan efek |
| --- | --- |
| `move` | Target harus bertetangga langsung. Posisi menjadi koordinat simpul target. Biaya 1 energi. |
| `eat` | Mengonsumsi 1 pangan dari inventori dan menurunkan lapar hingga 5 poin, dengan batas bawah 0. |
| `collect_food` | Memindahkan 1 pangan dari ladang atau gudang ke inventori warga di sana. Biaya 1 energi. |
| `work` | Di tempat kerja sesuai peran, 2 energi menghasilkan 2 kredit upah. Kerja di ladang juga menghasilkan 2 pangan untuk stok ladang. |
| `buy_food` | Di kios, 2 kredit berpindah dari pembeli ke kas kios dan 1 pangan berpindah ke inventori pembeli. Biaya 1 energi. |
| `wait` | Memulihkan hingga 4 energi, dengan batas atas 12. |

Harga, upah, laju produksi, laju metabolisme, dan tingkat energi awal adalah asumsi skenario sintetis. Upah merupakan sumber kredit dalam pembukuan. Produksi ladang dan konsumsi adalah sumber dan pengurang total pangan. Kios dan gudang memiliki stok awal terbatas. Peran pengangkut bekerja di gudang. Pengangkutan pasokan antarfasilitas belum dimodelkan.

## Pemakaian dari Python

```python
from skenaloka_sim import create_initial_world, step
from skenaloka_sim.api.inspection import inspection_record

initial = create_initial_world(run_id="desa-demo", seed=42)
tick = step(initial)
record = inspection_record(tick.events[0])
print(record["result"], tick.world.elapsed_minutes)
```

`step` menerima state beku dan mengembalikan state baru beserta tuple event. Pemanggilan berulang dengan input dan policy deterministik yang sama menghasilkan nilai yang sama. CLI menulis jejak ke stdout ketika `--trace` dipilih. Pemanggil yang memerlukan riwayat dapat menyimpan event yang dikembalikan setiap langkah.

Policy pengganti mengimplementasikan `decide(observation, memory, seed) -> Decision` dan diberikan melalui `step(world, policy=...)`. Kandidat pertama adalah pilihan policy. Mesin mengikat pelaku ke giliran warga dan memvalidasi usulan dengan aturan dunia yang sama. Tes menyuntikkan policy yang sengaja meminta pembelian jarak jauh dan memeriksa penolakan beserta saldonya. [Antarmuka policy](../../backend/src/skenaloka_sim/domain/policy.py) · [Validator dan efek tindakan](../../backend/src/skenaloka_sim/domain/rules.py)

## Verifikasi dan batas fase

- Pada Python 3.11.15 dan 3.12.10, masing-masing eksekusi pytest meluluskan 36 tes. Ruff lint dan pemeriksaan format meluluskan seluruh 19 berkas Python.
- Regresi 200 tick memeriksa 1.200 ID event unik, enam keputusan per tick, konsistensi waktu, batas kebutuhan, saldo setiap warga dan fasilitas, serta perubahan total pangan dan kredit. Bentuk JSON state awal Phase 0 tetap diterima. Rekaman keputusan dan state berjalan juga diuji terhadap skema v1.
- Run biasa seed 42 menghasilkan 1.200 tindakan diterima. Tes persaingan menempatkan dua warga pada satu unit terakhir di ladang maupun kios. Keduanya melihat stok awal yang sama. Warga pertama memperoleh pangan, warga kedua menerima `out_of_stock`, dan hanya pembelian yang berhasil memindahkan kredit.
- Pada Python 3.11.15 dan 3.12.10 dengan nilai `PYTHONHASHSEED` berbeda, seluruh keluaran `--trace` untuk 200 tick identik. SHA-256 JSON Lines UTF-8 dengan akhir baris LF adalah `ee9ad714c0e0614108ef72ab87e512dd3588ce0a75c50f214d35840aaa3229b7`.
- Dua smoke test Godot 4.5.1 lulus. Tes peta Python membandingkan koordinat sebelas marker dan sepuluh ruas dengan sumber desa Phase 1. Gerak logis saat ini diskret per ruas. Scene Godot masih menjalankan koreografi satu warga dari Phase 1.
- Urutan ID yang tetap memberi prioritas pada ID lebih kecil saat terjadi persaingan serentak. Rekaman saat ini berada dalam memori proses atau keluaran CLI. Tampilan enam agen di Godot, penyimpanan run, dan replay merupakan pekerjaan fase berikutnya.
