# Penjelasan Field AI Engine Response — Format Baru vs Lama

> **Tujuan**: Menjelaskan perubahan field response AI Engine dan pekerjaan backend yang masih diperlukan, dengan referensi ke [ALUR_SISTEM.md](../AI_Engine/ALUR_SISTEM.md).
>
> **Status 28 Oktober 2026**: Pembaruan dokumentasi saja. [seed/output.json](../../seed/output.json) dan [seed/new_output.json](../../seed/new_output.json) adalah snapshot historis; `new_output.json` masih memuat nama anak dan slot selingan generik sehingga bukan fixture sukses kontrak terbaru. Acuan aktif adalah [spesifikasi endpoint AI](../new_generate_menu_mechanism/endpoint_AI%20Engine_implementation_plan.md), [pemetaan status](../new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md), dan [rangkuman refactor](../new_generate_menu_mechanism/refactor_child_blocked.md). Contoh historis tidak membuktikan implementasi runtime telah selesai.

## 0. Perubahan identitas anak dan selingan

- `anak[].id` wajib, tidak kosong/whitespace, dan unik. Go mengirim UUID database; `CH001`/`CH002` hanya ID contoh. Nama bukan fallback identitas.
- Profil generate maupun recalculate tidak mengirim `nama`. Bila payload lama masih memuat field tersebut, engine mengabaikannya; `resep_dokter` dan `kondisi` lama tetap ditolak.
- `catatan_dokter` root generate adalah map dengan key yang sama persis dengan `anak[].id`, misalnya `catatan_dokter["CH002"]`; gunakan `{}` bila kosong. Pada item recalculate field dokter merupakan objek atau `null`, bukan map keluarga.
- Output memakai `anak[].id` dan `pertumbuhan.id`; root error `pertumbuhan` berkunci ID dan warning kecukupan diawali ID. Nama tampilan anak diambil backend/frontend dari profil database. Nama dokter, bahan, bumbu, dan resep tetap digunakan.
- Selingan mempunyai `id=s1/s2`; bahan utamanya memakai `slot=s1a-0/s1b-0/s2a-0`, tanpa field ID bahan baru. Pengganti memakai `id=s1a-1/s1a-2/...` dan tetap milik komponen asal. Identitas ini berlaku dalam satu anak-hari/resep, bukan global.
- Key waktu makan tetap `selingan_1/selingan_2`; jangan mengubah slot komponen menjadi `selingan` atau enum waktu makan. Bahan utama berbeda merupakan komponen simultan, bukan alternatif satu sama lain.
- Respons generate sukses hanya memiliki `meta` dan `hari`; tidak mewajibkan `error: null`. Anak terhalang tidak muncul pada `hari[].anak` dan dijelaskan lewat dua daftar terhalang per hari atau root error `422`.

### Daftar Isi

