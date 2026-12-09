extends RefCounted

const PROFILES = {
  "warga-01": {
    "id": "sari",
    "nama": "Sari",
    "peran": "Petani",
    "watak": "Antisipatif dan penyayang",
    "gestur": "Langkah pendek di pematang. Ujung kaki mencari tanah padat sebelum berat badan berpindah.",
    "rutinitas": {
      "pagi": "Memilah bibit di tepi petak",
      "siang": "Memeriksa air dan berteduh saat makan",
      "sore": "Mengikat sisa bibit untuk esok",
      "malam": "Menyiapkan bekal di rumah"
    }
  },
  "warga-02": {
    "id": "joko",
    "nama": "Joko",
    "peran": "Petani",
    "watak": "Tekun dan mudah larut dalam pekerjaan",
    "gestur": "Langkah terukur mengikuti baris. Kepala berhenti lebih dahulu saat ia melihat bercak.",
    "rutinitas": {
      "pagi": "Menyusuri baris padi dari ujung petak",
      "siang": "Membandingkan helai daun lalu beristirahat di tepi sawah",
      "sore": "Menandai petak yang perlu diperiksa lagi",
      "malam": "Membersihkan alat di teras"
    }
  },
  "warga-03": {
    "id": "wati",
    "nama": "Wati",
    "peran": "Pedagang",
    "watak": "Ramah dan cepat membaca kebutuhan",
    "gestur": "Bahu dan mata beralih ke pelanggan sebelum kaki berputar. Kemasan dibawa dekat badan.",
    "rutinitas": {
      "pagi": "Membuka daun warung dan menata rak",
      "siang": "Melayani pembeli lalu mengisi kembali meja",
      "sore": "Menghitung sisa kemasan bersama pelanggan terakhir",
      "malam": "Menutup daun warung dan merapikan uang kecil"
    }
  },
  "warga-04": {
    "id": "budi",
    "nama": "Budi",
    "peran": "Mekanik",
    "watak": "Praktis dan suka menguji dugaan",
    "gestur": "Kaki menapak lebar. Bahu kiri menahan beban sementara tangan kanan melakukan dua putaran pendek.",
    "rutinitas": {
      "pagi": "Membuka bengkel dan memutar roda untuk diagnosis",
      "siang": "Menyetel roda di meja kerja",
      "sore": "Menguji putaran lalu mengembalikan alat",
      "malam": "Mencatat suku cadang yang perlu dicari"
    }
  },
  "warga-05": {
    "id": "dewi",
    "nama": "Dewi",
    "peran": "Penjaga gudang",
    "watak": "Teliti dan berhati-hati",
    "gestur": "Berhenti dengan telapak sejajar. Papan tetap dekat dada saat mata berpindah antara catatan dan karung.",
    "rutinitas": {
      "pagi": "Mencocokkan jumlah karung dengan catatan semalam",
      "siang": "Mencatat persediaan yang masuk",
      "sore": "Memeriksa tumpukan dan mengunci gudang",
      "malam": "Membaca ulang catatan hari itu di rumah"
    }
  },
  "warga-06": {
    "id": "agus",
    "nama": "Agus",
    "peran": "Pengangkut",
    "watak": "Kooperatif dan peka terhadap beban",
    "gestur": "Kedua lutut menekuk sebelum peti terangkat. Langkah mendekat dan memendek selama membawa beban.",
    "rutinitas": {
      "pagi": "Memeriksa pegangan peti di pelataran",
      "siang": "Memindahkan peti dekat rak dan beristirahat",
      "sore": "Mengembalikan peti kosong ke gudang",
      "malam": "Mengendurkan bahu dan beristirahat di rumah"
    }
  }
}
const PORTRAITS = {
	"sari": preload("res://agents/residents/sari-potret.webp"),
	"joko": preload("res://agents/residents/joko-potret.webp"),
	"wati": preload("res://agents/residents/wati-potret.webp"),
	"budi": preload("res://agents/residents/budi-potret.webp"),
	"dewi": preload("res://agents/residents/dewi-potret.webp"),
	"agus": preload("res://agents/residents/agus-potret.webp")
}
const MODELS = {
	"sari": preload("res://agents/residents/sari.glb"),
	"joko": preload("res://agents/residents/joko.glb"),
	"wati": preload("res://agents/residents/wati.glb"),
	"budi": preload("res://agents/budi/budi.glb"),
	"dewi": preload("res://agents/residents/dewi.glb"),
	"agus": preload("res://agents/residents/agus.glb")
}
