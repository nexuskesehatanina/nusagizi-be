# Panduan Input

Panduan mengisi berkas di folder `input/` sebelum menjalankan `python buat_menu.py`. Semua berkas berformat JSON.

## Daftar Isi

1. [Ringkasan berkas](#1-ringkasan-berkas)
2. [Aturan umum menulis JSON](#2-aturan-umum-menulis-json)
3. [all_child.json — data anak (wajib)](#3-all_childjson--data-anak-wajib)
4. [catatan_dokter.json — catatan konsultasi dokter (opsional)](#4-catatan_dokterjson--catatan-konsultasi-dokter-opsional)
5. [bahan_sendiri.json — bahan milik keluarga (opsional)](#5-bahan_sendirijson--bahan-milik-keluarga-opsional)
6. [milk_formula.json — susu/formula khusus (opsional)](#6-milk_formulajson--susuformula-khusus-opsional)
7. [medicine.json — jadwal obat (opsional)](#7-medicinejson--jadwal-obat-opsional)
8. [meals_absorb.json — porsi yang dihabiskan (opsional)](#8-meals_absorbjson--porsi-yang-dihabiskan-opsional)
9. [Bila proses berhenti: pesan galat](#9-bila-proses-berhenti-pesan-galat)
10. [Hal yang perlu diwaspadai](#10-hal-yang-perlu-diwaspadai)

---

## 1. Ringkasan berkas

| Berkas | Wajib? | Dibaca oleh | Fungsi |
| :--- | :--- | :--- | :--- |
| `all_child.json` | **wajib** | `buat_menu.py` | Data tiap anak: usia, berat, alergi |
| `catatan_dokter.json` | opsional | `buat_menu.py` | Catatan konsultasi dokter per anak: target gizi, tekstur, bahan & cara masak prioritas, daftar hitam, batas gula/garam |
| `bahan_sendiri.json` | opsional | `buat_menu.py` | Bahan yang dimiliki keluarga; menu sampai tanggal tertentu hanya dari bahan ini |
| `milk_formula.json` | opsional | `feedback_susu.py` | Susu/formula khusus untuk menutup kekurangan energi |
| `medicine.json` | opsional | `buat_menu.py` | Jadwal obat (lihat [catatan](#7-medicinejson--jadwal-obat-opsional)) |
| `meals_absorb.json` | opsional | `feedback_susu.py` | Persen porsi yang benar-benar dimakan per sesi |

Urutan kerja yang biasa:

```
isi all_child.json (+ berkas opsional)
        │
        ▼
python buat_menu.py      ──► output/meals_1.json … meals_7.json
        │
        ▼  (setelah anak makan, isi meals_absorb.json)
python feedback_susu.py  ──► output/rekomendasi_susu.json
```

ID anak (`"id"` di `all_child.json`) adalah **kunci penghubung profil dan catatan dokter**. ID wajib berupa string dengan karakter selain spasi, unik, dan key `catatan_dokter` harus sama persis dengannya. `nama` anak dari payload lama diabaikan, tidak diteruskan ke output, dan tidak menjadi fallback ID. Nama tampilan tetap dikelola dari profil database backend. Nama dokter, produk, bahan, bumbu, dan resep tetap dipakai sesuai domainnya.

Kontrak generate dan bentuk output mengikuti [spesifikasi HTTP aktif](../new_generate_menu_mechanism/endpoint_AI%20Engine_implementation_plan.md) dan [pemetaan status pertumbuhan](../new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md). Contoh modul pendukung susu/obat/feedback di bawah merupakan dokumentasi CLI lama dan perlu diverifikasi terpisah; modul tersebut tidak termasuk request generate utama dan tidak boleh dijadikan alasan mengembalikan `nama` ke profil AI.

---

## 2. Aturan umum menulis JSON

| Benar | Salah | Keterangan |
| :--- | :--- | :--- |
| `"id": "CH001"` | `id: 'CH001'` | Kunci dan teks memakai tanda kutip **ganda** |
| `"berat_kg": 8.4` | `"berat_kg": 8,4` | Desimal memakai **titik** |
| `"berat_kg": 8.4` | `"berat_kg": "8.4"` | Angka **tanpa** tanda kutip |
| `"berdarah": false` | `"berdarah": "tidak"` | Ya/tidak ditulis `true` / `false`, huruf kecil, tanpa kutip |
| `["EGG", "MILK"]` | `["EGG", "MILK",]` | Tidak boleh ada koma setelah item terakhir |
| `"alergi": []` | `"alergi": ""` | Daftar kosong ditulis `[]` |

Simpan berkas dengan encoding **UTF-8**. Kunci yang diawali garis bawah (mis. `"_petunjuk"`) dianggap catatan dan diabaikan.

---

## 3. `all_child.json` — data anak (wajib)

Berisi **daftar** anak (diawali `[` dan diakhiri `]`), minimal satu anak.

### Contoh minimal

```json
[
  {
    "id": "CH001",
    "sex": "boys",
    "usia_bulan": 8,
    "berat_kg": 8.4,
    "panjang_cm": 70.5,
    "alergi": []
  }
]
```

### Contoh lengkap

```json
[
  {
    "id": "CH002",
    "sex": "girls",
    "usia_bulan": 36,
    "berat_kg": 10.0,
    "panjang_cm": 88.0,
    "lingkar_kepala_cm": 47.0,
    "preferensi_harga": "seimbang",
    "alergi": ["EGG"],
    "riwayat_berat": [[33, 10.2], [34, 10.0], [35, 9.8], [36, 10.0]]
  }
]
```

### Daftar field

| Field | Wajib | Tipe | Nilai yang sah | Keterangan |
| :--- | :--- | :--- | :--- | :--- |
| `id` | **ya** | teks | berisi karakter selain spasi, **unik** | Kunci penghubung profil, catatan dokter, pertumbuhan, dan daftar anak terhalang |
| `nama` | legacy | — | Diabaikan bila masih dikirim | Tidak diperlukan, bukan identitas anak, dan tidak diteruskan ke output |
| `sex` | **ya** | teks | `"boys"` / `"girls"` | Untuk kurva pertumbuhan WHO |
| `usia_bulan` | **ya** | bilangan bulat | 6 – 60 | Di luar rentang ini menu tidak dibuat |
| `berat_kg` | **ya** | angka | > 0, lazim 3 – 30 | Di luar 3-30 hanya peringatan (cek salah ketik/satuan) |
| `panjang_cm` | **ya** | angka | > 0, lazim 55 – 125 | Panjang badan (berbaring) atau tinggi badan |
| `alergi` | tidak | daftar kode | lihat [kode alergi](#kode-alergi) | Default `[]` |
| `preferensi_harga` | tidak | teks | `"murah"`, `"sedang"`, `"mahal"`, `"seimbang"` | Default `"seimbang"` (tanpa saringan harga) |
| `lingkar_kepala_cm` | tidak | angka | > 0 | Menambah penilaian lingkar kepala WHO |
| `riwayat_berat` | tidak | daftar `[usia_bulan, berat_kg]` | urut dari usia termuda | Bila berat **tidak naik** antara dua catatan terakhir, muncul peringatan gagal tumbuh |
| `resep_dokter` | — | — | — | **Format lama, ditolak.** Anjuran dokter kini ditulis di [`catatan_dokter.json`](#4-catatan_dokterjson--catatan-konsultasi-dokter-opsional) |
| `kondisi` | — | — | — | **Dihapus, ditolak.** Kondisi kesehatan yang perlu mengubah menu kini ditulis dokter di [`catatan_dokter.json`](#4-catatan_dokterjson--catatan-konsultasi-dokter-opsional) lewat `pantangan_bahan`/`bumbu_dihindari`/`cara_masak_dihindari`/`target_harian`. Tanpa catatan dokter, menu memakai AKG standar apa adanya |
| `jumlah_protein_per_hari` | — | — | — | **Tidak dipakai lagi**; boleh dihapus. Sistem selalu memakai 1 protein berbeda per sesi |

### Kode alergi

Tulis **persis** dengan huruf kapital. Kode yang salah (mis. `"TELUR"`, `"egg"`) membuat proses berhenti, dengan saran kode yang benar, karena kalau dibiarkan alergi anak akan terabaikan.

| Kode | Alergi terhadap | Contoh bahan yang diblokir |
| :--- | :--- | :--- |
| `MILK` | Susu | susu sapi, susu kambing, keju, yogurt |
| `EGG` | Telur | telur ayam ras, telur ayam kampung |
| `FISH` | Ikan | semua ikan: lele, kembung, nila, mas, patin, teri, sarden, bandeng, dll. |
| `SHELLFISH` | Kerang & udang-udangan | udang vaname |
| `PEANUT` | Kacang tanah | kacang tanah |
| `TREE_NUT` | Kacang pohon | (saat ini belum ada bahannya di database) |
| `SOY` | Kedelai | tahu, tempe, kacang kedelai |
| `WHEAT_GLUTEN` | Gandum/gluten | roti tawar, roti gandum, tortilla gandum |
| `SESAME` | Wijen | (saat ini belum ada bahannya di database) |
| `POULTRY_MEAT` | Daging unggas | daging ayam, hati ayam |
| `RED_MEAT` | Daging merah | daging sapi, hati sapi |
| `COCONUT` | Kelapa | santan, minyak kelapa |

Alergi diperiksa di tiga lapis: saat memilih bahan, saat memilih pengganti, dan sekali lagi pada menu jadi. Bila lapis terakhir menemukan pelanggaran, **menu tidak disimpan sama sekali**.

> **Kondisi kesehatan bukan lagi input sistem (keputusan pemilik proyek).** `all_child.json` tidak lagi punya field `"kondisi"` — mengisinya membuat proses berhenti (lihat baris `kondisi` di [daftar field](#daftar-field)). Satu-satunya jalur yang boleh mengubah target gizi, tekstur, atau daftar hitam bahan karena kondisi kesehatan anak adalah dokter yang menulis [`catatan_dokter.json`](#4-catatan_dokterjson--catatan-konsultasi-dokter-opsional). Anak yang lolos gerbang pertumbuhan dan tidak memakai target dokter mendapat menu AKG standar sesuai usia. Anak yang mensyaratkan dokter tetap mengikuti aturan gerbang di bawah; gejala yang ditulis orang tua tidak menggantikan penilaian dokter.

**Status gizi WHO** dihitung dari data antropometri `all_child.json`. Anak berstatus awal `need_catatan_dokter` atau `refer_urgent` tanpa catatan dokter yang dipakai tidak mendapat menu, sedangkan anak lain tetap diproses. Jika catatan dokter aktif pada tanggal menu, anak mendapat menu dengan aksi output `plan_with_note`; di luar durasi, ID-nya kembali dicatat pada daftar terhalang sesuai status awal. Semua anak terhalang pada gerbang awal menghasilkan error, bukan tujuh hari menu kosong.

---

## 4. `catatan_dokter.json` — catatan konsultasi dokter (opsional)

Satu catatan per anak, dengan kunci **ID anak** (sama persis dengan `all_child.json`). Contohnya `catatan_dokter["CH002"]` hanya berlaku untuk profil `id="CH002"`, tanpa pencocokan atau fallback nama. ID tidak dikenal harus diperbaiki; dua anak dengan nama tampilan sama tidak berbagi catatan dokter. Berkas ini menggantikan field `resep_dokter` (tingkat A/B/C) yang lama; `all_child.json` yang masih memuat `resep_dokter` **ditolak** supaya anjuran dokter tidak terabaikan diam-diam.

### Contoh

```json
{
  "CH002": {
    "nama_dokter": "Dr. Siti Nurhaliza, Sp.A",
    "nomor_str": "9876543210",
    "durasi": { "mulai": "2026-10-01", "selesai": "2026-12-31" },
    "target_harian": { "energi_kkal": 1500, "karbo_g": 224, "protein_g": 30, "lemak_g": "AKG" },
    "tekstur": "sesuai_umur",
    "bahan_prioritas": [
      { "bahan": "Hati Ayam", "maks_per_minggu": 2 },
      { "bahan": "Telur ayam kampung", "maks_per_minggu": "setiap_hari" }
    ],
    "cara_masak_prioritas": [
      { "cara": "Rebus", "maks_per_minggu": 4 }
    ],
    "pantangan_bahan": ["Udang"],
    "bumbu_dihindari": ["Kecap manis"],
    "cara_masak_dihindari": ["Goreng"],
    "batas_gula": { "mode": "sesuai_usia" },
    "batas_garam": { "mode": "dibatasi_khusus", "maks_g_per_hari": 1.0 },
    "tujuan": "kejar_tumbuh",
    "jadwal_evaluasi": "2026-11-01",
    "target_evaluasi": "BB naik 0,5 kg"
  }
}
```

### Bagian 1 — Target dasar (wajib)

| Field | Wajib | Isi |
| :--- | :--- | :--- |
| `nama_dokter`, `nomor_str` | **ya** | Identitas dokter, ditampilkan di output |
| `durasi.mulai`, `durasi.selesai` | **ya** | Tanggal `TTTT-BB-HH`. Lihat [kapan catatan berlaku](#kapan-catatan-berlaku) |
| `target_harian.energi_kkal` | **ya** | Angka (kkal/hari) atau `"AKG"` |
| `target_harian.karbo_g` | **ya** | Angka (g/hari) atau `"AKG"` |
| `target_harian.protein_g` | **ya** | Angka (g/hari) atau `"AKG"` |
| `target_harian.lemak_g` | **ya** | Angka (g/hari) atau `"AKG"` |
| `tekstur` | **ya** | `saring`, `cincang`, `lunak`, `berkuah`, `makanan_keluarga`, atau `sesuai_umur` |

Target adalah kebutuhan **dari makanan** (MPASI) per hari. `"AKG"` berarti zat itu memakai hitungan sistem: AKG sesuai umur dikurangi bagian yang dipenuhi ASI. Bila keempat angka diisi tetapi energinya berbeda lebih dari 15% dari 4×protein + 4×karbo + 9×lemak, muncul peringatan.

Bagian ini menjelaskan input **CLI**. Skema HTTP `CatatanDokterInput` pada kontrak aktif mensyaratkan target numerik positif; contoh CLI yang memakai `"AKG"` tidak boleh langsung disalin ke request HTTP tanpa penyesuaian sesuai schema.

Tekstur mengganti label tekstur dan langkah penyelesaian di panduan masak (dan label tekstur selingan). `makanan_keluarga` untuk anak di bawah 12 bulan memunculkan peringatan risiko tersedak. Tekstur tidak mengubah hitungan gram.

### Bagian 2 — Bahan & cara masak prioritas

```json
"bahan_prioritas": [ { "bahan": "Hati Ayam", "maks_per_minggu": 2 } ],
"cara_masak_prioritas": [ { "cara": "Rebus", "maks_per_minggu": "setiap_hari" } ]
```

- `bahan`: nama pendek, nama lengkap, atau KODE (sama seperti `bahan_sendiri.json`). Kategori harus karbo, protein, lemak, sayur, atau buah.
- `cara`: `Kukus`, `Rebus`, `Tumis`, `Goreng`, `Orak-arik`, `Panggang` (juga diterima: "direbus", "digoreng", "Digoreng (Deep Fry)", dll.).
- `maks_per_minggu`: angka 1-7 atau `"setiap_hari"` (= 7). Dihitung per **hari**: bahan/cara itu muncul di hari tersebut atau tidak.

Artinya: **diusahakan muncul tepat N hari, tidak pernah lebih.**
- Hari kemunculan disebar merata (mis. 2x → hari ke-2 dan ke-6). Bila sisa hari tinggal sama dengan sisa kuota, bahan itu ditempatkan setiap hari agar kuota tetap tercapai.
- Bahan yang muncul sendiri lewat rotasi biasa ikut dihitung. Setelah kuota tercapai, bahan/cara itu dikunci sampai akhir minggu.
- Penempatan: protein di salah satu sesi, karbo serealia di sarapan dan umbi di siang, sayur di sesi pertama, lemak untuk seharian, buah sebagai selingan 1. Cara masak prioritas dipakai untuk protein.
- Prioritas dokter **mengalahkan aturan variasi** (jeda ulang protein, batas mingguan, bahan umum). Prioritas **tidak** mengalahkan alergi, usia minimum cara masak, batas nitrat 1 sayur/hari, porsi hati yang dibatasi vitamin A, dan aturan hati harus ditemani daging ayam.
- Bila prioritas tidak bisa tercapai (mis. anak alergi, atau bahan terbuang karena batas natrium), alasannya tercatat di output `catatan_dokter.catatan`.
- Prioritas **tidak** dijadwalkan di hari [bahan sendiri](#5-bahan_sendirijson--bahan-milik-keluarga-opsional), karena aturan hari itu hanya iterasi.

### Bagian 3 — Daftar hitam

| Field | Isi | Cara dicocokkan |
| :--- | :--- | :--- |
| `pantangan_bahan` | daftar nama bahan | Potongan kata: `"Udang"` memblokir semua bahan yang namanya memuat "udang" — bahan utama, pengganti, dan resep selingan |
| `bumbu_dihindari` | daftar nama bumbu | Potongan kata di bumbu matriks, marinasi, resep selingan, serta `"Garam"`/`"Gula"` (menjadi 0 g) |
| `cara_masak_dihindari` | daftar cara masak | Kosakata yang sama dengan cara masak prioritas |

- Nama yang mirip sekali dengan bahan/bumbu yang ada tetapi tidak cocok (mis. `"Udng"`, `"Bawang merh"`) dianggap salah ketik dan **ditolak** dengan saran.
- Nama yang memang tidak ada di sistem (mis. `"Kecap manis"`, `"Durian"`) hanya diberi peringatan, karena memang tidak mungkin muncul di menu.
- Daftar hitam berlaku di **semua 7 hari rencana**, termasuk hari di luar durasi dan hari bahan sendiri, selama programnya aktif di minggu itu. Ia juga diperiksa ulang pada menu jadi: bila ada yang lolos, **menu tidak disimpan** (seperti gerbang alergi).
- Untuk alergi sungguhan, tetap pakai `alergi` di `all_child.json`. Kode alergi memblokir seluruh keluarga bahan dan berlaku selamanya, tidak tergantung durasi program.

### Bagian 4 — Pengaturan klinis & evaluasi

| Field | Wajib | Isi |
| :--- | :--- | :--- |
| `batas_gula` | tidak | `{"mode": "sesuai_usia"}` atau `{"mode": "dibatasi_khusus", "maks_g_per_hari": 3}` |
| `batas_garam` | tidak | sama seperti `batas_gula` |
| `tujuan` | **ya** | `kejar_tumbuh`, `maintenance` (makan cukup), atau `penurunan_bb` |
| `jadwal_evaluasi` | tidak | Tanggal `TTTT-BB-HH` |
| `target_evaluasi` | tidak | Teks bebas: target saat evaluasi **dan** catatan lain dokter (mis. "BB naik 0,5 kg. Porsi kecil tapi sering"). Selalu tampil di output; bersama `jadwal_evaluasi` muncul sebagai pengingat |

- **Gula/garam "dibatasi khusus"** hanya bisa **memperketat** batas usia, tidak melonggarkannya. Nilai per hari dibagi 3 sesi utama, lalu diambil yang lebih kecil dari batas usia. Anak di bawah 12 bulan tetap 0 g garam, dan di bawah 24 bulan tetap 0 g gula.
- Garam dibatasi khusus juga membuang bahan bernatrium > 200 mg/100 g (mis. hati ayam, teri, sarden), sama seperti resep lama dengan batas natrium.
- **Tujuan:** angka gizi tetap diambil dari `target_harian`. `kejar_tumbuh` pada anak ≥ 12 bulan membuang bahan berserat > 4 g/100 g agar lambung tidak cepat penuh. `maintenance` dan `penurunan_bb` hanya ditampilkan.
- **Garam:** bila `batas_garam` tidak diisi atau `sesuai_usia`, batasnya AKG sesuai usia; hanya bila dokter menulis `dibatasi_khusus` batasnya mengikuti catatan.
- **Jadwal evaluasi:** sejak tanggal itu, output memuat pengingat untuk kembali ke dokter beserta `target_evaluasi`.

### Kapan catatan berlaku

Untuk CLI, hari ke-1 rencana mengikuti tanggal rencana yang digunakan proses `buat_menu.py`; untuk API gunakan `tanggal_mulai` dari request, atau tanggal server bila tidak diberikan. Batas `durasi.mulai` dan `durasi.selesai` bersifat inklusif.

| Hari dalam `durasi`? | Target, tekstur, gula/garam, prioritas | Daftar hitam |
| :--- | :--- | :--- |
| ya | berlaku | berlaku |
| tidak, tetapi program aktif di hari lain minggu ini | Tidak berlaku; AKG hanya untuk anak yang boleh mendapat menu standar. Anak yang mensyaratkan dokter tidak mendapat menu pada tanggal itu | berlaku bila menu anak tersebut dibuat |

- Catatan yang programnya **sudah selesai** diabaikan dengan peringatan.
- Catatan yang belum mulai di 7 hari rencana juga tidak dipakai.

### Di output

Anak yang mendapat menu memakai `anak[].id` dan `pertumbuhan.id`; nama anak tidak dikembalikan. Objeknya punya blok `catatan_dokter` (bernilai `null` bila tidak ada catatan). Isinya: identitas dokter, `durasi`, `aktif_hari_ini`, tujuan, tekstur, target, batas gula/garam, daftar hitam, serta progres prioritas per hari (`terjadwal_hari_ini`, `muncul_hari_ini`, `terpakai_sampai_hari_ini`) dan `catatan`. `kebutuhan.sumber` bernilai `"catatan dokter"` di hari aktif, atau `"AKG - ASI"` bila anak boleh mendapat menu standar pada hari itu.

Anak terhalang tidak muncul sebagai objek menu kosong. ID-nya masuk `catatan.anak_perlu_catatan_dokter` atau objek `{id, pesan[]}` pada `catatan.anak_dirujuk`. Warning kecukupan diawali ID anak; map `pertumbuhan` pada error root juga berkunci ID. Respons API sukses berisi `meta` dan `hari`, tanpa `error: null`.

Identitas selingan diberikan engine: selingan pertama/kedua mempunyai `id="s1"`/`"s2"`, bahan utamanya memakai `slot="s1a-0"`, `"s1b-0"`, atau `"s2a-0"` tanpa field `id` bahan tambahan, dan alternatif mempunyai `id="s1a-1"`, `"s1a-2"`, dan seterusnya. Identitas ini berlaku pada satu anak-hari, bukan global. Pertahankan semua slot komponen; jangan menormalkannya menjadi `selingan` karena setiap bahan utama digunakan bersamaan.

### Pindah dari `resep_dokter` lama

| Lama | Baru |
| :--- | :--- |
| Tingkat C `target_absolut` | `target_harian` dengan angka yang sama |
| Tingkat B `komposisi_per_kg` | Kalikan dengan berat badan; isi karbo & lemak sendiri (rumus lama: sisa energi 65% karbo, 35% lemak) |
| `natrium_mg_maks` | Tidak dipindah: garam mengikuti AKG sesuai usia. Bila dokter ingin batas lebih ketat, isi `batas_garam` dibatasi khusus (gram garam per hari) |
| Tingkat A `natrium 50`, `serat rendah`, `energi plus 20`, dll. | Tulis angkanya langsung di `target_harian`/`batas_garam`; `kejar tumbuh` → `tujuan` |
| `catatan_tambahan` | Tulis di `target_evaluasi` (tampil di output) |

---

## 5. `bahan_sendiri.json` — bahan milik keluarga (opsional)

Isi berkas ini bila menu harus dibuat dari bahan yang sudah ada di rumah. Hari yang tanggalnya **sampai dengan** `berlaku_sampai` disusun **hanya** dari bahan ini. Hari sesudahnya kembali memakai bahan pilihan sistem. Bila berkas tidak ada, seluruh 7 hari memakai pilihan sistem.

```json
{
  "berlaku_sampai": "2026-10-07",
  "karbo":   ["Beras giling", "Kentang"],
  "protein": ["Telur ayam kampung", "Tahu", "Ikan lele", "Daging Ayam"],
  "lemak":   ["Minyak goreng sawit"],
  "sayur":   ["Wortel", "Labu kuning", "Brokoli"],
  "buah":    ["Pisang mas", "Pepaya"]
}
```

| Kunci | Wajib | Isi |
| :--- | :--- | :--- |
| `berlaku_sampai` | **ya** | Tanggal terakhir berlaku, format `TTTT-BB-HH` |
| `karbo` | **ya**, min. 1 | Bahan kategori Serealia atau Umbi (beras, jagung, kentang, ubi, singkong, talas) |
| `protein` | **ya**, min. 1 | Ikan, unggas, telur, daging, tahu, tempe |
| `lemak` | **ya**, min. 1 | Minyak/lemak (minyak sawit, minyak kelapa, santan) |
| `sayur` | **ya**, min. 1 | Sayur |
| `buah` | **ya**, min. 1 | Buah — dipakai untuk selingan 1 dan 2 |

**Cara menulis nama bahan.** Ketiganya sah:
- nama pendek, sebelum koma: `"Tahu"`
- nama lengkap seperti di database: `"Tahu, mentah"`
- KODE bahan: `"CP061"`

Daftar nama dan kode ada di `data/bahan_kategori.tsv` (kolom `KODE`, `NAMA BAHAN`, `KATEGORI`). Huruf besar-kecil tidak berpengaruh. Bahan yang ditulis dua kali dipakai sekali.

**Tanggal.** Hari ke-1 rencana adalah tanggal `buat_menu.py` dijalankan. Contoh, dijalankan Senin 5 Oktober 2026 dengan `"berlaku_sampai": "2026-10-07"`:

| meals_ | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| Tanggal | 5 Okt | 6 Okt | 7 Okt | 8 Okt | 9 Okt | 10 Okt | 11 Okt |
| Sumber bahan | sendiri | sendiri | sendiri | otomatis | otomatis | otomatis | otomatis |

Bila `berlaku_sampai` sudah lewat, berkas diabaikan dengan peringatan. Di output, `meta.sumber_bahan` bernilai `"bahan_sendiri"` atau `"otomatis"`.

**Cara menu disusun dari daftar ini:**
- **Bahan bergiliran per sesi:** sarapan → siang → malam → sarapan besok, dan seterusnya, mengikuti urutan yang Anda tulis. Contoh dengan karbo `["Beras giling", "Kentang"]`: beras, kentang, beras, lalu esoknya kentang, beras, kentang.
- **Cara masak bergiliran per bahan:** mis. tahu dikukus, berikutnya direbus, lalu ditumis, dan berulang.
- Supaya tiga sesi dalam sehari berbeda, tulis **minimal 3 bahan** per slot. Dengan 1-2 bahan, bahan yang sama akan berulang dalam sehari.

**Yang tetap diperiksa** walaupun bahan dipilih sendiri: alergi, daftar hitam dan target catatan dokter, usia minimum cara masak (bayi < 12 bulan tidak mendapat tumis/goreng), sayur tinggi nitrat maksimal 1 jenis/hari, porsi hati (dibatasi kadar vitamin A, maksimal 1 sesi per hari), kapasitas lambung, garam dan gula.

**Bahan yang tidak boleh untuk seorang anak** (mis. tahu untuk anak alergi kedelai) dilewati untuk anak itu saja, dan dilaporkan di terminal serta di `catatan.peringatan`. Bila satu slot tidak menyisakan bahan sama sekali untuk seorang anak, proses berhenti; tambahkan bahan lain di slot itu.

---

## 6. `milk_formula.json` — susu/formula khusus (opsional)

Dibaca oleh `feedback_susu.py` untuk menghitung berapa takar formula yang menutup kekurangan energi bila anak tidak menghabiskan makanannya. Tanpa berkas ini, rekomendasi memakai ASI/susu sapi.

**Contoh legacy modul pendukung:** key nama pada contoh di bagian ini belum diselaraskan atau diverifikasi untuk migrasi ID. Ini bukan kontrak `all_child.json`/`catatan_dokter.json` terbaru dan tidak menjadi input generate HTTP. Sebelum dipakai, verifikasi kontrak modul feedback secara terpisah; jangan menambahkan `nama` ke profil anak agar contoh lama ini cocok.

```json
{
  "Rina": {
    "nama": "F-100 (formula kejar tumbuh)",
    "per_100g": { "energi_kkal": 520, "protein_g": 15, "lemak_g": 26, "karbo_g": 57 },
    "takaran_saji": {
      "gram_per_saji": 25,
      "ml_air": 200,
      "catatan": "4 sendok takar (25g) + 200ml air matang"
    }
  }
}
```

| Field | Wajib | Keterangan |
| :--- | :--- | :--- |
| kunci teratas (`"Rina"`) | legacy | Contoh key nama modul feedback lama; pemetaan ID perlu diverifikasi pada modul tersebut |
| `nama` | tidak | Nama produk, ditampilkan di rekomendasi |
| `per_100g.energi_kkal` | **ya** | Dari label kemasan, per 100 g **bubuk** |
| `per_100g.protein_g`, `lemak_g`, `karbo_g` | tidak | Dari label kemasan |
| `takaran_saji.gram_per_saji` | **ya** | Gram bubuk per satu kali saji |
| `takaran_saji.ml_air`, `catatan` | tidak | Ditampilkan sebagai petunjuk penyajian |

Nama yang tidak cocok dengan anak mana pun memunculkan peringatan.

---

## 7. `medicine.json` — jadwal obat (opsional)

**Contoh legacy modul pendukung:** pencocokan key nama berikut belum diverifikasi terhadap migrasi ID dan berada di luar envelope generate utama. Profil AI tetap hanya menggunakan ID.

```json
{
  "Rina": [
    { "nama": "Zinc sirup", "frekuensi": 3, "waktu": ["07:30", "12:30", "17:30"], "sebelum_makan": false },
    { "nama": "Antibiotik sirup", "frekuensi": 3, "waktu": ["07:00", "15:00", "23:00"], "sebelum_makan": true }
  ]
}
```

| Field | Keterangan |
| :--- | :--- |
| kunci teratas | Contoh key nama modul obat lama; kontrak ID modul ini perlu diverifikasi terpisah |
| `nama` | Nama obat |
| `frekuensi` | Berapa kali per hari |
| `waktu` | Daftar jam `"JJ:MM"` |
| `sebelum_makan` | `true` = diminum sebelum makan |

> **Catatan legacy:** panduan lama hanya mencocokkan nama anak. Mekanisme tersebut perlu diperiksa sebelum dipakai bersama profil baru tanpa nama. Jadwal obat **belum ditampilkan** di output menu. Interaksi obat-makanan juga tidak diperiksa.

---

## 8. `meals_absorb.json` — porsi yang dihabiskan (opsional)

Diisi **setelah** anak makan, lalu jalankan `python feedback_susu.py`. Nilainya persen porsi yang dihabiskan (0-100) untuk tiap sesi.

Contoh nama di bawah adalah format legacy modul feedback, bukan identitas pada kontrak generate baru. Verifikasi migrasi key modul tersebut sebelum memakai contoh ini dengan output berkunci ID.

```json
{
  "_petunjuk": "Isi persen makanan dimakan per sesi (0-100).",
  "Budi": {
    "Senin":  { "sarapan": 80, "selingan_1": 100, "siang": 60, "selingan_2": 90, "malam": 100 },
    "Selasa": { "sarapan": 100, "selingan_1": 50, "siang": 100, "selingan_2": 100, "malam": 70 }
  }
}
```

| Tingkat | Isi |
| :--- | :--- |
| 1 | Key nama pada contoh modul feedback lama; bukan fallback identitas `all_child.json` terbaru |
| 2 | Nama hari: `Senin`, `Selasa`, `Rabu`, `Kamis`, `Jumat`, `Sabtu`, `Minggu` — **samakan dengan `meta.hari_label` di `meals_N.json`** |
| 3 | `sarapan`, `selingan_1`, `siang`, `selingan_2`, `malam` → angka 0-100 |

Hari dan sesi yang tidak diisi dianggap dimakan 100%. Bila berkas tidak ada, semua sesi dianggap 100% sehingga tidak ada rekomendasi susu tambahan. Template berisi angka 100 ada di `output/meals_absorb.json`; salin ke `input/`, lalu ubah angkanya.

---

## 9. Bila proses berhenti: pesan galat

Saat input bermasalah, `buat_menu.py` berhenti (exit code 1), mencetak daftar galat, dan `output/meals_1.json` berisi `"error"` dan `"detail"`. Menu lama di `meals_2` s.d. `meals_7` **tidak** diperbarui, jadi jangan memakainya.

| Pesan (ringkas) | Penyebab | Perbaikan |
| :--- | :--- | :--- |
| `kode alergi 'TELUR' tidak dikenal … Maksud Anda 'EGG'?` | Kode alergi bukan dari tabel | Pakai kode di [tabel alergi](#kode-alergi) |
| `'usia_bulan' 4 di luar jangkauan sistem (6-60 bulan)` | Usia di luar 6-60 bulan | Sistem hanya untuk MPASI 6-60 bulan |
| `'usia_bulan' harus bilangan bulat` | Mis. `8.5` | Bulatkan ke bawah |
| `'sex' harus 'boys' atau 'girls'` | Mis. `"laki-laki"` | Pakai `"boys"` / `"girls"` |
| ID anak hilang/kosong/duplikat | Profil tidak memiliki identitas unik | Isi ID unik dan cocokkan key dokter dengan ID tersebut; nama tampilan sama diperbolehkan |
| `'resep_dokter' (format lama tingkat A/B/C) tidak didukung lagi` | Masih memakai format lama | Pindahkan ke `catatan_dokter.json` |
| `'kondisi' tidak lagi didukung` | `all_child.json` masih memuat field `"kondisi"` lama | Hapus field itu; penyesuaian menu karena kondisi kesehatan kini ditulis dokter di `catatan_dokter.json` |
| Key catatan dokter tidak cocok dengan anak | Key bukan ID profil yang dikirim | Gunakan ID anak yang sama persis; jangan memakai nama |
| `pantangan 'Udng' tidak cocok dengan bahan mana pun. Maksud Anda 'udang'?` | Salah ketik daftar hitam | Perbaiki ejaan |
| `'Tahu' ada di bahan_prioritas sekaligus pantangan_bahan` | Isian dokter bertentangan | Hapus salah satunya |
| `'target_harian.protein_g' wajib berupa angka > 0 atau "AKG"` | Target kosong atau berupa teks | Isi angka atau `"AKG"` |
| `bahan_sendiri.json: bahan 'Wortell' tidak ada di database. Maksud Anda: Wortel?` | Nama bahan salah | Ikuti saran, atau cek `data/bahan_kategori.tsv` |
| `'Tahu' … berkategori 'Kacang/Biji (Olahan)', bukan karbo … Pindahkan ke 'protein'` | Bahan di slot yang salah | Pindahkan ke slot yang disarankan |
| `kunci 'protien' tidak dikenal. Maksud Anda 'protein'?` | Salah ketik kunci | Perbaiki nama kunci |
| `Anak 'X': tidak ada bahan 'protein' yang aman di bahan_sendiri.json (…)` | Semua bahan di slot itu terblokir untuk anak tersebut | Tambahkan bahan lain di slot itu |

**Peringatan** (proses tetap jalan): berat/panjang tidak lazim, `jumlah_protein_per_hari` tidak dipakai, nama di `milk_formula.json`/`medicine.json` tidak cocok dengan anak mana pun, `bahan_sendiri.json` kedaluwarsa, bahan sendiri dilewati untuk anak tertentu.

**Bukan galat input:** anak yang perlu catatan dokter atau rujukan tanpa catatan yang berlaku dilewati per anak/tanggal; ID dan alasannya tersedia di `catatan` harian. Jika seluruh anak terhalang pada gerbang awal, `meals_1.json` berisi `error`, map `pertumbuhan` berkunci ID, dan daftar terkait; exit code dapat tetap 0, dan berkas hari lain dari proses lama dapat tertinggal. Validasi alergi akhir atau pantangan dokter yang gagal menghentikan seluruh keluaran menu. API memetakan semua anak terhalang ke HTTP `422` dan kegagalan pemeriksaan akhir ke `500`; sukses penuh maupun sebagian memakai `200`.

---

## 10. Hal yang perlu diwaspadai

Kekurangan yang diketahui pada versi ini dan **belum diperbaiki**:

1. **Jadwal obat belum muncul di output** (lihat [bagian 7](#7-medicinejson--jadwal-obat-opsional)).

Aplikasi ini bukan alat medis. Konsultasikan menu dengan dokter anak atau ahli gizi, terutama untuk anak dengan catatan dokter atau kondisi kesehatan yang memerlukan penyesuaian menu.