| Bagian | Isi |
| :--- | :--- |
| [§1–§8](#bagian-a-field-baru-yang-ditambahkan) | **Field baru** yang ditambahkan di format AI Engine baru |
| [§9](#bagian-b-field-yang-dihapus) | Field lama `kondisi_kesehatan` dan penghapusan identitas nama anak |
| [§10](#bagian-c-inventarisasi-mismatch-struct-go) | Inventarisasi mismatch dengan struct Go saat ini |
| [§11](#bagian-d-rekomendasi-implementasi) | Rekomendasi prioritas implementasi |

---

# Bagian A: Field Baru yang Ditambahkan

> Bagian A menjelaskan makna domain dan sebagian contoh historis. Sejumlah field sudah tersedia di DTO saat review, sementara kelengkapan dan persistensinya masih berbeda; lihat inventaris §10. Field tak dikenal diabaikan oleh `encoding/json`, tetapi informasi yang belum dimodelkan akan hilang.

---

## 1. Field `kecukupan` — Laporan Kecukupan Gizi Harian

### Struktur di `new_output.json`:

```json
"kecukupan": {
  "energi": {
    "kebutuhan": 683.34,
    "dari_sesi_utama": 641.24,
    "dari_selingan": 133.52,
    "total": 774.76,
    "persen": 113.38
  },
  "protein": {
    "kebutuhan": 15.0,
    "dari_sesi_utama": 14.94,
    "dari_selingan": 4.61,
    "total": 19.55,
    "persen": 130.33
  },
  "status": "cukup"
}
```

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 2.5b Laporan kecukupan](../AI_Engine/ALUR_SISTEM.md)

> "Kapasitas lambung membatasi porsi, jadi menu bisa sah menurut semua aturan tapi tetap tidak memenuhi kebutuhan. Tiap anak per hari diberi blok `kecukupan` (energi dan protein dari sesi utama + selingan terhadap kebutuhan) dengan `status` dan `pesan`."

**Masalah yang Diselesaikan**:

- Menu bisa **100% valid** (tidak melanggar alergi, variasi, dll) tapi **tidak mencukupi gizi** karena kapasitas lambung anak terbatas
- Selingan tidak dihitung sebagai target kalori harian (dianggap tambahan) — field ini memisahkan kontribusi sesi utama vs selingan

**Contoh Kasus Real**:

Anak usia 6 bulan dengan kapasitas lambung kecil:

- Kebutuhan energi: 683 kkal/hari
- Dari sesi utama: 641 kkal (93.8%) ← **porsi dipotong kapasitas lambung**
- Dari selingan: 133 kkal (bonus)
- Total: 774 kkal (113%) ← **terlihat cukup karena selingan**

Tanpa field `kecukupan`, backend/app tidak tahu apakah menu "kurang gizi" atau "cukup dengan bantuan selingan".

**Kegunaan di Backend**:

1. **Notifikasi orang tua**: "Menu hari ini hanya memenuhi 93% kebutuhan energi dari sesi utama. Pastikan selingan dikonsumsi."
2. **Filter menu**: backend bisa menandai hari dengan `status: "kurang"` untuk review dokter
3. **Rekomendasi susu tambahan**: `feedback_susu.py` sudah menghitung ini, tapi field ini memberikan **prediksi di muka** sebelum anak makan

---

## 2. Field `catatan_dokter` — Echo Resep Dokter yang Sedang Berlaku

### Struktur output dokter (contoh field penting):

```json
{
  "catatan_dokter": {
    "nama_dokter": "Contoh dokter",
    "nomor_str": "9876543210",
    "durasi": { "mulai": "2026-10-01", "selesai": "2026-12-31" },
    "aktif_hari_ini": true,
    "tujuan": "Kejar tumbuh",
    "tekstur": "sesuai umur",
    "target_harian": { "energi": 1200, "protein": 35, "lemak": 40, "karbo": 150 },
    "batas_gula_g_per_hari": "sesuai usia",
    "batas_garam_g_per_hari": 2.0,
    "pantangan_bahan": ["udang"],
    "bumbu_dihindari": [],
    "cara_masak_dihindari": ["Goreng"],
    "prioritas_bahan": [],
    "prioritas_cara_masak": [],
    "jadwal_evaluasi": "2026-11-01",
    "target_evaluasi": "Kejar tumbuh",
    "catatan": []
  }
}
```

Objek output ini berbeda dari request dokter. Pada request generate, objek dokter berada di map berkunci ID anak; target input memakai `energi_kkal/protein_g/lemak_g/karbo_g` yang wajib angka positif pada HTTP. Pada recalculate, satu item membawa objek dokter atau `null` di luar profil anak. Dukungan `"AKG"` pada input CLI tidak mengubah schema HTTP tersebut.

### Mengapa Diperlukan?

**Referensi**:

- [ALUR_SISTEM.md § 2.3 Hitung Kebutuhan Gizi](../AI_Engine/ALUR_SISTEM.md)
- [ALUR_SISTEM.md § 2.4 Loop Penyusunan Menu — Catatan dokter](../AI_Engine/ALUR_SISTEM.md)

> "Bila anak punya catatan dokter, dibuat **varian kedua** untuk hari dalam durasi program (`catatan_dokter.terapkan_target()`): angka target dokter, ditambah saringan natrium bila garam dibatasi khusus dan saringan serat bila tujuannya kejar tumbuh."

> "Bila hari itu dalam durasi, target & bahan memakai varian dokter dan `rencana_prioritas()` menentukan bahan/cara prioritas yang dijadwalkan hari ini."

**Masalah yang Diselesaikan**:

- Backend/app perlu tahu **apakah menu hari ini mengikuti resep dokter** atau AKG standar
- Orang tua perlu melihat **apa yang dokter minta** langsung di app (tidak perlu buka file input terpisah)
- Audit trail: menu tersimpan dengan konteks "hari ini pakai target dokter 700 kkal, bukan AKG 683 kkal"

**Contoh Kasus Real**:

Anak dengan gizi buruk punya catatan dokter durasi 14 hari:

- Hari dalam durasi aktif: menu menggunakan target dokter dan output mencatat penerapan hari itu.
- Di luar durasi: anak yang status awalnya `need_catatan_dokter`/`refer_urgent` tidak mendapat menu; ID masuk daftar terhalang sesuai alasan. Anak yang boleh memakai menu standar mengikuti aturan engine untuk tanggal tersebut. Jangan menyimpulkan `null` atau kembali ke AKG berlaku untuk semua anak.

**Kegunaan di Backend**:

1. **Tampilan di app**: "Menu hari ini mengikuti resep dokter (berlaku hingga 15 Mei 2024)"
2. **Validasi konsistensi**: jika input `catatan_dokter.json` berubah, backend bisa detect menu lama yang pakai resep berbeda
3. **Laporan dokter**: backend bisa generate "Anak sudah mengikuti resep Anda selama X hari dengan kepatuhan Y%"

---

## 3. Field `protein_hari` — Audit Rotasi Protein Harian

### Struktur di `new_output.json`:

```json
"protein_hari": {
  "per_sesi": {
    "sarapan": "Telur ayam ras",
    "siang": "Hati ayam",
    "malam": "Ikan lele"
  },
  "pendamping_hati": "Daging ayam tanpa kulit",
  "catatan": [
    "Hati memerlukan pendamping protein (Daging ayam tanpa kulit 14g) karena porsi hati dibatasi retinol",
    "Jeda ulang 2 hari untuk semua protein terpenuhi"
  ]
}
```

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 2.4b Pilih protein](../AI_Engine/ALUR_SISTEM.md)

> "Sarapan, siang, dan malam masing-masing memakai protein **yang berbeda**."
>
> "**Tidak boleh terulang sebelum hari ke-3**: bahan yang dipakai hari d baru boleh lagi di hari d+2 (`JEDA_ULANG_PROTEIN_HARI = 2`)"
>
> "**Hari berhati.** Di hari yang memakai hati, **daging ayam ikut ditambahkan di sesi hati yang sama** (`protein_tambahan`) dan tidak dipakai di sesi lain pada hari itu. Porsi hati dibatasi agar retinolnya ≤ **50% UL harian**."

**Masalah yang Diselesaikan**:

- Aturan protein **sangat kompleks**: 3 protein berbeda per hari, jeda ulang 2 hari, hati + pendamping ayam, batas mingguan
- Tanpa field ini, backend/app harus **parsing ulang** semua `bahan[]` di 3 sesi untuk tahu "hari ini pakai protein apa saja?"
- Field `catatan[]` menjelaskan **kenapa** protein dipilih begitu (misal: "jeda ulang dilonggarkan karena anak alergi telur/ikan, kolam protein hanya 5 bahan")

**Contoh Kasus Real**:

Hari ini memakai hati:

```json
"per_sesi": {
  "sarapan": "Telur ayam ras",
  "siang": "Hati ayam",
  "malam": "Ikan lele"
},
"pendamping_hati": "Daging ayam tanpa kulit"
```

- App bisa tampilkan **ringkasan harian**: "Protein hari ini: Telur, Hati+Ayam, Ikan"
- Orang tua bisa cek **variasi mingguan**: "Anak sudah makan ikan 3x minggu ini, besok akan diganti"

**Kegunaan di Backend**:

1. **Validasi input**: jika orang tua pilih pengganti protein, backend cek apakah melanggar jeda ulang
2. **Dashboard nutrisi**: grafik "Protein yang paling sering dimakan minggu ini"
3. **Notifikasi**: "Hari ini menu pakai hati — pastikan tidak disimpan/dipanaskan ulang" (keamanan)

---

## 4. Field `bahan[]` — Detail Gizi & Harga per Bahan

### Struktur LAMA vs BARU:

```json
// LAMA (hanya identitas + gram)
{
  "slot": "karbo",
  "kode": "B001",
  "gram_mentah": 25,
  "gram_matang": 50,
  "satuan": "3 sdm (50g)",
  "pengganti": []
}

// BARU (+ nama + gizi + harga)
{
  "slot": "karbo",
  "kode": "AR001",
  "nama": "Beras giling, mentah",
  "gram_mentah": 8.4,
  "gram_matang": 25.2,
  "satuan": "0.75 sdm (8g)",
  "energi": 30.0,
  "protein": 0.7,
  "lemak": 0.1,
  "karbo": 6.5,
  "harga": "murah",
  "pengganti": []
}
```

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 2.1 Muat data](../AI_Engine/ALUR_SISTEM.md)

> "Memuat database bahan (`muat_bahan()` — 87 bahan)."

Setiap bahan di `data/bahan_kategori.tsv` punya:

- **Nama** (identitas manusia, bukan kode `B001`)
- **Gizi per 100g**: energi, protein, lemak, karbo (dasar perhitungan porsi)
- **Harga**: kategorisasi ketersediaan (`KETERSEDIAAN = 0` = umum/murah, lainnya = mahal/langka)

**Masalah yang Diselesaikan**:

1. **Nama bahan**: Format lama hanya kirim `kode`, app harus punya **database duplikat** lokal untuk mapping `B001 → "Beras putih"`. Kalau AI Engine update database bahan, app harus update juga.
2. **Gizi per bahan**: App ingin tampilkan "Beras putih (91 kkal, 2g protein)" — format lama harus hitung sendiri dari `gram_matang × gizi_per_100g`.
3. **Harga**: App ingin filter "Tampilkan menu dengan bahan murah saja" atau badge "💰 Bahan premium".

**Kegunaan di Backend**:

1. **Sinkronisasi data**: backend tidak perlu maintain tabel `bahan` terpisah yang harus selalu sync dengan AI Engine
2. **Analytics**: "Bahan paling sering dipakai bulan ini" (group by `nama`, bukan `kode`)
3. **Filter preferensi**: orang tua bisa set "Hindari bahan mahal" → backend filter menu sebelum ditampilkan

---

## 5. Field `pengganti[]` — Detail Substitusi Bahan

### Struktur LAMA vs BARU:

```json
// LAMA (hanya gizi makro + jarak kategori)
{
  "kode": "B002",
  "satuan": "4 sdm (60g)",
  "energi": 91.2,
  "protein": 1.8,
  "lemak": 0.2,
  "karbo": 20.1,
  "jarak": "beda_kategori"
}

// BARU (+ nama + kategori + gram + makro_dijaga + catatan)
{
  "kode": "BR030",
  "nama": "Ubi jalar merah, segar",
  "kategori": "Umbi",
  "gram_mentah": 18.3,
  "gram_matang": 20.1,
  "satuan": "0.5 potong (18g)",
  "energi": 27.6,
  "protein": 0.3,
  "lemak": 0.1,
  "karbo": 6.5,
  "makro_dijaga": "karbo",
  "persen_makro_dijaga": 100,
  "jarak": 1.4,
  "catatan": ["gizi mikro berbeda dari bahan asal"]
}
```

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 2.4 Bahan pengganti](../AI_Engine/ALUR_SISTEM.md)

