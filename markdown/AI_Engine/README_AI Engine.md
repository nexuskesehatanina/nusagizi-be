# MPASI Meal Planner (NusaGizi)

Aplikasi Python yang menyusun rencana menu MPASI 7 hari untuk bayi & anak usia 6-60 bulan, lalu menghitung rekomendasi susu tambahan dari feedback orang tua.

> **Aplikasi ini bukan alat medis.** Konsultasikan dengan dokter anak sebelum menerapkan menu.

Dokumen ini adalah panduan pemakaian. Alur proses tahap demi tahap ada di [ALUR_SISTEM.md](ALUR_SISTEM.md). Sumber setiap angka beserta tingkat keyakinannya dicatat pada [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md).

Kontrak identitas anak, catatan dokter, status, dan komponen selingan mengikuti [spesifikasi HTTP aktif](../new_generate_menu_mechanism/endpoint_AI%20Engine_implementation_plan.md) dan [pemetaan pertumbuhan](../new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md). Penyesuaian panduan ini merupakan perubahan dokumentasi; status implementasi backend dan fixture harus diperiksa terpisah.

---

## Daftar Isi

1. [Kemampuan Sistem](#1-kemampuan-sistem)
2. [Instalasi](#2-instalasi)
3. [Cara Menjalankan](#3-cara-menjalankan)
4. [Struktur Folder](#4-struktur-folder)
5. [Format File Input](#5-format-file-input)
6. [File Data Master](#6-file-data-master)
7. [Cara Masak & Bumbu Sesi Utama](#7-cara-masak--bumbu-sesi-utama)
8. [Aturan Selingan](#8-aturan-selingan)
9. [Gerbang Keamanan](#9-gerbang-keamanan)
10. [Modul & Fungsi Utama](#10-modul--fungsi-utama)
11. [Troubleshooting](#11-troubleshooting)
12. [Pengujian & Validasi](#12-pengujian--validasi)
13. [Sumber Data](#13-sumber-data)
14. [Panduan Integrasi App (Flutter)](#14-panduan-integrasi-app-flutter)

---

## 1. Kemampuan Sistem

| Fitur                           | Deskripsi                                                                                                                          |
| :------------------------------ | :--------------------------------------------------------------------------------------------------------------------------------- |
| **5 sesi per hari**             | Sarapan, Selingan 1, Siang, Selingan 2, Malam                                                                                      |
| **Perencanaan mingguan**        | 7 hari sekaligus, output 1 file per hari                                                                                           |
| **Multi-anak**                  | Banyak anak dalam satu file input                                                                                                  |
| **Status pertumbuhan**          | z-score & klasifikasi gizi memakai kurva WHO                                                                                       |
| **Kebutuhan gizi**              | AKG per usia, dikurangi cakupan ASI; bisa diganti target dari `catatan_dokter.json`                                                |
| **Bahan tersedia nasional**     | 87 bahan yang bisa dicari di seluruh Indonesia                                                                                     |
| **Tiap sesi 1 protein berbeda** | Sarapan, siang, malam memakai protein berbeda dari bahan umum; tidak terulang sebelum hari ke-3; hari berhati ditemani daging ayam |
| **Karbo sesi utama**            | Beras (bukan ketan), jagung, dan umbi. Sarapan selalu dari serealia                                                                |
| **Tiga sesi selalu berbeda**    | Protein, karbo, dan sayur berganti tiap sesi, lihat [bagian 7](#7-cara-masak--bumbu-sesi-utama)                                    |
| **Selingan berbasis resep**     | 25 resep nyata per kelompok umur, lihat [bagian 8](#8-aturan-selingan)                                                             |
| **Filter alergen**              | Diblokir di pemilihan bahan, lalu diperiksa ulang setelah menu jadi                                                                |
| **Panduan masak**               | Cara masak per sesi, bumbu bertakaran, pra-olah sayur, batas gula/garam per usia                                                   |
| **Bahan pengganti**             | 3 alternatif yang mudah ditemui untuk tiap bahan, beratnya dihitung ulang (mis. nasi → singkong/ubi)                               |
| **Rekomendasi susu**            | Menambal kekurangan energi bila makanan tidak dihabiskan                                                                           |

---

## 2. Instalasi

**Prasyarat:** Python 3.8 atau lebih baru.

```bash
cd NusaGIzi_2

# opsional: virtual environment
python -m venv venv
venv\Scripts\activate        # Windows
source venv/bin/activate     # Mac/Linux

# satu-satunya dependensi eksternal
pip install pandas
```

Selain `pandas`, sistem hanya memakai pustaka standar Python.

---

## 3. Cara Menjalankan

```bash
# 1. Susun menu 7 hari -> output/meals_1.json s.d. meals_7.json
python buat_menu.py

# 2. (opsional) isi input/meals_absorb.json dengan persen makanan yang dihabiskan

# 3. Hitung rekomendasi susu -> output/rekomendasi_susu.json
python feedback_susu.py
```

### Opsi command line

`buat_menu.py` menerima dua opsi:

```bash
python buat_menu.py --input folder_input --output folder_output
```

Tidak ada opsi untuk membuat satu hari saja — skrip selalu menyusun 7 hari, karena rotasi bahan dan aturan frekuensi mingguan dihitung sebagai satu kesatuan.

`feedback_susu.py` tidak menerima opsi; foldernya dipatok ke `./input` dan `./output`.

---

## 4. Struktur Folder

```
NusaGIzi_2/
├── buat_menu.py            # Skrip utama penyusun menu
├── feedback_susu.py        # Kalkulator rekomendasi susu
├── README.md
├── tests/                  # 205 tes otomatis (unittest)
├── PANDUAN_INPUT.md        # Panduan mengisi berkas input
├── ALUR_SISTEM.md          # Dokumentasi alur proses
├── SUMBER.md               # Sumber data & rujukan
│
├── input/
│   ├── all_child.json      # Data anak (WAJIB)
│   ├── milk_formula.json    # Spesifikasi susu formula (opsional)
│   ├── medicine.json        # Jadwal obat (opsional)
│   ├── catatan_dokter.json  # Catatan konsultasi dokter per anak (opsional)
│   └── meals_absorb.json    # Feedback persen dimakan (opsional, diisi manual)
│
├── output/
│   ├── meals_1.json … meals_7.json   # Menu Senin s.d. Minggu (dihasilkan)
│   ├── rekomendasi_susu.json         # Hasil feedback_susu.py (dihasilkan)
│   └── meals_absorb.json             # Template feedback kosong (manual, disalin ke input/)
│
├── data/                   # Data master — ubah hanya bila paham dampaknya
│   ├── bahan_kategori.tsv
│   ├── day_need.json          upper_limits.json
│   ├── aturan_menu.json       safety.json
│   ├── frekuensi.json
│   ├── Penyerapan.json        asi_coverage.json
│   ├── volume_texture.json    konversi_masak.json
│   ├── satuan_rumah_tangga.json
│   ├── nutrients.json
│   │
│   ├── makanan/
│   │   ├── metode_masak.tsv      # Matriks bahan x cara masak + bumbu + pra-olah
│   │   ├── bumbu_takaran.tsv     # Takaran default bumbu per 100 g bahan
│   │   ├── marinasi.json         # Pra-olah & marinasi protein per usia
│   │   ├── selingan_resep.tsv    # 25 resep selingan
│   │   └── selingan_bahan.tsv    # Bahan tiap resep selingan + KODE
│   │
│   └── who/                   # 12 CSV kurva pertumbuhan WHO
│       ├── lhfa_{boys,girls}_{0_2,2_5}.csv
│       ├── wfl_{boys,girls}_0_2.csv
│       ├── wfh_{boys,girls}_2_5.csv
│       ├── wfa_{boys,girls}_0_5.csv
│       └── hcfa_{boys,girls}_0_5.csv
│
└── mpasi/
    ├── penyusun.py         # Mesin penyusun menu & data master
    ├── who_growth.py       # Kalkulator kurva pertumbuhan WHO
    ├── validasi_input.py   # Validasi ketat all_child.json
    └── validasi_data.py    # Pemeriksa konsistensi data master
```

Catatan: folder `mpasi/` tidak punya `__init__.py` dan tidak memerlukannya (namespace package Python 3). Tidak ada `requirements.txt`; satu-satunya dependensi adalah `pandas`.

---

## 5. Format File Input

> Panduan lengkap untuk pengisi input, termasuk semua kode alergi, catatan dokter, dan arti pesan galat: **[PANDUAN_INPUT.md](PANDUAN_INPUT.md)**.

### `input/all_child.json` (wajib)

Array of object. Contoh:

```json
[
  {
    "id": "CH001",
    "sex": "boys",
    "usia_bulan": 8,
    "berat_kg": 8.4,
    "panjang_cm": 70.5,
    "preferensi_harga": "seimbang",
    "alergi": ["SOY"]
  }
]
```

| Field                     | Wajib | Keterangan                                                                                    |
| :------------------------ | :---- | :-------------------------------------------------------------------------------------------- |
| `id`                      | ya    | String berisi karakter selain spasi dan unik; key dokter harus sama persis. Tidak ada fallback nama |
| `nama`                    | legacy | Diabaikan bila masih dikirim; tidak diteruskan ke output. Nama tampilan dikelola profil backend |
| `sex`                     | ya    | `"boys"` atau `"girls"` (dipakai memilih tabel WHO)                                           |
| `usia_bulan`              | ya    | 6-60                                                                                          |
| `berat_kg`, `panjang_cm`  | ya    | Untuk z-score pertumbuhan                                                                     |
| `preferensi_harga`        | tidak | `"murah"`, `"sedang"`, `"mahal"`, `"seimbang"` (default `"seimbang"`)                         |
| `jumlah_protein_per_hari` | tidak | **Tidak dipakai kode.** Sistem selalu memilih 1 protein per sesi (3 protein berbeda per hari) |
| `alergi`                  | tidak | **Kode keluarga alergen**, lihat di bawah                                                     |
| `lingkar_kepala_cm`       | tidak | Mengaktifkan z-score lingkar kepala                                                           |
| `riwayat_berat`           | tidak | `[[usia_bulan, berat_kg], ...]` untuk cek tren kenaikan berat                                 |
| `resep_dokter`            | —     | **Format lama, ditolak.** Pindahkan ke `input/catatan_dokter.json`                            |
| `kondisi`                 | —     | **Dihapus, ditolak.** Kondisi kesehatan bukan lagi input sistem; penyesuaian menu karena kondisi anak kini hanya lewat `catatan_dokter.json` |

#### PENTING — format `alergi`

Isi dengan **kode keluarga alergen**, bukan nama bahan berbahasa Indonesia. Kode yang salah (misal `"TELUR"`) membuat proses **berhenti** dengan saran kode yang benar.

```
MILK   EGG   FISH   SHELLFISH   PEANUT   TREE_NUT
SOY    WHEAT_GLUTEN   SESAME   POULTRY_MEAT   RED_MEAT   COCONUT
```

Contoh benar: `"alergi": ["EGG", "MILK"]` — bukan `["TELUR", "SUSU"]`.

Daftar resmi beserta pemetaan bahan ke keluarga ada di `data/safety.json` pada blok `allergen_families`.

### `input/milk_formula.json` (opsional)

Contoh bagian ini adalah format legacy modul feedback susu, yang berada di luar request generate utama. Pencocokan key nama perlu diverifikasi terpisah sebelum memakai profil baru tanpa nama; jangan menambahkan `nama` ke `all_child.json` demi menyesuaikan contoh lama.

Dipakai `feedback_susu.py` untuk mengubah kekurangan kalori menjadi gram bubuk / takaran saji. Bila tidak ada, rekomendasi diberikan dalam ml ASI/susu sapi (estimasi 70 kkal per 100 ml).

```json
{
  "Budi": {
    "nama": "Susu Formula X",
    "per_100g": {
      "energi_kkal": 520,
      "protein_g": 15,
      "lemak_g": 26,
      "karbo_g": 56
    },
    "takaran_saji": { "gram_per_saji": 25, "catatan": "1 sendok takar = 25g" }
  }
}
```

### `input/medicine.json` (opsional)

Jadwal obat per anak pada modul CLI pendukung. Panduan lama mencocokkan key nama; migrasi ID modul ini perlu diverifikasi terpisah, tanpa mengembalikan `nama` ke profil AI. Jadwalnya **belum ditampilkan** di output.

### `input/catatan_dokter.json` (opsional)

Catatan konsultasi dokter per anak (kunci = **ID anak**, misalnya `CH002`), menggantikan `resep_dokter` tingkat A/B/C. Key wajib sama persis dengan `all_child[].id`; nama anak tidak dipakai untuk pencocokan. Output memakai `anak[].id` dan `pertumbuhan.id`, tanpa nama anak. Nama dokter, bahan, bumbu, produk, dan resep tetap ada sesuai domain. Nama tampilan anak tetap tersedia dari profil database backend, termasuk untuk notifikasi. Contoh modul pendukung lain dalam panduan CLI ini perlu diverifikasi terpisah dan bukan payload generate utama. Empat bagian, mengikuti form konsultasi:

1. **Target dasar** — durasi program (`mulai`/`selesai`), target harian energi/karbo/protein/lemak (angka atau `"AKG"`), tekstur.
2. **Prioritas** — bahan dan cara masak yang diusahakan muncul **tepat N hari per minggu** (1-7 atau `"setiap_hari"`), tidak pernah lebih.
3. **Daftar hitam** — bahan, bumbu, dan cara masak yang dihindari; berlaku di semua hari dan diperiksa ulang pada menu jadi.
4. **Klinis** — batas gula/garam (hanya bisa memperketat batas usia), tujuan intervensi, jadwal & target evaluasi.

Target, tekstur, gula/garam, dan prioritas hanya berlaku pada tanggal dalam durasi, termasuk batas mulai/selesai. Anak yang mensyaratkan dokter tidak mendapat menu di luar durasi; anak yang boleh mendapat menu standar dapat memakai AKG pada hari tersebut. Output anak yang mendapat menu memuat blok `catatan_dokter` berisi progres prioritas dan pengingat evaluasi. String `"AKG"` pada uraian target di atas adalah fitur input CLI; schema HTTP aktif mensyaratkan empat target numerik positif. Format lengkap, aturan, dan contoh: [PANDUAN_INPUT.md bagian 4](PANDUAN_INPUT.md#4-catatan_dokterjson--catatan-konsultasi-dokter-opsional).

### `input/bahan_sendiri.json` (opsional)

Daftar bahan yang dimiliki keluarga. Hari yang **tanggalnya ≤ `berlaku_sampai`** disusun **hanya** dari bahan ini; hari sesudahnya kembali memakai bahan pilihan sistem. Hari ke-1 rencana = hari `buat_menu.py` dijalankan, hari ke-k = hari ini + (k-1).

```json
{
  "berlaku_sampai": "2026-10-07",
  "karbo": ["Beras giling", "Kentang"],
  "protein": ["Telur ayam kampung", "Tahu", "Ikan lele", "Daging Ayam"],
  "lemak": ["Minyak goreng sawit"],
  "sayur": ["Wortel", "Labu kuning", "Brokoli"],
  "buah": ["Pisang mas", "Pepaya"]
}
```

| Kunci            | Isi                                                                                                 |
| :--------------- | :-------------------------------------------------------------------------------------------------- |
| `berlaku_sampai` | Tanggal terakhir berlaku, format `TTTT-BB-HH`. Bila sudah lewat, berkas diabaikan dengan peringatan |
| `karbo`          | Kategori Serealia / Umbi                                                                            |
| `protein`        | Hewan Laut, Hewan Air Tawar, Mamalia, Unggas, Kacang/Biji (Olahan)                                  |
| `lemak`          | Minyak/Lemak                                                                                        |
| `sayur`          | Sayur                                                                                               |
| `buah`           | Buah (dipakai untuk selingan 1 dan 2)                                                               |

Kelima daftar **wajib diisi**. Nama boleh nama pendek (`"Tahu"`), nama lengkap (`"Tahu, mentah"`), atau KODE (`"CP061"`). Nama yang tidak dikenal, kategori yang salah slot (mis. tahu di `karbo`), dan kunci salah ketik membuat proses **berhenti dengan exit code 1** beserta saran perbaikan.

**Aturan di hari bahan sendiri** hanya dua:

1. **Iterasi bahan per sesi** — tiap slot memakai daftarnya bergiliran sesi demi sesi (sarapan → siang → malam → besok sarapan …). Bila jumlah bahan habis dibagi 3, giliran digeser satu tiap hari supaya hari-harinya tidak identik.
2. **Iterasi cara masak per sesi** — tiap bahan memakai cara masak di matriks bergiliran (mis. kukus → rebus → tumis → kukus …).

Aturan variasi sistem (bahan umum, jeda ulang protein, batas mingguan, goreng 2x/minggu, sayur 2x/minggu, hati + daging ayam) **tidak berlaku**. Yang **tetap berlaku** karena menyangkut keamanan: alergi (termasuk gerbang #3), filter resep dokter dan serat, usia minimum cara masak, sayur tinggi nitrat maksimal 1 jenis/hari, porsi hati dibatasi retinol dan **hati maksimal 1 sesi per hari**, kapasitas lambung, dan batas garam/gula.

Bahan yang tidak boleh untuk seorang anak (mis. tahu untuk anak alergi kedelai) dilewati dan **dilaporkan** di terminal serta di `catatan.peringatan`. Bila sebuah slot tidak menyisakan bahan sama sekali untuk seorang anak, proses berhenti dengan exit code 1. Pengganti bahan di hari ini diambil dari daftar yang sama, bukan dari database.

Output: `meta.sumber_bahan` bernilai `"bahan_sendiri"` atau `"otomatis"`, dan `meta.tanggal`/`meta.hari_label` mengikuti tanggal sebenarnya.

### `input/meals_absorb.json` (opsional, diisi manual)

Contoh berikut merupakan format legacy modul feedback, bukan identitas output generate terbaru. Verifikasi key yang diterima modul tersebut sebelum menghubungkannya dengan output berkunci ID; key nama pada contoh tidak menjadi fallback identitas AI.

Persentase makanan yang dihabiskan per sesi, dikelompokkan per anak lalu per hari.

```json
{
  "Budi": {
    "Senin": {
      "sarapan": 80,
      "selingan_1": 100,
      "siang": 60,
      "selingan_2": 90,
      "malam": 100
    }
  }
}
```

Template kosong (semua sesi 100) tersedia di `output/meals_absorb.json` — salin ke `input/`, lalu ubah angkanya.

File ini **tidak dihasilkan otomatis oleh `buat_menu.py`**; template itu dipelihara manual di repo. Bila `input/meals_absorb.json` tidak ada, `feedback_susu.py` menganggap semua sesi dimakan 100% sehingga rekomendasi susunya nol.

---

## 6. File Data Master

Semua di folder `data/`. Aturan keamanan di sini bersifat **boolean gate** — diterapkan sebelum perhitungan gizi, dan menang atas target gizi apa pun.

| File                         | Isi                                                                 |
| :--------------------------- | :------------------------------------------------------------------ |
| `bahan_kategori.tsv`         | Database 87 bahan + komposisi gizi per 100 g                        |
| `day_need.json`              | Kebutuhan gizi per band usia (AKG)                                  |
| `upper_limits.json`          | Batas atas nutrisi                                                  |
| `asi_coverage.json`          | Persentase kebutuhan yang sudah ditutup ASI per usia                |
| `aturan_menu.json`           | Komposisi sesi, distribusi makro, fokus mikro                       |
| `safety.json`                | Taksonomi alergen, hard exclude, batas per bahan, syarat penyajian  |
| `frekuensi.json`             | Batas frekuensi bahan per minggu                                    |
| `Penyerapan.json`            | Bioavailabilitas zat gizi per kategori                              |
| `volume_texture.json`        | Kapasitas lambung, fraksi selingan, jadwal tekstur                  |
| `konversi_masak.json`        | Faktor konversi berat mentah ke matang per kategori                 |
| `satuan_rumah_tangga.json`   | Konversi gram ke satuan rumah tangga (sdm, buah, butir)             |
| `nutrients.json`             | Daftar zat gizi (id, label, unit, tier)                             |
| `makanan/metode_masak.tsv`   | Matriks 82 baris: bahan x cara masak, bumbu, pra-olah, usia minimum |
| `makanan/bumbu_takaran.tsv`  | Takaran default 7 bumbu, gram per 100 g bahan                       |
| `makanan/marinasi.json`      | Pra-olah & marinasi protein per kategori dan usia                   |
| `makanan/selingan_resep.tsv` | 25 resep selingan (7 untuk 6-8 bln, 6 untuk tiap kelompok lain)     |
| `makanan/selingan_bahan.tsv` | 99 baris bahan resep selingan, tiap baris membawa `kode_bahan`      |
| `who/*.csv`                  | 12 tabel kurva pertumbuhan WHO                                      |

### Kategori bahan

`Buah` · `Sayur` · `Serealia` · `Serealia (Olahan)` · `Umbi` · `Kacang/Biji` · `Kacang/Biji (Olahan)` · `Unggas` · `Mamalia` · `Hewan Laut` · `Hewan Air Tawar` · `Susu/Olahan Susu` · `Minyak/Lemak`

Jumlah per kategori: Sayur 24, Buah 13, Hewan Laut 7, Umbi 6, Kacang/Biji 6, Serealia (Olahan) 6, Hewan Air Tawar 5, Serealia 4, Unggas 4, Susu/Olahan Susu 4, Minyak/Lemak 4, Mamalia 2, Kacang/Biji (Olahan) 2.

`Serealia (Olahan)` berisi tepung, roti, dan tortilla. Kategori ini sengaja dipisah dari `Serealia` supaya **tidak pernah terpilih sebagai karbo sesi utama** — hanya dipakai di dalam resep selingan.

Isi database dipersempit ke bahan yang bisa dicari di seluruh Indonesia — semua tersedia di pasar tradisional. Protein terbatas pada sapi, hati sapi, ayam, hati ayam, telur, tahu, tempe, udang, serta ikan laut dan air tawar yang umum di Jawa (kembung, bandeng, cakalang, teri, bawal, lele, nila, mas, patin, mujair).

### Kolom `KETERSEDIAAN`

Penanda seberapa mudah bahan didapat, untuk rekomendasi pengganti berbasis daerah (fokus awal: Jawa Timur).

| Nilai  | Arti                                                                                                              |
| :----- | :---------------------------------------------------------------------------------------------------------------- |
| `0`    | Sangat mungkin ada di seluruh Indonesia (beras, singkong, ubi jalar, telur ayam, minyak sawit, tahu, tempe, dll.) |
| kosong | Belum diisi                                                                                                       |

Saat ini 23 bahan bernilai `0`, sengaja konservatif. Nilai lain (kode daerah/tingkat) ditentukan oleh pengisi. Kolom ini dibaca oleh `cari_pengganti_lokal()`: **hanya bahan bernilai `0` yang menjadi kandidat pengganti**, sehingga bahan yang belum Anda isi tidak akan muncul sebagai pengganti. Kolom ini belum memengaruhi pemilihan menu utama. Nilai yang dianggap "mudah" diatur di konstanta `KETERSEDIAAN_MUDAH` pada `mpasi/penyusun.py`.

### Menambah bahan baru

Isi seluruh 29 kolom `bahan_kategori.tsv` (kolom gizi yang tidak diketahui boleh `0`; kolom `KETERSEDIAAN` boleh dikosongkan), lalu perhatikan dua hal:

1. **Prefix KODE menentukan alergen.** `JR`/`JP` otomatis jadi `MILK`, `HR`/`HP` jadi `EGG`. Keluarga lain ditentukan dari nama bahan lewat tabel `overrides` di `safety.json`. Bahan ikan misalnya harus mengandung kata "ikan" pada namanya, atau ditambahkan override sendiri — kalau tidak, alergi ikan tidak akan memblokirnya.
2. **Kategori menentukan perilaku.** Kategori dipakai untuk faktor konversi masak, bioavailabilitas, rotasi sesi utama, dan batas frekuensi.

---

## 7. Cara Masak & Bumbu Sesi Utama

Tiap sesi makan memakai **1 protein berbeda**. Yang membedakan sarapan, siang, dan malam adalah protein, karbo, sayur, serta cara masaknya. Sumber cara masak: `data/makanan/metode_masak.tsv` — matriks 82 baris untuk 26 bahan (cara masak, marinasi, pra-olah, bumbu, tekstur hasil, usia minimum). Matriks ini menggantikan `data/makanan/resep.json` yang **sudah dihapus**.

### Protein per sesi

- Bahan **umum** (`KETERSEDIAAN = 0`) dipakai lebih dulu.
- **Tidak boleh terulang sebelum hari ke-3**: bahan hari d baru boleh lagi di hari d+2 (konstanta `JEDA_ULANG_PROTEIN_HARI`).
- **Hari berhati:** daging ayam ikut ditambahkan di sesi hati yang sama. Hati hanya boleh separuh batas protein sesi, supaya ayam tidak tinggal sisa nyaris nol (dulu 0,8 g pada bayi 8 bulan). Porsi hati juga dibatasi agar retinol ≤ 50% UL harian (`max_retinol_persen_ul_per_hari` di `safety.json`, keputusan desain), sisa protein dipenuhi ayam.
- **Batas hati keras:** maksimal 3 hari/minggu untuk semua jenis hati gabungan, tidak di hari berturut-turut, dan tidak ikut dilepas fallback.
- Bila kolam bahan umum terlalu kecil (mis. alergi telur/ikan/kedelai), jeda ulang lalu bahan non-umum dilonggarkan, dan setiap pelonggaran dicatat di `menu.protein_hari.catatan`.

### Aturan pemilihan cara masak

1. **Usia anak** — `usia_min_bulan` di matriks. Tumis dan Goreng minimum 12 bulan, jadi bayi 6-11 bulan hanya punya Kukus dan Rebus.
2. **Goreng maksimal 2x per minggu** per anak.
3. **Pasangan (bahan, cara) yang belum pernah dipakai** di rencana ini didahulukan.

### Menu bersama sekelompok umur

Anak **tanpa catatan dokter** yang berada di kelompok umur yang sama (6-8, 9-11, 12-23, atau 24-60 bulan — kelompok selingan yang sudah ada) mendapat **bahan yang sama persis** di sesi utama maupun selingan setiap hari. Hanya porsi (gram), cara masak, dan pengganti yang tetap dihitung sendiri per anak.

- **Anak dengan catatan dokter selalu individual** — tidak pernah ikut kelompok, karena fokusnya ke tujuan dokternya sendiri, bukan ke keseragaman dengan anak lain.
- **Alergi tetap diperiksa per anak.** Bila bahan bersama hari itu ternyata alergen bagi SATU anak, hanya anak itu yang menyimpang ke jalur individual penuh untuk hari itu; anak lain di kelompok tetap memakai bahan bersama. Karena kolam bahan umum cuma sekitar 7 protein, alergen yang umum (telur, ikan, kedelai) membuat anak alergi cukup sering menyimpang — ini bukan bug, melihat kolamnya memang kecil (lihat bagian "Protein per sesi" di atas).
- **Porsi tetap beda sesuai usia/target masing-masing**, walau bahannya sama. Dalam praktik, usia yang beda tapi di kelompok umur yang sama biasanya juga punya target AKG yang sama (band AKG lebih lebar dari kelompok selingan untuk 6-23 bulan), sehingga gram ikut sama — kecuali kelompok "24-60 bulan", yang membelah dua band AKG (12-47 dan 48-83 bulan), di situ gram bisa beda walau bahan sama.
- **Cara masak, goreng mingguan, dan pasangan bahan-cara tetap per anak** (bukan dibagi), karena itu menyangkut tubuh masing-masing anak, bukan soal bahan.
- **Batas mingguan (sayur 2x, hati 3x, dst.) tetap benar** untuk anak yang sering menyimpang: setiap anak punya ledger pribadi yang disinkronkan dari hari-hari ia memakai bahan bersama, jadi jeda ulang dan batas mingguannya tidak "lupa" hanya karena hari itu ia menyimpang.

Bayi <12 bulan hanya punya kukus dan rebus, ditambah orak-arik untuk telur.

### Karbo & sayur per sesi

- **Karbo:** satu per sesi dan wajib berbeda, diambil dari `Serealia` + `Umbi`. **Sarapan selalu dari Serealia** — tanpa aturan ini umbi mendominasi (6 kandidat umbi vs 3 serealia) sampai anak tidak pernah makan beras.
- **Sayur:** dipilih di dalam `susun_sesi()` berdasarkan skor mikronutrien, dengan pengecualian sayur yang sudah dipakai sesi lain hari ini, yang sudah menyentuh **batas 2x/minggu**, dan yang dipakai **dua hari terakhir** (tidak kembali sebelum hari ke-3; dengan jeda 1 hari menunya bergantian dua set, Senin = Rabu). Hasilnya sekitar 12 jenis sayur per minggu.

### Pra-olah sayur agar tidak pahit

Kolom `pra_olah` di matriks. Prinsipnya rebus **tanpa penutup** agar senyawa sulfur/glukosinolat menguap — bukan menambah garam, karena garam terlarang di bawah 12 bulan.

| Sayur                                                | Pra-olah                                                                                      |
| :--------------------------------------------------- | :-------------------------------------------------------------------------------------------- |
| Daun singkong                                        | Rebus 10-15 menit tanpa penutup, **buang air rebusan pertama** (rasa pahit + senyawa sianida) |
| Kembang kol                                          | Rendam air 5 menit, masak tanpa penutup maksimal 5 menit                                      |
| Sawi                                                 | Rebus 1-2 menit tanpa penutup lalu tiriskan                                                   |
| Daun kelor                                           | Pakai daun muda, masak maksimal 3 menit                                                       |
| Brokoli, daun kubis, terong, bayam, kangkung, pakcoy | Masak singkat tanpa penutup                                                                   |

Sayur yang tidak pahit (wortel, tomat, buncis, kacang panjang, labu, jagung, oyong, tauge) tidak diberi pra-olah.

### Sayur tinggi nitrat

Bayam, kangkung, sawi, dan pakcoy dibatasi **maksimal 1 jenis per hari** dan diberi peringatan jangan dipanaskan ulang. Pantangan khusus anak mengikuti catatan dokter; gejala bukan input profil baru dan tidak mengaktifkan aturan gejala legacy secara otomatis. Dasarnya EFSA CONTAM 2010 dan ADI nitrat 3,7 mg/kg BB/hari — rinciannya di [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md).

### Takaran bumbu

`bumbu_takaran.tsv` menyimpan gram per 100 g bahan, lalu diskalakan ke berat bahan sesi itu. Bawang putih 2 g/100 g → untuk ikan 6.4 g menjadi `0.32 g (acuan: 0.5 siung per 100 g bahan)`.

### Batas gula & garam per sesi

Diturunkan dari data proyek, bukan angka tetap:

```
garam (g) = (UL natrium - target natrium harian) / 393 mg per g garam / 3 sesi
```

| Band usia          | UL natrium | Target harian | Garam/sesi | Gula/sesi         |
| :----------------- | :--------- | :------------ | :--------- | :---------------- |
| 6-11 bln           | —          | 370 mg        | **0 g**    | **0 g**           |
| 12-47 bln (1-3 th) | 1200 mg    | 800 mg        | 0.34 g     | **0 g** (<24 bln) |
| 48-83 bln (4-6 th) | 1500 mg    | 900 mg        | 0.51 g     | 5% energi sesi    |

Garam 0 di bawah 12 bulan dan gula 0 di bawah 24 bulan mengikuti `hard_exclude_by_age` di `safety.json`. Gula tidak dilacak sebagai zat gizi sehingga memakai batas WHO 5% energi (1 g gula = 4 kkal).

Catatan di output mengurangkan garam/gula yang **sudah** dipakai bumbu resep, contoh: _"batasi penggunaan garam 0 g (jatah 0.34 g sudah terpakai bumbu resep)"_.

Garam di `marinasi.json` untuk usia 24-60 bulan **sudah diturunkan dari 0.5 g ke 0.2 g** agar tidak melebihi jatah; sisa 0.14 g masih boleh untuk bumbu lain.

### Menambah baris matriks

Kolom: `bahan`, `kelompok`, `cara_masak`, `marinasi`, `pra_olah`, `tekstur_hasil`, `bumbu` (dipisah `|`), `intensitas_rasa`, `usia_min_bulan`, `catatan`, `sumber`.

Kolom `sumber` menandai asal baris: `asli` (40 baris dari dokumen sumber) atau `turunan` (42 baris diturunkan dari pola yang ada — hati mengikuti daging sapi, udang mengikuti ikan, sayur pahit mengikuti brokoli). Baris `turunan` belum diverifikasi ahli gizi; rinciannya di [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md).

Nama di kolom `bahan` bersifat generik ("Ikan" mencakup semua ikan). Pemetaan baris database ke nama generik ada di `PETA_MATRIKS` dalam `buat_menu.py`; bahan yang tidak punya baris sendiri jatuh ke `Sayuran lain`.

---

## 8. Aturan Selingan

Selingan tidak lagi disusun dari satu bahan lepas, melainkan memilih **satu resep utuh** dari `selingan_resep.tsv`, lalu berat bahannya diskalakan. Aturan yang ditegakkan:

1. **Kelompok umur resep tidak boleh melebihi umur anak.** Resep 24-60 bulan tidak akan pernah disarankan untuk bayi 9 bulan.
2. **Tidak ada resep yang sama dalam jendela 3 hari**, berlaku lintas kedua slot selingan — bukan per slot.
3. **Resep kelompok umur lebih muda boleh dipinjam**, tapi hanya bila kelompok umur anak sendiri sudah habis terpakai dalam 3 hari terakhir, atau tidak ada yang lolos filter. Alasannya dicatat di field `catatan` pada output.
4. **Selingan 1 wajib mengandung bahan berkategori Buah.**
5. **Bahan beralergen selalu diblokir.** Keluarga alergen dihitung dari `kode_bahan`, bukan dari kolom `alergen_deklarasi` — kolom itu hanya catatan untuk manusia.
6. **Total porsi matang diskalakan ke 50% kapasitas lambung** (lihat `volume_texture.json`), dengan berat tiap bahan naik/turun proporsional. Bumbu takaran kecil (minyak 0.5 sdt, chia, baking powder) tidak diskalakan.
7. **Bila tidak ada resep yang lolos:** selingan 1 jatuh ke buah tunggal, selingan 2 jatuh ke umbi tunggal.
8. **Beban frekuensi.** Dari bahan selingan, hanya protein hewani & alergen umum (telur, susu/yogurt/keju, ikan, ayam) yang dibebankan ke batas 2x/minggu. Buah, umbi, dan tepung tidak — kalau dibebankan, bahan populer cepat kena batas dan pool resep terkunci di pertengahan minggu.
9. **Selingan 2 tidak dibebankan ke target kalori harian** — dianggap tambahan.

`beri_id_selingan()` memberi identitas output yang harus dipertahankan oleh integrasi:

| Objek | Identitas | Contoh |
| :--- | :--- | :--- |
| Selingan pertama/kedua | `id` objek selingan | `s1`, `s2` |
| Bahan utama selingan | `slot`, tanpa field `id` bahan tambahan | `s1a-0`, `s1b-0`, `s2a-0` |
| Pengganti suatu bahan selingan | `id` di dalam daftar komponen asal | `s1a-1`, `s1a-2`, `s1b-1` |

Identitas ini hanya berlaku dalam satu anak-hari dan dapat berulang pada anak/hari lain. Semua bahan utama merupakan komponen simultan. Jangan mengganti slot unik menjadi `selingan` atau menganggap komponen berbeda sebagai alternatif satu sama lain. Bahan sesi utama tetap memakai `karbo`, `protein`, `protein_tambahan`, `sayur`, dan `lemak`.

### Menambah atau mengubah resep selingan

Kedua TSV saling terhubung lewat `resep_id`:

- `selingan_resep.tsv` — satu baris per resep: `kelompok_umur`, `resep_id`, `nama_resep`, `tekstur`, `porsi_referensi`, `alergen_deklarasi`, `bentuk_penyajian`, `persiapan`
- `selingan_bahan.tsv` — satu baris per bahan: `resep_id`, `urutan`, `bahan`, `kode_bahan`, `takaran_asli`, `gram`, `basis`, `skala`, `peran`, `cara_masak`, `profil_rasa`

Ketentuan kolom penting:

| Kolom           | Nilai                           | Catatan                                                               |
| :-------------- | :------------------------------ | :-------------------------------------------------------------------- |
| `kelompok_umur` | `6-8`, `9-11`, `12-23`, `24-60` | Harus persis salah satu                                               |
| `kode_bahan`    | KODE dari `bahan_kategori.tsv`  | Kosongkan hanya untuk bahan non-gizi (air, baking powder, kayu manis) |
| `gram`          | angka                           | `0` untuk bahan yang tidak dihitung gizinya                           |
| `basis`         | `mentah` / `matang`             | `matang` dipakai untuk nasi & kacang matang                           |
| `skala`         | `ya` / `tidak`                  | `tidak` untuk bumbu takaran kecil                                     |

**`kode_bahan` yang tidak dikenal database akan membuat seluruh resep dibuang** — bukan disajikan tanpa pemeriksaan alergen. Bila sebuah resep tidak pernah muncul di output, periksa kode bahannya lebih dahulu.

---

## 9. Gerbang Keamanan

Gerbang pertumbuhan berlaku **per anak dan per tanggal**. Satu anak `refer_urgent` tidak otomatis membatalkan menu anak lain.

| Status awal | Tanpa catatan yang berlaku | Dengan catatan aktif pada tanggal menu |
| :--- | :--- | :--- |
| `plan` | Menu standar dibuat | Menu dengan target dokter |
| `plan_with_note` | Menu dibuat dengan catatan pertumbuhan | Menu dengan catatan pertumbuhan dan target dokter |
| `need_catatan_dokter` | Tidak ada pada daftar menu; ID masuk `anak_perlu_catatan_dokter` | Menu dokter; aksi output menjadi `plan_with_note` |
| `refer_urgent` | Tidak ada pada daftar menu; ID dan pesan masuk `anak_dirujuk` | Menu dokter; aksi output menjadi `plan_with_note` |

Di luar durasi, anak yang mensyaratkan dokter tidak mendapat menu dan kembali dicatat sesuai status awalnya. Anak lain tetap diproses. `plan_with_note` dengan label antropometri di luar normal tidak berarti menu tersebut harus diblokir ulang oleh backend.

Jika seluruh anak terhalang di gerbang awal, CLI menulis `error`, map `pertumbuhan` berkunci ID, dan daftar terkait ke `meals_1.json`; exit code dapat tetap 0 dan berkas hari lain dari proses sebelumnya dapat tertinggal. API mengembalikan **`422` tanpa `hari`**. Input schema/domain yang tidak valid juga memakai `422`, dengan rincian galatnya sendiri.

Pemeriksaan akhir alergi dan pantangan dokter tetap memeriksa seluruh hasil, termasuk bahan pengganti. Pelanggaran pada tahap ini menolak seluruh output menu; API memakai **`500` tanpa menu**. Sukses penuh maupun sebagian memakai **`200`**, dengan daftar terhalang pada setiap hari. `anak: []` dapat sah pada satu hari bila semua anak yang lolos gerbang awal tidak mendapat menu pada tanggal itu.

Gerbang `need_catatan_dokter` menggunakan batas LHFA/WFL(WFH)/WFA di luar -2 s.d. +2 SD; HCFA tidak ikut diperiksa untuk aturan ini, dan nilai tepat pada batas masih normal. Kondisi kesehatan yang ditulis orang tua tidak memicu penyesuaian menu otomatis; penyesuaian tersebut tetap melalui catatan dokter. Lihat [pemetaan status](../new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md) untuk contoh keluaran.

---

## 10. Modul & Fungsi Utama

### `buat_menu.py`

| Fungsi                           | Peran                                                                                        |
| :------------------------------- | :------------------------------------------------------------------------------------------- |
| `main()`                         | Entry point: muat profil/map dokter berkunci ID, gerbang per anak, loop 7 hari dengan kelayakan tanggal, pemeriksaan akhir, simpan output |
| `muat_anak()`                    | Muat profil berkunci ID; integrasi obat/susu CLI legacy perlu diverifikasi terpisah |
| `hitung_pertumbuhan()`           | z-score & status gizi WHO untuk semua anak                                                   |
| `hitung_kebutuhan()`             | Target gizi + filter pantangan dokter per anak                                               |
| `susun_menu_harian_untuk_anak()` | Menu 1 anak 1 hari: karbo per sesi, protein harian, susun 3 sesi, pilih selingan             |
| `susun_sesi_harian()`            | Susun 1 sesi utama, teruskan `exclude_sayur`                                                 |
| `muat_resep_selingan()`          | Baca kedua TSV selingan, resolve `kode_bahan` ke database, hitung alergen per resep          |
| `pilih_selingan()`               | Pilih selingan 1/2 sesuai 9 aturan di [bagian 8](#8-aturan-selingan)                         |
| `beri_id_selingan()`             | Beri ID selingan `s1/s2`, slot komponen unik, dan ID alternatif dalam satu anak-hari |
| `kena_batas_frekuensi()`         | Tentukan apakah sebuah bahan selingan dibebankan ke batas 2x/minggu                          |
| `muat_metode_masak()`            | Baca `metode_masak.tsv` + `bumbu_takaran.tsv`                                                |
| `bahan_matriks()`                | Petakan baris database ke nama bahan generik di matriks                                      |
| `pilih_cara_masak()`             | Pilih cara masak: saring usia, batasi goreng, beda antar sesi                                |
| `bumbu_dengan_takaran()`         | Beri takaran bumbu, diskalakan dari berat bahan                                              |
| `batas_gula_garam()`             | Hitung batas garam/gula per sesi dari `upper_limits.json` + `day_need.json`                  |
| `catatan_gula_garam()`           | Susun catatan batas, dikurangi garam/gula yang sudah dipakai resep                           |
| `build_panduan_masak()`          | Langkah masak dari matriks: pra-olah, marinasi, cara masak per bahan, bumbu, estimasi waktu  |
| `build_menu_per_anak()`          | Rakit struktur output akhir termasuk makro & bahan pengganti                                 |
| `hitung_ulang_panduan_masak()`   | Hitung ulang nama masakan & langkah ON-DEMAND bila orang tua memilih bahan pengganti (bukan dihitung di muka untuk semua kombinasi) |

### `mpasi/penyusun.py`

| Fungsi                    | Peran                                                                                                                                                              |
| :------------------------ | :----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Tabel`                   | Memuat seluruh data master; `serap()` bioavailabilitas, `fk()` faktor konversi masak                                                                               |
| `Anak`, `SesiHasil`       | Struktur data profil anak & hasil satu sesi                                                                                                                        |
| `muat_bahan()`            | Baca `bahan_kategori.tsv` jadi DataFrame + kolom turunan                                                                                                           |
| `kebutuhan_makanan()`     | Kebutuhan gizi setelah dikurangi cakupan ASI                                                                                                                       |
| `mpasi/catatan_dokter.py` | Validasi `catatan_dokter.json`, penerapan target, jadwal prioritas (`terjadwal()`), daftar hitam                                                                   |
| `pilih_protein_harian()`  | Pilih 3 protein berbeda per hari: aturan keras, jeda ulang, hari berhati + daging ayam                                                                             |
| `batas_retinol_gram()`    | Batas gram hati agar retinol ≤ bagian UL                                                                                                                           |
| `susun_sesi()`            | **Inti algoritma**: Karbo -> Protein (+ pendamping hati) -> Lemak -> Sayur, makro dulu mikro mengikuti. Parameter `exclude_sayur` memaksa sayur berbeda antar sesi |
| `pilih_bahan_rotasi()`    | Pemilih bahan dengan rotasi harian/mingguan dan fallback bertingkat                                                                                                |
| `keluarga_alergen()`      | Tentukan keluarga alergen sebuah bahan dari prefix KODE + override nama                                                                                            |
| `validasi_alergi_menu()`  | Pemeriksaan ulang alergi atas menu yang sudah jadi (gerbang keamanan ke-3)                                                                                         |
| `cari_pengganti_lokal()`  | 3 pengganti yang mudah ditemui (`KETERSEDIAAN` = 0), lintas kategori untuk sesi utama, berat dihitung ulang menurut makro utama peran                              |
| `filter_serat()`          | Buang bahan tinggi serat untuk usia di bawah 12 bulan                                                                                                              |
| `ambil_marinasi()`        | Ambil pra-olah & marinasi protein per kategori dan usia                                                                                                            |
| `gram_ke_satuan()`        | Konversi gram ke satuan rumah tangga, format desimal (`0.5`, bukan `½`)                                                                                            |
| `maks_per_minggu()`       | Batas frekuensi mingguan sebuah bahan                                                                                                                              |

### `mpasi/who_growth.py`

| Fungsi                   | Peran                                                                                   |
| :----------------------- | :-------------------------------------------------------------------------------------- |
| `WHOTables`              | Muat 12 CSV kurva WHO (lhfa, wfl, wfh, wfa, hcfa)                                       |
| `zscore()`               | Hitung z-score metode LMS                                                               |
| `classify()`             | Klasifikasi status gizi mengacu Permenkes No. 2 Tahun 2020                              |
| `assess()`               | Nilai status pertumbuhan & tentukan tindakan (`plan`, `plan_with_note`, `need_catatan_dokter`, `refer_urgent`) |
| `growth_velocity_flag()` | Periksa tren kenaikan berat 2 bulan terakhir                                            |

---

## 11. Troubleshooting

| Gejala                                     | Penyebab & solusi                                                                                                                                            |
| :----------------------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `output/meals_1.json` hanya berisi `error` | Salah satu gerbang keamanan aktif. Baca isi `error` — ini perilaku yang benar, bukan bug.                                                                    |
| Alergi anak sepertinya diabaikan           | Kode di `alergi` tidak memakai keluarga alergen resmi. Lihat [peringatan di bagian 5](#penting--format-alergi).                                              |
| Sebuah resep selingan tidak pernah muncul  | Cek `kode_bahan` di `selingan_bahan.tsv` — kode yang tidak dikenal membuat resep dibuang. Bisa juga tersaring alergi atau aturan 3 hari. |
| Selingan jatuh ke buah/umbi tunggal terus  | Pool resep untuk kelompok umur itu habis karena filter alergi. Tambah resep di `selingan_resep.tsv`.                                                 |
| Muncul `Fallback Level 2-7` di terminal    | Bahan yang memenuhi semua batasan tidak ada, jadi batasan dilepas bertahap. **Alergi tetap dihormati di semua level.**                                       |
| Cara masak sesi sama semua                 | Anak di bawah 12 bulan hanya boleh Kukus & Rebus, jadi 3 sesi hanya bisa 2 cara. Variasinya datang dari karbo & sayur yang berganti tiap sesi.               |
| Sebuah sayur tidak pernah muncul           | Batas 2x/minggu, atau tersaring filter serat menurut usia (<12 bln).                                                                             |
| `rekomendasi_susu.json` semua nol          | `input/meals_absorb.json` belum ada, jadi semua sesi dianggap dimakan 100%.                                                                                  |
| `ModuleNotFoundError: pandas`              | `pip install pandas`                                                                                                                                         |
| `SyntaxError` saat menjalankan             | Versi Python terlalu lama. Cek dengan `python --version`, butuh 3.8+.                                                                                        |

---

## 12. Pengujian & Validasi

```bash
python -m unittest discover -s tests -t .   # 205 tes, sekitar 48 detik
python -m mpasi.validasi_data               # periksa konsistensi data master
```

| Berkas tes               | Yang diuji                                                                                                                                                         |
| :----------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `test_alergi.py`         | 12 keluarga alergen + 3 bayi (bahan utama **dan** pengganti), 5 kasus gerbang #3, dan gerbang #3 ujung-ke-ujung dengan filter pemilihan sengaja dibutakan          |
| `test_nitrat.py`         | maksimal 1 sayur nitrat/hari, ADI (EFSA CONTAM 2010)                                                                                                                |
| `test_menu.py`           | karbo & sayur beda per sesi, goreng ≤2x, sayur ≤2x/minggu, aturan selingan, garam/gula per usia, pengganti mudah ditemui, faktor masak per usia, laporan kecukupan |
| `test_validasi_input.py` | input salah ditolak, exit code 1                                                                                                                                   |
| `test_data.py`           | konsistensi data master, AKG Permenkes, batas kelompok umur, 25 resep selingan termuat                                                                             |
| `test_hasil_mingguan.py` | marinasi telur/hati, ayam pendamping bermakna, sayur tidak kembali sebelum hari ke-3, karbo beda keluarga per sesi, tanpa pesan buah keliru |
| `test_hasil_mingguan.py` (kelas `TestPembagianLambung`) | sayur 10%, makanan utama maks 90%, selingan 50% kapasitas |
| `test_catatan_dokter.py` | validasi form dokter, penyebaran & kuota prioritas, daftar hitam di semua hari, tekstur/gula, pengingat evaluasi, migrasi resep lama, bahan tanpa langkah masak saat semua cara dilarang, lemak_g eksplisit jadi aturan mutlak |
| `test_menu_bersama.py` | anak sekelompok umur tanpa catatan dokter mendapat bahan sama (gram tetap beda sesuai usia/target), anak alergi menyimpang sendiri, anak dengan catatan dokter tidak ikut kelompok, cara masak tetap per anak, batas mingguan tetap benar walau anak sering menyimpang |
| `test_zscore_ekstrem.py` | Verifikasi kontrak per anak: kebutuhan dokter/rujukan, batas tepat -2/+2 dan pengecualian HCFA, serta penerapan dokter hanya pada tanggal aktif; cakupan aktual tes perlu diperiksa terhadap kontrak terbaru |
| `test_dokter_x_sendiri.py` | interaksi catatan_dokter.json x bahan_sendiri.json: pantangan memblokir semua/sebagian bahan orang tua, prioritas yang tidak ada di daftar tidak dijadwalkan palsu dan kuotanya tetap bisa dikejar sesudahnya, target & batas garam/gula dokter tetap berlaku, cara masak dihindari tetap berlaku saat iterasi |
| `test_bahan_sendiri.py`  | validasi berkas, iterasi bahan & cara masak, hanya bahan dari daftar, tanggal batas, alergi/nitrat/hati tetap berlaku                                              |
| `test_protein_sesi.py`   | 3 protein berbeda per hari, jeda ulang, hari berhati + ayam, hati ≤3 hari/minggu dan tidak berturut-turut, porsi hati dibatasi retinol                             |
| `test_frekuensi.py`      | batas khusus hati/teri bersifat keras, tidak dilepas fallback                                                                                                      |
| `test_cache.py`          | cache performa (`baris()`, `keluarga_alergen`) memberi hasil yang sama dengan hitungan langsung                                                                    |
| `test_hitung_ulang_panduan_masak.py` | nama masakan berubah sesuai bahan pengganti (termasuk nama "Sup" ikut berubah) dan `langkah` tetap pakai placeholder (bukan nama bahan), kode tidak ditemukan, kategori tidak cocok slot, alergen ditolak, slot/kode bahan asli tidak valid |
| `test_langkah_template.py` | `langkah` memakai placeholder `$Karbo`/`$Protein`/dst. bukan nama bahan yang sudah di-resolve, konsisten di semua baris yang menyebut slot yang sama (pra-olah + langkah masak), tidak ada field tambahan selain `langkah` |

Tes dirancang menangkap kerusakan, dan itu sudah diuji: mematikan batas nitrat harian, melumpuhkan gerbang #3, atau melepas faktor masak per usia masing-masing membuat tes gagal.

**Validasi input.** `all_child.json` diperiksa sebelum menu disusun. Kode alergi yang tidak dikenal (mis. `"TELUR"`, `"egg"`) membuat proses **berhenti dengan exit code 1** dan `meals_1.json` berisi daftar galat beserta saran (`Maksud Anda 'EGG'?`). Hal yang sama berlaku untuk `sex`, usia di luar 6-60 bulan, ID hilang/kosong/duplikat, `preferensi_harga` yang salah, dan field `kondisi`/`resep_dokter` yang sudah tidak didukung. Nama legacy diabaikan; nama tampilan sama tidak membuat ID yang berbeda menjadi duplikat.

**Verifikasi kontrak baru yang diperlukan.** Tambahkan/periksa kasus tanpa nama, key dokter sama persis dengan ID, `pertumbuhan.id`, error root berkunci ID, warning berawalan ID, selingan `s1/s2` dengan slot/alternatif terpisah, dan identitas selingan yang berulang pada anak/hari lain. Fixture lama yang masih memuat nama dan slot generik bukan bukti sukses kontrak terbaru dan perlu dihasilkan ulang melalui engine. Pembaruan dokumentasi ini tidak menjalankan pengujian tersebut.

**Validasi data.** `validasi_data` menangkap angka yang tidak masuk akal secara internal (salah ketik, neraca massa, energi yang tidak cocok dengan makronya). Ini **bukan** verifikasi terhadap TKPI/USDA; itu tetap butuh dokumen sumber dan ahli gizi.

**Laporan kecukupan.** Tiap anak punya blok `kecukupan` per hari: energi dan protein yang tercapai (sesi utama + selingan) terhadap kebutuhan, `status` (`cukup` ≥90%, `kurang` 70-90%, `sangat_kurang` <70%), dan `pesan`. Ambangnya keputusan desain, bukan standar gizi. Ringkasannya muncul di `catatan.peringatan_kecukupan`.

---

## 13. Sumber Data

Setiap angka dan aturan di sistem ini dicatat asalnya pada [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md), termasuk penandaan mana yang standar (WHO, Permenkes, TKPI), mana yang diturunkan dari data proyek, dan mana yang **masih perlu diperiksa** — misalnya 42 baris matriks cara masak yang diturunkan dari pola dan komposisi gizi 25 bahan tambahan yang belum dicocokkan satu per satu dengan dokumen TKPI.

---

## 14. Panduan Integrasi App (Flutter)

Bagian ini untuk app mobile yang menampilkan `output/meals_N.json` dan ingin memperlihatkan bahan pengganti ke orang tua.

### 14.0 Identitas anak dan pembungkus respons

Untuk HTTP, respons sukses hanya berisi root `meta` dan `hari`, tanpa `error: null`. Di setiap hari, `anak[].id` dan `anak[].pertumbuhan.id` mengacu pada ID yang sama; nama anak tidak dikembalikan. Ambil nama tampilan dari profil database backend berdasarkan ID. Warning kecukupan diawali ID, dan error root `pertumbuhan` berkunci ID.

Jangan mengasumsikan jumlah anak pada semua hari sama dengan jumlah request. Periksa `catatan.anak_perlu_catatan_dokter` dan `catatan.anak_dirujuk` pada setiap hari, termasuk hari dengan `anak: []`. Informasi terhalang harus tetap dapat ditampilkan walau anak tidak memiliki menu baru. Bedakan warning `kecukupan.status="kurang"` dari blokir klinis.

Identitas selingan/komponen mengikuti [bagian 8](#8-aturan-selingan); ID seperti `s1` dan `s1a-1` harus dibaca bersama konteks ID anak dan tanggal, bukan sebagai ID global. Nama bahan dalam contoh berikut tetap sah; penghapusan `nama` hanya berlaku pada identitas anak.

### 14.1 `panduan_masak.langkah` memakai placeholder, bukan nama bahan jadi

Tiap sesi (`menu.sesi.<nama_sesi>.panduan_masak`) punya `langkah`: daftar kalimat langkah masak. Sistem ini **tidak** menulis nama bahan langsung di kalimat itu — di posisi nama bahan, ditulis placeholder sesuai nama slot:

```json
"langkah": [
  "1. Rebus $Karbo (0.75 sdm (8g)) bersama bawang putih, bawang merah hingga lunak. Dimasak jadi bubur dengan kaldu",
  "2. Kukus $Protein (7.2g) bersama bawang putih, bawang merah, jahe hingga lunak. Cocok untuk MPASI",
  "3. PRA-OLAH $Sayur: Pakai daun muda saja, masak singkat maksimal 3 menit - terlalu lama membuat pahit.",
  "4. Kukus $Sayur (0.75 genggam (7g)) bersama bawang putih hingga lunak. Sesuaikan ukuran potongan dengan usia anak",
  "5. Tambahkan $Lemak (0.75 sdm (4g)) setelah masakan diangkat, aduk rata.",
  "6. Haluskan seluruh bahan hingga puree (halus), saring bila masih ada serat kasar."
]
```

Placeholder yang mungkin muncul: `$Karbo`, `$Protein`, `$ProteinTambahan` (pendamping hati, hanya muncul di hari berhati), `$Sayur`, `$Lemak`. Satu placeholder dipakai **konsisten** di semua baris yang menyebut slot itu (lihat `$Sayur` di langkah 3 dan 4 di atas) — tidak ada baris yang mencampur nama asli dengan placeholder.

> `resep_nama` dan `jenis_masakan` (judul masakan, mis. `"Bubur, Sup telur ayam ras"`) **tidak** memakai placeholder — keduanya sudah final untuk bahan yang direkomendasikan hari itu. Hanya `langkah` yang template.

### 14.2 Mengganti placeholder dengan nama bahan

Nama bahan untuk tiap slot sudah ada di `menu.sesi.<nama_sesi>.bahan`, array yang sejajar dengan slot-slot di atas:

```json
"bahan": [
  { "slot": "karbo", "kode": "AR001", "nama": "Beras giling, mentah", "satuan": "0.75 sdm (8g)", "pengganti": [ { "kode": "BR030", "nama": "Ubi jalar merah, segar", "satuan": "0.5 potong (18g)" }, ... ] },
  { "slot": "protein", "kode": "HR002", "nama": "Telur ayam ras, segar", ... },
  ...
]
```

Pseudocode Dart untuk menampilkan `langkah` dengan nama bahan terisi -- **hanya untuk bahan yang SEDANG berlaku** (rekomendasi hari ini, atau hasil `hitung_ulang_panduan_masak()` yang sudah dihitung ulang server). Jangan beri fungsi ini kode `pengganti` yang belum diproses `hitung_ulang_panduan_masak()` -- lihat peringatan di [14.3](#143-kapan-substitusi-sederhana-ini-cukup-kapan-harus-panggil-hitung_ulang_panduan_masak) kenapa itu bisa menghasilkan langkah yang salah:

```dart
String placeholderUntukSlot(String slot) {
  // "protein_tambahan" -> "\$ProteinTambahan"
  final kata = slot.split('_').map((s) => s[0].toUpperCase() + s.substring(1));
  return '\$${kata.join()}';
}

// `bahanSesi` = `sesi.bahan` dari menu asli, ATAU dari hasil
// hitung_ulang_panduan_masak() setelah orang tua benar-benar memilih
// pengganti -- BUKAN daftar `pengganti` yang belum diproses fungsi itu.
String renderLangkah(String langkahMentah, List<Map<String, dynamic>> bahanSesi) {
  var hasil = langkahMentah;
  for (final b in bahanSesi) {
    final placeholder = placeholderUntukSlot(b['slot']);
    hasil = hasil.replaceFirst(placeholder, '${b['nama']} (${b['satuan']})');
  }
  return hasil;
}
```

(Pseudocode di atas untuk ilustrasi alur, bukan Dart yang siap tempel — sesuaikan dengan null-safety dan model data Anda sendiri.)

### 14.3 Kapan substitusi sederhana ini CUKUP, kapan HARUS panggil `hitung_ulang_panduan_masak()`

**Substitusi placeholder (14.2) HANYA aman untuk menampilkan bahan yang SEDANG berlaku** (rekomendasi hari ini, atau hasil `hitung_ulang_panduan_masak()` yang sudah dihitung ulang) — bukan untuk mensimulasikan bahan LAIN secara ad-hoc di app, sekalipun kelihatannya sekategori dan cara masaknya sama. Alasannya: potongan teks di sekitar placeholder (bumbu marinasi, langkah PRA-OLAH, catatan "cocok untuk ...") ditulis khusus untuk bahan yang SAAT ITU dipakai, dan tidak ikut berubah kalau Anda hanya mengganti kata di placeholder-nya:

- **Telur** tidak punya langkah marinasi sama sekali (lihat `ambil_marinasi()`), tapi kalau Anda cuma mengganti nama di `"Lumuri $Protein dengan jeruk nipis..."` jadi `"Lumuri Telur dengan jeruk nipis..."`, langkah itu tetap ada dan salah — telur semestinya **tanpa** langkah ini.
- **Daging sapi** marinasinya nanas, bukan jeruk nipis — mengganti nama saja di kalimat yang dibuat untuk ayam akan menyuruh melumuri daging sapi dengan jeruk nipis, padahal seharusnya nanas.
- **Sayur** juga begitu: langkah PRA-OLAH daun kelor ("pakai daun muda saja, maksimal 3 menit") beda total dari PRA-OLAH terong ("rendam air 10 menit") — mengganti nama bahannya saja tanpa mengganti instruksinya menghasilkan langkah yang salah.

Jadi aturannya sederhana: **begitu orang tua memilih pengganti (bukan sekadar melihat opsi), panggil `hitung_ulang_panduan_masak()`** sebelum menampilkan langkah untuk bahan itu — jangan pernah mensimulasikannya sendiri di app lewat ganti teks. Fungsi ini menghitung ulang SEMUA yang bergantung bahan (marinasi, pra-olah, cara masak, bumbu, nama resep), bukan cuma namanya.

Panggil dengan: sesi asal, slot yang diganti, dan `kode`/`gram_mentah`/`gram_matang` dari entri `pengganti` yang dipilih. Baliknya adalah `panduan_masak` baru yang lengkap (nama masakan + langkah, dengan placeholder yang sama seperti di atas, sudah benar untuk bahan itu) — lihat [bagian "Pratinjau resep bila orang tua memilih pengganti" di ALUR_SISTEM.md](ALUR_SISTEM.md#pratinjau-resep-bila-orang-tua-memilih-pengganti-hitung_ulang_panduan_masak) untuk detail dan jaring pengamannya (alergi & kategori diperiksa ulang di situ).
