# Membandingkan dua simulasi pangan

Eksperimen ini mengukur dampak penambahan 12 unit pangan di gudang. Kedua cabang dimulai dari warga, waktu, dan persediaan yang sama.

## Membuat cabang

1. Buat proyek Desa Lembah dengan seed 42. Dari tick 0, tekan **Langkah** empat kali. Waktu model telah berjalan 20 menit.
2. Buka **Eksperimen**, simpan checkpoint pada tick 4, pilih checkpoint tersebut, lalu gunakan **Fork A/B**.
3. Aktifkan cabang A. Majukan 12 tick sampai tick 16 dan catat stok gudang.
4. Aktifkan cabang B. Pada tick 4 gunakan **+12 pangan (B)**, lalu majukan cabang ini sampai tick 16.
5. Di **Analytics → Eksperimen**, pilih pasangan A dan B. Pada skenario ini stok akhir gudang adalah 4 unit di A dan 16 unit di B. Periksa pula konsumsi dan jumlah warga lapar untuk memahami dampaknya.

## Meninjau hasil

Pilih cabang dan tick untuk membuka replay. **Kembali live** mengembalikan tampilan ke run aktif. **Restore** membuat run anak dari checkpoint, sehingga Anda dapat melanjutkan simulasi dari kondisi yang disimpan. [Definisi metrik](studio-analytics.md)

## Membuka contoh siap pakai

Di PowerShell, buka folder **Skenaloka** dari kit yang sudah diekstrak. Gunakan nama database baru untuk contoh ini.

```powershell
$demo = "$env:LOCALAPPDATA\Skenaloka\demo-pangan.sqlite3"
py -3 scripts/demo.py --db $demo
& '.\Mulai Skenaloka.cmd' --db $demo
```

Generator contoh mengisi dua cabang hingga tick 16 dan menolak menimpa berkas yang sudah ada.