> "**Lintas kategori untuk sesi utama**: karbo bisa diganti Serealia atau Umbi (nasi → singkong/ubi), protein lintas ikan/daging/unggas/tahu-tempe."
>
> "**Berat dihitung ulang** agar pengganti menyumbang makro utama peran itu sebanyak bahan asal: karbo→karbo, protein→protein, lemak→lemak."
>
> "Field `catatan` per pengganti memperingatkan bila gizi mikronya berbeda (lintas kategori), bila porsi dibatasi kapasitas lambung, atau bila hanya memenuhi <95% makro bahan asal."

**Masalah yang Diselesaikan**:

1. **Transparansi substitusi**: Format lama tidak jelas "makro mana yang dijaga?" — user harus tebak dari `jarak: "beda_kategori"`.
2. **Kesetaraan makro**: `persen_makro_dijaga: 100` artinya pengganti memberikan **100% makro** yang dikejar.
3. **Peringatan lintas kategori**: Singkong mengganti beras **aman untuk karbo**, tapi **zat besi/protein jauh lebih rendah** — field `catatan` memperingatkan ini.

**Kegunaan di Backend**:

1. **Validasi pilihan orang tua**: backend bisa tolak pengganti dengan `persen_makro_dijaga < 90%` (terlalu jauh)
2. **Hitung ulang panduan masak**: ketika orang tua pilih pengganti, backend call `hitung_ulang_panduan_masak()` dengan `gram_mentah` dari field ini
3. **Analytics**: "Pengganti paling sering dipilih: Ubi jalar (substitusi nasi)"

---

## 6. Field `panduan_masak.cara_masak` — Map Slot ke Metode Masak

### Struktur di `new_output.json`:

```json
"cara_masak": {
  "karbo": "Kukus",
  "protein": "Kukus",
  "sayur": "Rebus"
}
```

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 4 Matriks Cara Masak](../AI_Engine/ALUR_SISTEM.md)

> "Urutan kepentingan: 1. **Usia anak** (keras) — Tumis dan Goreng minimum 12 bulan. 2. **Batas goreng** — maksimal 2x/minggu per anak. 3. **Pasangan (bahan, cara) belum pernah dipakai**."

**Masalah yang Diselesaikan**:

- Format lama hanya punya `jenis_masakan: "Bubur ayam kukus"` (string bebas) — app tidak tahu "bahan mana yang dikukus, mana yang direbus?"
- Field `langkah` memakai **placeholder** `$Karbo`, `$Protein`, `$Sayur` — app perlu tahu cara masak per slot untuk validasi

**Kegunaan di Backend**:

1. **Validasi usia**: backend cek apakah `cara_masak` sesuai usia anak (kukus/rebus untuk <12 bulan, boleh goreng untuk ≥12 bulan)
2. **Tracking batas goreng**: backend hitung berapa kali `cara_masak` mengandung `"Goreng"` dalam seminggu (maks 2x)
3. **Hitung ulang panduan masak**: ketika orang tua pilih pengganti, backend tahu cara masak yang harus dipakai

---

## 7. Field `bumbu[].gram` — Takaran Bumbu yang Presisi

### Struktur LAMA vs BARU:

```json
// LAMA
{ "nama": "Bawang putih", "satuan": "0.5 siung" }

// BARU
{ "nama": "Bawang putih", "satuan": "0.17 g (acuan: 0.5 siung per 100 g bahan)", "gram": 0.17 }
```

> **Catatan**: `gram` opsional — bisa absen (tidak semua bumbu punya gram pasti).

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 4 Takaran bumbu](../AI_Engine/ALUR_SISTEM.md)

> "`bumbu_takaran.tsv` menyimpan gram per 100 g bahan, lalu diskalakan ke berat bahan sesi itu."

**Masalah yang Diselesaikan**:

- Format lama hanya `"0.5 siung"` (satuan rumah tangga) — tidak ada nilai numerik untuk backend hitung total natrium/kalori dari bumbu
- Batas garam/gula per sesi memerlukan **akumulasi gram bumbu** untuk validasi

**Kegunaan di Backend**:

1. **Validasi keamanan**: backend tolak menu dengan garam >0g untuk anak <12 bulan
2. **Kalkulasi natrium**: total natrium = natrium bahan + natrium bumbu
3. **Rekomendasi**: "Anda bisa menambah garam hingga 0.04g lagi" (user guidance)

---

## 8. Field `selingan[]` — Metadata Resep Selingan

### Struktur LAMA vs BARU:

**LAMA** (dari `output.json`):

```json
{
  "tipe": "",
  "bahan": [
    { "slot": "", "kode": "", "gram_mentah": "", "gram_matang": "", "satuan": "", "pengganti": [] }
  ],
  "makro": { "energi": 0, "protein": 0, "lemak": 0, "karbo": 0 },
  "resep": { "nama": "", "langkah": [] },
  "fokus_mikro": [],
  "pesan": []
}
```

**Kontrak terbaru** (ilustrasi metadata dari snapshot, identitas diselaraskan dengan kontrak aktif; bukan klaim output engine yang dihasilkan ulang):

```json
{
  "id": "s1",
  "tipe": "resep_buah",
  "resep_id": "S6A04",              // ← BARU: link ke tabel resep
  "kelompok_umur_resep": "6-8",     // ← BARU
  "tekstur": "Lumat lembut",        // ← BARU
  "bahan": [
    {
      "slot": "s1a-0",
      "kode": "BR200",
      "nama": "Ubi jalar ungu, segar",
      "label": "Ubi ungu",          // ← BARU: nama pendek untuk UI
      "peran": "umbi",              // ← BARU: peran dalam resep
      "gram_mentah": 12.5,
      "gram_matang": 13.8,
      "energi": 15.4,               // ← BARU: gizi per bahan selingan
      "protein": 0.2,
      "lemak": 0.1,
      "karbo": 3.5,
      "harga": "murah",             // ← BARU
      "pengganti": []
    }
  ],
  "total_gram_matang": 20.0,        // ← BARU: porsi setelah diskalakan
  "skala_resep": 0.42,              // ← BARU: resep asli × 0.42
  "makro": { "energi": 23.3, "protein": 0.3, "lemak": 0.1, "karbo": 5.6 },
  "resep": {                        // ← SAMA: tetap object {nama, langkah[]}
    "nama": "Bubur Ubi Ungu Pisang",
    "langkah": [
      "Persiapan: Ubi dapat dikukus sebelumnya.",
      "Ubi ungu (0.5 potong (12g)): haluskan.",
      "Pisang (0.25 buah (6g)): haluskan.",
      "Satukan semua bahan. Tekstur akhir: Lumat lembut."
    ]
  },
  "fokus_mikro": ["vit_c", "serat"],
  "catatan": ["Porsi disesuaikan ke 20 g matang (50% kapasitas lambung)."],  // ← BARU
  "pesan": []
}
```

### Field Baru di Selingan

| Field Baru | Keterangan |
| :--- | :--- |
| `id` | Identitas selingan `s1`/`s2` dalam satu anak-hari |
| `bahan[].slot` | Identitas komponen seperti `s1a-0`; semua komponen utama dipakai bersamaan |
| `pengganti[].id` | Identitas alternatif seperti `s1a-1`, terikat komponen `s1a-0` |
| `resep_id` | Identitas sumber resep AI; berbeda dari UUID resep database, tanpa jaminan gallery/foto/video |
| `kelompok_umur_resep` | Validasi usia: jangan tampilkan resep 24-60 bln ke bayi 6 bln |
| `tekstur` | Teks tekstur akhir olahan |
| `total_gram_matang` | Porsi akhir setelah diskalakan |
| `skala_resep` | Faktor skala (mis. 0.42 = resep dipotong ke 42%) |
| `catatan[]` | Penjelasan fallback (mis. "resep kelompok umur lebih muda dipinjam") |
| `bahan[].label` | Nama pendek untuk UI |
| `bahan[].peran` | Peran dalam resep (umbi/buah/biji/lemak) |
| `bahan[].energi/protein/lemak/karbo/harga` | Gizi & harga per bahan selingan |
| `pengganti[]` | Bahan pengganti per bahan selingan (lengkap dengan `makro_dijaga`) |

### Mengapa Diperlukan?

**Referensi**: [ALUR_SISTEM.md § 3 Aturan Selingan](../AI_Engine/ALUR_SISTEM.md)

> "Selingan memilih **satu resep utuh** dari `data/makanan/selingan_resep.tsv` (25 resep), bukan menyusun dari bahan lepas."
>
> "**Kelompok umur resep tidak boleh melebihi umur anak.** Resep kelompok umur lebih muda boleh dipinjam, hanya bila kelompok umur anak sendiri sudah terpakai dalam 3 hari terakhir. Alasannya dicatat di field `catatan`."
>
> "**Total porsi matang diskalakan ke 50% kapasitas lambung**."

**Kegunaan di Backend**:

1. **Gallery resep**: backend fetch foto/video dari tabel `resep_selingan` berdasarkan `resep_id`
2. **Validasi usia**: cek `kelompok_umur_resep` sesuai anak
3. **Edukasi orang tua**: tampilkan `catatan` jika ada peminjaman kelompok umur (transparansi sistem)

---

# Bagian B: Field yang Dihapus

> [!IMPORTANT]
> Snapshot historis menghapus `kondisi_kesehatan`. Kontrak terbaru juga tidak memakai `nama` anak pada input/output, mengganti `pertumbuhan.nama` dengan `pertumbuhan.id`, dan menghapus fallback identitas nama. Ini tidak menghapus nama dokter, bahan, bumbu, resep, ataupun nama tampilan lokal.

---

## 9. Field `kondisi_kesehatan` — **DIHAPUS TOTAL**

### Di `output.json` (template lama, baris 36–54):

```json
"kondisi_kesehatan": {
  "rujuk_darurat": "",
  "rujuk_konsultasi": "",
  "pesan_rujuk": [],
  "penyesuaian": {
    "target_faktor": {},
    "batas_serat_per_100g": "",
    "serat_minimum_per_100g": "",
    "lemak_faktor_global": "",
    "kapasitas_lambung_faktor": "",
    "tekstur_override": "",
    "prefer_hangat": "",
    "prefer_dingin": "",
    "tambah_sesi": ""
  },
  "aturan_per_slot": {},
  "catatan_orang_tua": [],
  "kondisi_aktif": []
}
```

### Di `new_output.json`:

❌ **TIDAK ADA SAMA SEKALI** (grep `kondisi_kesehatan` = 0 hasil)

### Mengapa Dihapus?

**Referensi**: [ALUR_SISTEM.md § 7 Gerbang Keamanan](../AI_Engine/ALUR_SISTEM.md)

> "**Kondisi kesehatan yang dilaporkan orang tua (diare, demam, dll.) tidak lagi memicu penyesuaian menu otomatis apa pun** (keputusan pemilik proyek) — satu-satunya jalur penyesuaian menu karena kondisi anak adalah dokter yang menulis `input/catatan_dokter.json`."

**Artinya**: Field gejala `kondisi` juga tidak diterima pada profil input AI terbaru. Penyesuaian klinis diteruskan melalui objek catatan dokter yang terpisah, bukan dengan mengirim gejala lama dan mengharapkan penyesuaian otomatis.

### Dampak ke Struct Go:

- Struct `FoodEngineKondisiKesehatan` akan **selalu kosong/null** di format baru
- **Aksi**: Hapus atau arsipkan dari struct Go di [menu_dto.go](../../internal/models/menu/menu_dto.go)

---

# Bagian C: Inventarisasi Mismatch (Struct Go)

## 10. Status saat review dan kontrak yang dituju

Status berikut berasal dari pembacaan kode lokal pada 28 Oktober 2026, bukan bukti pengujian runtime. Rencana di bagian ini belum mengubah kode backend.

| Bagian | Kondisi saat review | Target perbaikan |
| :--- | :--- | :--- |
| Envelope `hari` dan root `meta` | DTO sudah memakai slice dan metadata root | Pertahankan format array; validasi tujuh hari unik dan tanggal sesuai request |
| Profil AI | `Nama` masih diserialisasi; field legacy `ResepDokter`/`Kondisi` masih tersedia | Profil hanya mengirim ID dan data yang diperbolehkan; nama lokal tidak diserialisasi |
| Map dokter | Builder masih memakai `catatanMap[c.Nama]` | Gunakan `catatanMap[c.ID]` persis seperti `anak[].id` |
| Pertumbuhan | DTO masih memuat `nama` dan belum memuat `id` | Tambahkan `pertumbuhan.id`, periksa kecocokan dengan pemilik menu |
| Catatan harian | Warning dan `anak_perlu_catatan_dokter` tersedia, `anak_dirujuk` belum tersedia | Tambahkan `anak_dirujuk: [{id,pesan[]}]`; proses kedua daftar per tanggal dan root error `422` |
| Identitas selingan | DTO belum memuat ID selingan/pengganti; `label`/`peran` belum ditangkap | Pertahankan `s1/s2`, slot komponen, ID alternatif, dan metadata sesuai domainnya |
| Makro, nama bahan, cara masak, gram bumbu | Sejumlah field sudah tersedia di DTO | Audit persistensi dan konsistensi; jangan menganggap seluruhnya belum dimodelkan atau sudah tersimpan |
| `kecukupan` dan output dokter | Belum ada pada DTO anak | Tangkap hasil harian dan snapshot konteks dokter melalui DTO output tersendiri |
| `meta.sumber_bahan` | Belum ada di DTO metadata harian | Pertahankan bila diperlukan untuk penelusuran hasil |
| Gram bahan/pengganti | DTO dan kolom migration `000010` tersedia; insert generate belum menulis gram | Simpan gram yang valid pada kedua jalur insert; jangan derive dari satuan tampilan |
| Identitas fixture | `CH001`/`CH002` bukan UUID produksi | Buat pasangan request/response test konsisten; jangan fallback dari nama agar seed lama lolos |

`nama` pada bahan/bumbu/resep tidak ikut dihapus. Nama tampilan anak tetap dikelola di database dan digunakan API publik/notifikasi sesuai kebutuhan; AI tidak menjadi sumber nama tersebut.

## 10.1. Snapshot lama bukan fixture sukses kontrak sekarang

[new_output.json](../../seed/new_output.json) masih memuat nama anak, `pertumbuhan.nama`, dan slot generik `selingan`. Angkanya tetap berguna untuk audit historis, termasuk selisih antara makro sesi dan total bahan, tetapi bukan bukti identitas baru sudah dipenuhi.

- Hasilkan ulang fixture melalui engine dari request yang diketahui; jangan mengganti identitas/angka secara manual lalu menyebutnya output aktual engine.
- ID contoh AI boleh berupa `CH002`; integrasi Go mengirim UUID database dan wajib menerima ID yang sama. Keduanya bukan alasan untuk menambahkan resolver nama.
- File `seed/all_new_child.json` sudah tanpa nama anak dan `seed/catatan_dokter.json` berkunci `CH002`; `seed/all_child.json` lokal masih legacy. Pembaruan ini hanya dokumentasi dan tidak mengubah file JSON tersebut.
- Nama pada warning kecukupan di snapshot lama bukan kontrak terbaru: warning sekarang diawali ID, sedangkan root error `pertumbuhan` juga berkunci ID.

# Bagian D: Rekomendasi Implementasi

## 11. Prioritas dan batas pekerjaan

Rincian prioritas dan kebijakan transaksi/storage mengikuti [refactor_child_blocked.md](../new_generate_menu_mechanism/refactor_child_blocked.md). Tidak ada perubahan kode, migration, seed, atau deployment melalui pembaruan dokumen ini.

### 11.1. P0 — Identitas, parsing, dan validasi sebelum simpan

1. Hapus serialisasi nama anak dari DTO profil generate/recalculate; simpan nama hanya sebagai metadata lokal bila diperlukan.
2. Bentuk map dokter dengan ID anak; periksa ID wajib, nonempty/whitespace, unik, dan UUID valid pada integrasi database Go. Key map harus sama persis dengan ID yang benar-benar dikirim.
3. Tangkap `pertumbuhan.id`, dua daftar terhalang, ID selingan dan alternatif. Cocokkan semua ID anak terhadap himpunan request milik pengguna, bukan hanya berhasil `uuid.Parse`.
4. Parse error root `422` sebelum mewajibkan `hari`; bedakan validasi schema (`detail`), domain (`error`), dan semua anak terhalang.
5. Validasi tujuh tanggal dan key lima waktu makan; jumlah slot lima saja tidak cukup. Anak harian boleh lebih sedikit dari `meta.jumlah_anak` bila dua daftar terhalang menjelaskan sisanya.
6. Untuk setiap anak/tanggal, wajib tepat satu kategori: menu, perlu catatan dokter, atau dirujuk. Tolak ID asing/duplikat, overlap, menu kosong tanpa alasan, dan anak hilang tanpa penjelasan.

#### 11.1.1. Pemetaan ID tidak memakai fallback nama

```go
// Pseudocode target; bukan perubahan kode yang sudah diterapkan.
expectedIDs := make(map[string]uuid.UUID, len(children))
for _, child := range children {
    id, err := uuid.Parse(child.ID)
    if err != nil || id == uuid.Nil {
        return fmt.Errorf("invalid production child id %q", child.ID)
    }
    if _, exists := expectedIDs[child.ID]; exists {
        return fmt.Errorf("duplicate child id %q", child.ID)
    }
    expectedIDs[child.ID] = id
}

// Saat membaca anak, pertumbuhan, dan daftar terhalang:
childID, ok := expectedIDs[engineChildID]
if !ok {
    return fmt.Errorf("AI returned an unknown child id %q", engineChildID)
}
_ = childID // dipakai untuk persistensi setelah semua validasi selesai
```

Nama yang sama pada dua profil tidak menyebabkan konflik map dokter; perubahan nama tampilan tidak mengubah relasi medis. Nama bukan kunci matching ataupun cara memperbaiki ID output yang tidak dikenal.

#### 11.1.2. Bentuk catatan harian yang dituju

```go
// Pseudocode DTO target.
type FoodEngineAnakDirujuk struct {
    ID    string   `json:"id"`
    Pesan []string `json:"pesan"`
}

type FoodEngineCatatan struct {
    Peringatan             []string                `json:"peringatan"`
    PeringatanKecukupan     []string                `json:"peringatan_kecukupan"`
    AnakPerluCatatanDokter  []string                `json:"anak_perlu_catatan_dokter"`
    AnakDirujuk             []FoodEngineAnakDirujuk `json:"anak_dirujuk"`
}
```

### 11.2. P0/P1 — Anak terhalang, hasil sebagian, dan notifikasi

- HTTP `200` dapat menghasilkan menu sebagian anak. Anak terhalang **tidak muncul** di `hari[].anak`; baca `anak_perlu_catatan_dokter` dan `anak_dirujuk` setiap hari.
- `need_catatan_dokter` tanpa catatan masuk daftar ID yang perlu dokter. `refer_urgent` tanpa catatan masuk daftar rujukan beserta pesan; jangan disamakan dengan satu alasan generik.
- Dengan catatan dokter aktif, kedua status awal tersebut dapat menghasilkan menu dengan aksi efektif `plan_with_note`. Label antropometri kurang tidak membatalkan menu dokter.
- Pada hari di luar durasi catatan, anak yang mensyaratkan dokter tidak mendapat menu dan kembali tercatat sesuai alasan awal. Jangan otomatis menyusun AKG untuk anak tersebut.
- Semua anak terhalang pada gerbang awal menghasilkan HTTP AI `422` tanpa `hari`; bila hari tertentu kosong setelah gerbang awal, `anak: []` tetap diperbolehkan dengan catatan lengkap.
- Simpan menu sah anak lain; jangan menyimpan menu kosong buatan. Pertahankan riwayat lama, tetapi tentukan penandaan agar menu lama tidak dianggap rekomendasi baru yang lolos.
- Kembalikan ringkasan hasil per anak/tanggal; `created` dan pesan sukses penuh saja tidak cukup. Bedakan partial klinis dari gagal simpan sebagian.
- Resolve nama tampilan dari indeks profil database untuk UI/notifikasi, termasuk saat ID hanya hadir pada daftar terhalang. Deduplicate berdasarkan ID/alasan/periode, bukan nama.
- Jangan retry blokir klinis/schema `422` atau pemeriksaan akhir yang deterministik tanpa perubahan input. Bedakan error typed dari koneksi/timeout dan jangan mengembalikan raw body upstream.

### 11.3. P0/P1 — Komponen selingan dan data pengganti

- Pertahankan `selingan_1.id=s1` dan `selingan_2.id=s2`; bahan utama memakai slot unik seperti `s1a-0`, `s1b-0`, `s2a-0`.
- Alternatif `s1a-1` terikat bahan dengan slot `s1a-0`; ID alternatif bukan slot komponen utama atau UUID resep.
- Identitas cukup unik pada satu anak-hari/resep. Jangan memakai `s1` atau `s1a-0` sebagai key global lintas keluarga/tanggal.
- Dengan slot komponen baru, kelompok `recipe_id + slot` dapat membedakan bahan simultan; jangan menciptakan `component_id` baru hanya untuk mengganti identitas yang sudah diberikan engine.
- Audit deduplikasi berdasarkan kode bahan per resep dan constraint unik `(recipe_id, ingredient_id)`; keduanya berpotensi menghilangkan bahan/alternatif sah pada komponen berbeda. Perubahan schema hanya setelah kebutuhan dibuktikan.
- Simpan gram bahan utama dan alternatif dari output valid; jangan mengisi data lama dengan `0` atau derive dari string satuan yang dibulatkan.
- Snapshot lama memuat 12 alternatif selingan dengan gram nol. Tindak lanjuti engine dan jangan menawarkannya sebagai pilihan aktif; jangan mengubah nol menjadi gram positif buatan.
- Jalur recalculate tetap `POST /api/v1/menu/recalculate-recipe`, batch `resep` 1–5 item dan hasil `hasil`. Schema saat review hanya menerima slot utama `karbo/protein/protein_tambahan/sayur/lemak`; identitas `s1a-0` yang baru tidak otomatis membuat substitusi selingan didukung.
- Pertahankan atomicity/ownership [Endpoint 34](../../endpoint_34_implementation_plan.md). Jangan mengirim slot selingan ke recalculate tanpa kontrak AI yang mendukungnya.

### 11.4. P0/P1 — Nutrisi, snapshot, dan data yang dibaca ulang

- Target laporan berasal dari `child.Kebutuhan`; penjumlahan target tiga sesi utama ditambah makro selingan menggandakan kontribusi selingan pada target.
- Jangan menganggap `makro.*.dapat`, jumlah gizi bahan, dan `kecukupan` selalu konsisten. Audit snapshot lama menemukan selisih; sumber angka dan toleransinya harus diselesaikan bersama engine sebelum menghitung ulang di backend.
- `kecukupan.status="kurang"` adalah warning menu yang masih dapat sah, bukan status anak terhalang atau alasan rollback. Simpan status dan pesan dari engine tanpa menebak ambang agregasinya.
- Output dokter tidak redundan dengan record dokter terkini: output memuat penerapan harian dan progres prioritas. Simpan snapshot yang dapat menjelaskan riwayat tanpa mengikuti perubahan record dokter di masa depan.
- Jangan menyatakan semua field selain dua gram pengganti opsional. Perakitan sesi recalculate juga membutuhkan data bahan dan konteks yang benar; builder saat review belum dapat merakit sesi lengkap dari schema saat ini.
- Metadata seperti `sumber_bahan`, tekstur selingan, `resep_id`, label/peran bahan, dan catatan protein dipilih sesuai kebutuhan baca/audit. Tidak semua memerlukan kolom baru, tetapi kehilangan informasi harus menjadi keputusan eksplisit.
- Setelah selective replace/reuse/substitusi, jangan menampilkan snapshot kecukupan lama sebagai evaluasi menu aktif yang telah berubah tanpa penandaan atau evaluasi ulang yang disepakati.

### 11.5. Verifikasi yang direncanakan

| Skenario | Ekspektasi |
| :--- | :--- |
| Profil tanpa `nama`, key dokter ID, dua anak bernama sama di DB | Request generate/recalculate tidak memuat nama; relasi dokter tidak tertukar |
| ID kosong/whitespace/duplikat atau asing dari response | Ditolak sebelum simpan; tidak ada fallback nama |
| `pertumbuhan.id` berbeda dari ID anak | Invalid response |
| Anak terhalang tidak ada di `anak`, dua daftar terisi sesuai alasan | Anak lain tetap tersimpan; nama UI berasal dari DB |
| Semua terhalang root `422`, schema `422`, final safety `500` | Klasifikasi berbeda, tanpa menu yang dikarang |
| Catatan hanya aktif sebagian minggu | Cakupan per tanggal sesuai durasi inklusif |
| Selingan multi-komponen dan alternatif masing-masing | Semua bahan utama tetap ada; komponen tidak bertabrakan |
| Slot recalculate selingan yang belum didukung | Tidak dikirim sebagai slot utama atau dianggap didukung tanpa perubahan kontrak |
| Gram round-trip, alternatif nol, kode bahan berulang | Tidak kehilangan data atau mengisi kuantitas buatan |
| Warning kecukupan dan output dokter | Nullable/opsional ditangani; hasil tersedia pada API baca sesuai storage yang dirancang |
| Kegagalan DB, report reuse, konsumsi, resep bersama | Commit dan perlindungan riwayat sesuai kebijakan yang dipilih; tidak ada sukses penuh palsu |

Pengujian di atas adalah pekerjaan implementasi berikutnya. Pembaruan `.md` ini tidak menjalankan HTTP AI, database, atau test Go. Fixture raw lama dapat dipakai sebagai kasus penolakan/deteksi masalah; fixture sukses kontrak baru harus dihasilkan dari engine dengan provenance request yang jelas.
