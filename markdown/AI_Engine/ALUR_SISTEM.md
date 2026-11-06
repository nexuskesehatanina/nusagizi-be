# Dokumentasi Alur Sistem — MPASI Meal Planner (NusaGizi)

Dokumen ini menjelaskan alur menu dengan istilah modul `buat_menu.py`, `mpasi/penyusun.py`, `mpasi/who_growth.py`, dan `feedback_susu.py`. Kontrak identitas anak, gerbang pertumbuhan, dan output mengacu pada [spesifikasi HTTP aktif](../new_generate_menu_mechanism/endpoint_AI%20Engine_implementation_plan.md) dan [pemetaan status pertumbuhan](../new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md). Penyesuaian dokumentasi ini tidak menyatakan integrasi backend sudah diimplementasikan atau diuji runtime.

Sumber dan tingkat keyakinan setiap angka dicatat terpisah pada [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md).

Sistem berjalan dalam dua skrip terpisah:

1. `buat_menu.py` — menghasilkan rencana menu MPASI 7 hari.
2. `feedback_susu.py` — menghitung rekomendasi susu tambahan berdasarkan feedback orang tua.

---

## 1. Alur Ringkas

```
input/all_child.json      ─┐
input/catatan_dokter.json  ├─► buat_menu.py ─► output/meals_1.json … meals_7.json
data/ (data master)       ─┘

output/meals_*.json + orang tua mengisi persen makan
        ▼
input/meals_absorb.json ─► feedback_susu.py ─► output/rekomendasi_susu.json
```

### Diagram alur `buat_menu.py`

Alur `feedback_susu.py` sengaja tidak digambar di sini.

Setiap profil mempunyai `id` string wajib, tidak kosong, dan unik. `catatan_dokter[id]` harus menggunakan ID profil yang sama persis. Nama anak legacy diabaikan dan tidak diteruskan; nama tampilan tetap lokal pada backend/frontend. Nama dokter, bahan, bumbu, dan resep tidak dihapus. Modul pendukung obat/susu/feedback CLI berada di luar envelope generate HTTP dan pencocokan legacy-nya perlu diverifikasi terpisah.

```mermaid
flowchart TD
    START(["python buat_menu.py"]) --> MUAT

    subgraph SUMBER["SUMBER DATA"]
        direction LR
        IN["input/<br/>all_child.json<br/>catatan_dokter.json<br/>penghubung: ID anak"]
        DB["data/bahan_kategori.tsv<br/>87 bahan + gizi"]
        DJ["data/*.json<br/>AKG, batas atas, ASI,<br/>safety, frekuensi"]
        DT["data/makanan/*.tsv<br/>matriks masak, bumbu,<br/>resep selingan"]
        DW["data/who/<br/>12 CSV kurva WHO"]
    end

    SUMBER --> MUAT["<b>1. MUAT DATA</b><br/>Tabel, muat_bahan, muat_anak,<br/>muat_resep_selingan, muat_metode_masak"]

    MUAT --> TUMBUH["<b>2. HITUNG PERTUMBUHAN</b><br/>z-score LMS terhadap kurva WHO"]
    TUMBUH --> G1{"PER ANAK<br/>need_catatan_dokter / refer_urgent<br/>tanpa catatan yang dipakai?"}
    G1 -->|ya| S2["Keluarkan anak itu;<br/>catat ID dan alasan;<br/>anak lain lanjut"]
    G1 -->|tidak| G2{"Masih ada anak<br/>lolos gerbang awal?"}
    S2 --> G2
    G2 -->|tidak| S1(["BERHENTI<br/>error dan pertumbuhan berkunci ID<br/>API: 422 tanpa hari"])
    G2 -->|ya| GIZI["<b>3. HITUNG KEBUTUHAN GIZI</b><br/>AKG atau target dokter,<br/>filter serat/pantangan"]

    GIZI --> LOOP

    subgraph LOOP["4. ULANGI: 7 HARI x SETIAP ANAK"]
        direction LR
        H{"Catatan aktif hari ini<br/>bila anak mensyaratkan dokter?"}
        H -->|ya / tidak mensyaratkan dokter| B1["<b>Pilih bahan</b><br/>karbo dan protein per sesi<br/>minyak"]
        H -->|tidak aktif| B0["Tanpa menu anak hari ini;<br/>catat ID di daftar sesuai status awal"]
        B1 -->
        B2["<b>Susun 3 sesi</b><br/>karbo, protein,<br/>lemak, sayur"] -->
        B3["<b>Pilih selingan</b><br/>1 dan 2<br/>dari 25 resep"] -->
        B4["<b>Panduan masak</b><br/>cara masak, bumbu,<br/>batas gula garam"] -->
        B5["<b>Rakit menu</b><br/>ID anak + makro + pengganti<br/>beri_id_selingan"]
        B5 -.->|hari berikutnya| H
        B0 -.->|hari berikutnya| H
    end

    LOOP --> G3{"Gerbang akhir<br/>validasi ulang alergi/pantangan<br/>seluruh menu"}
    G3 -->|ada pelanggaran| S3(["BERHENTI<br/>output TIDAK disimpan"])
    G3 -->|aman| OUT(["output/meals_1.json<br/>s.d. meals_7.json"])

    classDef data fill:#f4f4f4,stroke:#555,color:#000
    classDef proses fill:#fff,stroke:#000,stroke-width:2px,color:#000
    classDef gate fill:#fff8e1,stroke:#000,stroke-width:2px,color:#000
    classDef stop fill:#ffebee,stroke:#b00,stroke-width:2px,color:#000
    classDef ok fill:#e8f5e9,stroke:#070,stroke-width:2px,color:#000

    class IN,DB,DJ,DT,DW data
    class MUAT,TUMBUH,GIZI,S2,B0,B1,B2,B3,B4,B5 proses
    class G1,G2,G3,H gate
    class S1,S3 stop
    class START,OUT ok
```

### Library per modul

| Modul | Library |
| :--- | :--- |
| `buat_menu.py` | pustaka standar saja: `json`, `csv`, `re`, `random`, `argparse`, `pathlib`, `datetime`, `collections` |
| `mpasi/penyusun.py` | **`pandas`** (satu-satunya dependensi eksternal) + `json`, `re`, `math`, `dataclasses`, `pathlib`, `random` |
| `mpasi/who_growth.py` | pustaka standar saja: `csv`, `bisect`, `math`, `dataclasses`, `pathlib`, `re` |

`pandas` hanya dipakai di `penyusun.py` untuk memuat `bahan_kategori.tsv` sebagai DataFrame dan menyaring kandidat bahan. Modul lain tidak menyentuhnya.

---

## 2. Tahap Menjalankan `buat_menu.py`

### 2.0 Validasi input (`validasi_anak()`)
Sebelum apa pun disusun, `all_child.json` diperiksa: ID wajib berisi karakter selain spasi, unik, dan menjadi satu-satunya identitas anak. Nama legacy diabaikan tanpa menjadi fallback ID. Field lain tetap mengikuti validator: kode alergi yang salah ketik dapat membuat alergi terabaikan, dan `kondisi`/`resep_dokter` lama ditolak. Galat input CLI menghentikan proses dengan exit code 1 dan ditulis ke `meals_1.json`; API menggunakan HTTP `422`.

Bila ada `input/bahan_sendiri.json`, berkas itu ikut divalidasi (`validasi_bahan_sendiri()`): nama bahan dicocokkan ke database, kategorinya harus sesuai slot, dan tanggal `berlaku_sampai` diperiksa. Galat di sini juga menghentikan proses.

Bila ada `input/catatan_dokter.json`, setiap catatan divalidasi (`validasi_catatan_dokter()`): key **ID anak** yang cocok persis dengan profil, tanggal, target, tekstur, bahan/cara prioritas, daftar hitam (salah ketik ditolak), dan batas gula/garam. Dua nama tampilan sama tidak menyebabkan catatan saling menimpa. `all_child.json` yang masih memuat `resep_dokter` lama ditolak.

### 2.1 Muat data (`main()`)
- Memuat data master gizi/bahan (`Tabel()` di `mpasi/penyusun.py`) dan database bahan (`muat_bahan()` — 87 bahan).
- Memuat daftar anak dari `input/all_child.json` dan map catatan dokter berdasarkan ID. Integrasi modul CLI pendukung `medicine.json`/`milk_formula.json` perlu diverifikasi terpisah; modul tersebut tidak menjadi payload generate utama.
- Memuat resep selingan (`muat_resep_selingan()`) dan matriks cara masak (`muat_metode_masak()`).

### 2.2 Hitung Pertumbuhan (`hitung_pertumbuhan()`)
- Untuk tiap anak, hitung z-score (LHFA, WFL/WFH, WFA, HCFA) memakai kurva WHO (`assess()`).
- Cek tren kenaikan berat (`growth_velocity_flag()`) dari `riwayat_berat`.
- **Gerbang keamanan #1, per anak:** anak `refer_urgent` tanpa catatan dokter yang dipakai dikeluarkan; ID dan pesan rujukan masuk `anak_dirujuk`. Anak lain tetap diproses.
- **Gerbang keamanan #2, per anak:** anak `need_catatan_dokter` tanpa catatan dokter yang dipakai dikeluarkan; ID masuk `anak_perlu_catatan_dokter`. Error seluruh rencana hanya terjadi bila tidak ada anak yang lolos gerbang awal.
- Anak dengan salah satu status awal tersebut dan catatan aktif pada tanggal menu memakai aksi efektif `plan_with_note`. Hasil antropometri tetap ada pada `pertumbuhan` dengan field `id`; di luar durasi anak tidak mendapat menu pada tanggal itu. Lihat [bagian 7](#7-gerbang-keamanan).

### 2.3 Hitung Kebutuhan Gizi (`hitung_kebutuhan()`)
- Target gizi dasar: AKG dikurangi cakupan ASI (`kebutuhan_makanan()`).
- Bila anak punya catatan dokter, dibuat **varian kedua** untuk hari dalam durasi program (`catatan_dokter.terapkan_target()`): angka target dokter, ditambah saringan natrium bila garam dibatasi khusus dan saringan serat bila tujuannya kejar tumbuh. Pantangan dokter disaring dari kedua varian.
- Varian AKG di luar durasi hanya digunakan bagi anak yang boleh mendapat menu standar. Anak yang mensyaratkan dokter dilewati pada tanggal yang tidak tercakup catatan. Input CLI yang mengizinkan target `"AKG"` berbeda dari skema HTTP target numerik positif; jangan mencampur aturan keduanya.
- Filter bahan tinggi serat untuk usia < 12 bulan (`filter_serat()`).

### 2.4 Loop Penyusunan Menu — 7 Hari × Setiap Anak

Tanggal menu mengikuti tanggal awal rencana ditambah offset `0..6`; API memakai `tanggal_mulai` request atau tanggal server bila tidak diberikan. Masa berlaku dokter diperiksa pada setiap tanggal, termasuk batas mulai/selesai. Anak dipartisi sebelum loop harian:

- **Anak dengan catatan dokter** (`catatan_map.get(id_anak)` ada isinya) → selalu individual, diproses satu per satu dengan ledger (`weekly_usage`, `protein_history`, dst.) berkunci ID miliknya sendiri.
- **Anak tanpa catatan dokter** → dikelompokkan per kelompok umur selingan (6-8, 9-11, 12-23, 24-60 bulan) lewat `kelompok_bersama()`. Tiap kelompok diproses bersama hari demi hari — lihat "Menu bersama sekelompok umur" di bawah.

Untuk setiap anak, untuk `hari_ke = 0..6`:

- **Kelayakan tanggal:** anak dengan status awal `need_catatan_dokter`/`refer_urgent` hanya diproses bila catatan aktif pada tanggal itu. Jika tidak, catat ID pada daftar sesuai alasan dan lanjutkan anak lain. `anak: []` diperbolehkan pada satu hari bila seluruh anak terhalang pada tanggal itu, meski ada anak yang lolos gerbang awal rencana.

- **Catatan dokter.** Bila hari itu dalam durasi, target & bahan memakai varian dokter dan `rencana_prioritas()` menentukan bahan/cara prioritas yang dijadwalkan hari ini (disebar merata, dikejar bila sisa hari = sisa kuota, dikunci bila kuota tercapai). Daftar hitam bumbu & cara masak disaring di `pilih_cara_masak()`, `build_panduan_masak()`, dan `_resep_lolos()` di semua hari. Setelah menu jadi, `validasi_restriksi_menu()` memeriksa ulang daftar hitam; pelanggaran menghentikan penyimpanan seperti gerbang alergi.

- Bila tanggal hari itu ≤ `berlaku_sampai` di `bahan_sendiri.json` → **mode bahan sendiri** (`susun_menu_bahan_sendiri()`): karbo, protein, lemak, sayur, dan buah diambil dari daftar pengguna secara bergiliran per sesi (`_indeks_iterasi()`), dan cara masak tiap bahan bergiliran mengikuti matriks. Daftar lebih dulu disaring per anak oleh `bahan_sendiri_untuk_anak()` (alergi, resep dokter, serat). Aturan keamanan tetap berlaku; aturan variasi tidak. Selingan 1 dan 2 memakai buah dari daftar. Bahan ini sudah bergilir deterministik (bukan acak), jadi otomatis sama antar anak sekelompok tanpa perlu mekanisme "bersama" khusus — tiap anak tetap memakai ledger pribadinya sendiri untuk hari ini.
- Selain itu dan anak punya catatan dokter → **mode otomatis individual** (`susun_menu_harian_untuk_anak()`), langkah a-f di bawah, memakai ledger milik anak itu sendiri.
- Selain itu dan anak TIDAK punya catatan dokter → **mode otomatis bersama**, langkah a-f di bawah dihitung SEKALI untuk seluruh kelompok (lihat "Menu bersama sekelompok umur"), bukan dipanggil per anak. Riwayat protein dari hari bahan sendiri ikut diperhitungkan, jadi hari otomatis pertama tidak langsung mengulang protein kemarin.

#### Menu bersama sekelompok umur

`pilih_bahan_hari()` (hasil pemisahan dari `susun_menu_harian_untuk_anak()`: memilih SEMUA bahan tanpa membangun panduan masak) dipanggil SEKALI per kelompok per hari lewat `susun_bahan_bersama_harian()`, memakai anak **representatif sintetis** (usia = termuda di kelompok, tanpa alergi) dan ledger milik KELOMPOK (`weekly_usage_kel`, dst., bukan milik anak manapun).

Untuk setiap anak nyata di kelompok itu, `cek_konflik_bahan_bersama()` memeriksa bahan bersama (karbo, protein + pendamping hati, minyak, sayur per sesi, bahan kedua selingan) terhadap alergi serta riwayat protein, pemakaian mingguan, dan riwayat sayur pribadi. Jalur API harus mempertahankan pemeriksaan konflik yang sama seperti CLI:

- **Aman** → `susun_menu_dari_bersama()`: bahan TIDAK dipilih ulang (karbo/protein/minyak dipakai langsung; sayur dioper sebagai `sayur_tetap` ke `susun_sesi()`, yang melewati seleksi `skor_mikro` dan langsung memakai baris itu), hanya gram/panduan masak/pengganti yang dihitung ulang dari target & usia anak itu. Ledger PRIBADI anak itu lalu disinkronkan dari pilihan bersama (`sinkron_riwayat_pribadi()`) — bukan dari ledger kelompok langsung — supaya kalau anak itu menyimpang di hari lain, jeda ulang & batas mingguannya tetap mengingat apa yang betul-betul ia makan.
- **Tidak aman untuk anak ini** → jalur individual penuh (`susun_menu_harian_untuk_anak()`) HANYA untuk anak itu HANYA hari itu, memakai ledger PRIBADInya (bukan ledger kelompok, supaya pilihan bersama tidak ikut terhitung dua kali ke batas mingguan kelompok).

Cara masak, batas goreng 2x/minggu, dan pasangan (bahan, cara) tetap dihitung dari `counter_metode` milik masing-masing anak (`counter_metode_anak[id_anak]`), tidak pernah dibagi — bahan boleh sama, tapi tubuh tiap anak punya batasnya sendiri.

**Keterbatasan yang disengaja:** anak representatif sintetis tidak punya alergi, dan `target_acuan` untuk memilih sayur (skor mikronutrien) memakai target anak TERMUDA di kelompok — pada kelompok "24-60 bulan" yang membelah dua band AKG, ini berarti pilihan sayur dioptimalkan untuk anak termuda, bukan rata-rata kelompok (gram tetap benar per anak, hanya pilihan BAHANnya yang condong ke anak termuda).

**a. Pilih karbo — satu per sesi, wajib berbeda** (satu keluarga bahan dihitung sekali: "Ubi jalar", "Ubi jalar putih", dan "Ubi jalar merah" tidak boleh muncul di sesi berbeda pada hari yang sama)

Diambil dari `Serealia` + `Umbi`. **Sarapan selalu dari Serealia**; siang dan malam boleh Serealia atau Umbi. Tanpa aturan sarapan itu, umbi mendominasi (6 kandidat umbi vs 3 serealia) sampai anak tidak pernah makan beras sama sekali.

**b. Pilih protein — tiap sesi 1 protein berbeda** (`pilih_protein_harian()`)

Sarapan, siang, dan malam masing-masing memakai protein **yang berbeda**. Aturannya, dari yang paling keras:

| Aturan | Sifat |
| :--- | :--- |
| Bebas alergen | keras |
| Batas mingguan khusus (`frekuensi.json` → `bahan_khusus`: hati 3x, teri 3x). Semua jenis hati berbagi satu batas | keras |
| Hati tidak boleh di hari berturut-turut | keras |
| Hanya bahan umum (`KETERSEDIAAN = 0`) | lunak, dilepas bila kolam habis |
| **Tidak boleh terulang sebelum hari ke-3**: bahan yang dipakai hari d baru boleh lagi di hari d+2 (`JEDA_ULANG_PROTEIN_HARI = 2`) | lunak, dilepas bila kolam habis |
| Tiga protein berbeda per hari | dilepas terakhir; bila tetap kurang, sebagian sesi memakai protein sama |

Urutan pelonggaran bila kolam tidak cukup: jeda ulang dulu, lalu bahan non-umum. Setiap pelonggaran dicatat di `menu.protein_hari.catatan`, tidak dilakukan diam-diam. Pada anak tanpa alergi (7 bahan umum), jeda ulang tidak pernah dilonggarkan dalam 200 percobaan. Pada anak dengan alergi telur/ikan/kedelai, kolam efektif hanya 5 bahan sehingga jeda hampir setiap hari dilonggarkan.

**Hari berhati.** Di hari yang memakai hati, **daging ayam ikut ditambahkan di sesi hati yang sama** (`protein_tambahan`) dan tidak dipakai di sesi lain pada hari itu. Porsi hati dibatasi agar retinolnya ≤ **50% UL harian** (`max_retinol_persen_ul_per_hari` di `safety.json`, keputusan desain), dan sisa kebutuhan protein sesi dipenuhi daging ayam. Hati hanya boleh separuh batas protein sesi supaya ayam pendamping bermakna. Hati hanya dipilih bila kolam ≥ 7 bahan, supaya besoknya masih ada 3 bahan berbeda.

Aturan lama (rotasi 5 kategori protein, 1 protein untuk seluruh hari, batas 2x/minggu untuk protein) sudah dihapus.

**c. Minyak/lemak** — rotasi harian, santan dan kelapa dikecualikan dari sesi utama.

**d. Susun 3 sesi utama** (`susun_sesi_harian()` → `susun_sesi()`): Karbohidrat → Protein → Lemak → Sayur.

**Pembagian kapasitas lambung sesi utama:** 90% untuk makanan utama (karbo dan protein) dan 10% untuk sayur, di semua usia (`PERSEN_UTAMA`, `PERSEN_SAYUR` di `penyusun.py`; dulu sayur 5/7/10% menurut usia dan total 90%). Porsi karbo dibatasi 70% dan protein 50% dari sisa kapasitas utama. **Minyak tidak dihitung dalam kapasitas lambung** (melebur ke makanan tanpa menambah volume), dengan DUA jalur penentuan porsi:

- **Anak dengan catatan dokter yang menulis `lemak_g` EKSPLISIT** (bukan `"AKG"`), di hari dalam durasi programnya: ATURAN MUTLAK — minyak dihitung untuk mencapai 100% `target_sesi["lemak"]` (target dokter ÷ 3) dari minyak saja, sama seperti karbo/protein. Keputusan pemilik proyek: catatan dokter menggantikan aturan di bawah, bukan sekadar jadi label pembanding. Pesan sesi menyebut `"Lemak: mengikuti target dokter X g/sesi (mutlak, ...)"`.
- **Selain itu** (tanpa catatan dokter, ATAU dokter menulis `lemak_g: "AKG"`, ATAU di luar durasi program): aturan lama tidak berubah. Energi minyak = **sisa energi sesi setelah karbo dan protein** (termasuk pendamping hati), dibatasi **maksimal sekian persen target energi sesi SESUAI KELOMPOK UMUR** (`batas_lemak_energi()`), dihitung langsung dari AKG lemak per kelompok umur di `day_need.json` (lemak_g × 9 ÷ energi_kkal): 0-5 bln ≈51%, 6-11 bln ≈39%, 1-3 th ≈30%, 4-6 th ≈32%. Gram lemak karena itu bisa melebihi target lemak AKG; yang dijaga adalah energinya.

Pengganti minyak yang bukan minyak murni (santan, lemak < 50 g/100 g) tetap dibatasi kapasitas lambung pada KEDUA jalur.

Berat tiap slot dihitung dari **bahan utamanya saja** untuk mencapai **100% kebutuhan makro slot itu**: karbo dari karbohidrat, protein dari protein, lemak dari lemak. Sumbangan makro bahan lain tidak dikurangkan, jadi total sesi boleh melebihi target (mis. protein tempe di sesi yang proteinnya sudah dicukupi ikan). Faktor masak mengikuti usia (`faktor_per_usia`): beras bayi 6-8 bulan jadi bubur ×3,0, 9-11 bulan ×2,5, selebihnya ×2,0. Batas kapasitas lambung tetap berlaku — kalau porsi terpotong, `pesan` sesi menyebut berapa persen kebutuhan yang tercapai.

Sayur **tidak** dipilih di `buat_menu.py` melainkan di dalam `susun_sesi()` berdasarkan skor mikronutrien. Variasinya dipaksa lewat `exclude_sayur` yang berisi tiga hal: sayur yang sudah dipakai sesi lain hari ini, sayur yang sudah menyentuh batas 2x/minggu, dan sayur yang dipakai **dua hari terakhir** (tidak kembali sebelum hari ke-3). Hasilnya sekitar 12 jenis sayur per minggu. Tanpa pengecualian itu, `susun_sesi()` selalu memilih 3 sayur berskor tertinggi sehingga menunya sama setiap hari.

**e. Pilih Selingan 1 & 2** (`pilih_selingan()`) — lihat [bagian 3](#3-aturan-selingan).

**f. Susun panduan masak** (`build_panduan_masak()`) — lihat [bagian 4](#4-matriks-cara-masak--bumbu).

### Bahan pengganti (`cari_pengganti_lokal()`)

Tiap bahan di output punya hingga 3 pengganti. Aturannya:

- **Hanya bahan yang mudah ditemui**: kolom `KETERSEDIAAN` bernilai `0`. Bahan berkolom kosong (belum diisi) tidak menjadi kandidat.
- **Lintas kategori untuk sesi utama**: karbo bisa diganti Serealia atau Umbi (nasi → singkong/ubi), protein lintas ikan/daging/unggas/tahu-tempe, lemak sesama minyak, sayur sesama sayur. Kandidat diambil bergiliran antar kategori supaya beragam (singkong dan ubi, bukan tiga jenis ubi).
- **Selingan tetap sekategori**: tepung, roti, atau yogurt tidak cocok ditukar lintas kategori.
- **Berat dihitung ulang** agar pengganti menyumbang makro utama peran itu sebanyak bahan asal: karbo→karbo, protein→protein, lemak→lemak, buah→energi. **Sayur memakai berat sama.** Dulu semua pengganti berberat identik dengan bahan asal.
- Pengganti tetap melewati filter alergi, dan diperiksa lagi di gerbang akhir.
- Field `catatan` per pengganti memperingatkan bila gizi mikronya berbeda (lintas kategori), bila porsi dibatasi kapasitas lambung, atau bila hanya memenuhi <95% makro bahan asal.

Kesetaraan makro **bukan** kesetaraan gizi: singkong jauh lebih rendah protein dan zat besi dibanding beras.

### Pratinjau resep bila orang tua memilih pengganti (`hitung_ulang_panduan_masak()`)

`resep_nama`/`jenis_masakan`/`langkah` di output selalu dibangun dari bahan **yang dipilih sistem**, bukan dari penggantinya — menghitung ulang panduan masak untuk SETIAP kombinasi bahan x pengganti di muka tidak praktis (kombinasinya terlalu banyak). Bila orang tua memilih satu pengganti dari daftar `pengganti` sebuah bahan, `hitung_ulang_panduan_masak()` (`buat_menu.py`) dipanggil **on-demand** (bukan bagian dari `main()`): menerima sesi output + slot yang diganti + kode/gram pengganti (langsung dari entri `pengganti` yang dipilih, gram TIDAK dihitung ulang dari nol), lalu membangun ulang panduan masak lengkap (nama masakan, langkah, bumbu, waktu) lewat `build_panduan_masak()` yang sama seperti saat menu pertama dibuat — sehingga nama masakan (mis. "Sup ikan lele" vs "Ayam bakar") ikut berubah sesuai cara masak bahan pengganti, bukan sekadar mengganti nama bahan di teks lama.

Jaring pengaman: fungsi ini memeriksa ulang alergi dan kategori bahan pengganti untuk slot itu sebelum membangun apa pun, meski daftar `pengganti` semestinya sudah menyaring ini — aman dipanggil dengan kode bahan apa pun, tidak hanya dari daftar `pengganti` resminya. Cara masak dipilih dengan riwayat kosong (bukan kuota goreng/metode hari itu yang sesungguhnya), jadi ini murni pratinjau untuk orang tua, tidak mengubah pembukuan resmi menu.

**Placeholder nama bahan di `langkah` (`$Karbo`/`$Protein`/`$ProteinTambahan`/`$Sayur`/`$Lemak`):** teks `langkah` TIDAK menyebut nama bahan langsung -- di tempat nama bahan semestinya muncul, sistem menulis placeholder sesuai nama slot (huruf besar di awal setiap kata), mis. `"1. Rebus $Karbo (0.75 sdm (8g)) bersama bawang putih..."`. Sistem ini sengaja tidak peduli bahan apa yang sedang dipakai saat menyusun kalimat ini -- app yang menampilkan resep mengganti `$Karbo` dengan nama bahan dari `bahan[slot=="karbo"].nama` pada sesi yang sama, tanpa perlu field tambahan apa pun di output. Satu placeholder dipakai KONSISTEN untuk SEMUA baris yang menyebut slot itu (mis. sayur di baris PRA-OLAH dan baris masak utama memakai `$Sayur` yang sama) -- gram/takaran tetap teks literal di sampingnya, tidak ikut diganti, karena beda baris kadang menyebut gram kadang tidak.

**Substitusi ini HANYA aman untuk bahan yang SEDANG berlaku** di `langkah` tersebut (rekomendasi sistem, atau hasil `hitung_ulang_panduan_masak()` yang sudah dihitung ulang) -- **bukan** untuk mensimulasikan bahan dari daftar `pengganti` secara langsung di app, sekalipun kelihatannya sekategori/cara-masak-sama. Alasannya: potongan teks di sekitar placeholder (bumbu marinasi, langkah PRA-OLAH) ditulis khusus untuk bahan yang SAAT ITU dipakai dan tidak ikut berubah kalau hanya katanya yang diganti -- contoh nyata: telur tidak punya langkah marinasi sama sekali (`ambil_marinasi()` mengembalikan `None` untuk telur/hati), daging sapi marinasinya nanas bukan jeruk nipis, dan PRA-OLAH daun kelor ("pakai daun muda saja") beda total dari PRA-OLAH terong ("rendam air 10 menit"). Mengganti kata di placeholder tanpa mengganti instruksi di sekitarnya menghasilkan langkah yang salah untuk bahan itu. Begitu orang tua benar-benar memilih pengganti, **selalu** panggil `hitung_ulang_panduan_masak()` dulu sebelum menampilkan langkahnya -- jangan simulasikan sendiri di app.

### 2.5 Validasi Alergi Akhir
Setelah seluruh menu 7 hari × semua anak selesai, `validasi_alergi_menu()` memeriksa ulang **seluruh** menu termasuk daftar bahan pengganti.

**Gerbang keamanan #3 (akhir):** jika ditemukan pelanggaran alergi atau pantangan dokter, **seluruh output menu tidak disimpan** — CLI menulis error/detail ke `meals_1.json`, sedangkan API mengembalikan HTTP `500` tanpa menu.

### 2.5b Laporan kecukupan (`hitung_kecukupan()`)
Kapasitas lambung membatasi porsi, jadi menu bisa sah menurut semua aturan tapi tetap tidak memenuhi kebutuhan. Tiap anak per hari diberi blok `kecukupan` (energi dan protein dari sesi utama + selingan terhadap kebutuhan) dengan `status` dan `pesan` bila tersedia, serta ringkasan di `catatan.peringatan_kecukupan` yang diawali **ID anak**. `status="kurang"` adalah peringatan kecukupan, bukan alasan memindahkan anak ke daftar terhalang.

### 2.6 Simpan Output
`output/meals_1.json` … `meals_7.json`, masing-masing berisi array `anak` beridentitas `id`, `pertumbuhan.id`, kebutuhan gizi, kecukupan, status catatan dokter, dan menu (sesi + selingan + panduan masak + bahan pengganti), tanpa nama anak. Catatan harian berisi dua daftar terhalang, masing-masing `[]` bila kosong. Jumlah anak dapat berbeda antarhari.

API membungkus tujuh keluaran harian dalam root `meta` dan `hari`, tanpa `error: null`, dan memakai HTTP `200` untuk hasil penuh maupun sebagian. Jika semua anak terhalang di gerbang awal, root error memakai map `pertumbuhan` berkunci ID dan daftar terkait, HTTP `422`, tanpa `hari`. CLI dapat tetap ber-exit code 0 pada error gerbang pertumbuhan; jangan memakai berkas hari lama yang tertinggal.

---

## 3. Aturan Selingan

Selingan memilih **satu resep utuh** dari `data/makanan/selingan_resep.tsv` (25 resep), bukan menyusun dari bahan lepas.

1. **Kelompok umur resep tidak boleh melebihi umur anak.**
2. **Tidak ada resep yang sama dalam jendela 3 hari**, berlaku **lintas kedua slot** selingan — bukan per slot. Kalau per slot, resep yang sama bisa muncul sebagai selingan 2 hari ini lalu selingan 1 besok.
3. **Resep kelompok umur lebih muda boleh dipinjam**, hanya bila kelompok umur anak sendiri sudah terpakai dalam 3 hari terakhir atau tidak ada yang lolos filter. Alasannya dicatat di field `catatan`.
4. **Selingan 1 wajib mengandung bahan berkategori Buah.**
5. **Bahan beralergen selalu diblokir**, dihitung dari `kode_bahan` — bukan dari kolom `alergen_deklarasi` yang hanya catatan manusia.
6. **Total porsi matang diskalakan ke 50% kapasitas lambung** (`snack_capacity_fraction_min` = `snack_capacity_fraction` = 0.5); bumbu takaran kecil (minyak 0.5 sdt, chia, baking powder) tidak diskalakan.
7. **Fallback:** selingan 1 jatuh ke buah tunggal, selingan 2 ke umbi tunggal.
8. **Beban frekuensi:** hanya protein hewani & alergen umum (telur, susu/yogurt/keju, ikan, ayam) dari selingan yang dibebankan ke batas 2x/minggu.
9. **Selingan 2 tidak dibebankan ke target kalori harian** — dianggap tambahan.

Setelah selingan disusun, `beri_id_selingan()` menetapkan identitas komponen berikut:

| Objek | Identitas | Contoh |
| :--- | :--- | :--- |
| Selingan pertama/kedua | `id` pada objek selingan | `s1`, `s2` |
| Bahan utama selingan | `slot`, tanpa field `id` bahan tambahan | `s1a-0`, `s1b-0`, `s2a-0` |
| Pengganti komponen | `id` di dalam daftar `pengganti` komponen asal | `s1a-1`, `s1a-2`, `s1b-1` |

Identitas berlaku pada satu anak-hari dan dapat berulang di anak/hari lain. Bahan utama dengan slot berbeda adalah komponen simultan, bukan alternatif satu sama lain. Backend mempertahankan slot dan relasi alternatif tersebut; tidak menggantinya menjadi slot generik `selingan`. Sesi utama tetap memakai `karbo`, `protein`, `protein_tambahan`, `sayur`, dan `lemak`.

---

## 4. Matriks Cara Masak & Bumbu

Sumber: `data/makanan/metode_masak.tsv` (82 baris, 26 bahan) dan `data/makanan/bumbu_takaran.tsv`. Matriks ini **menggantikan** `data/makanan/resep.json` yang sudah dihapus — dulu hanya 4 template yang berlaku untuk semua sesi dan semua kategori protein sekaligus, sehingga sarapan/siang/malam keluar identik.

### Pemilihan cara masak (`pilih_cara_masak()`)
Urutan kepentingan:
1. **Usia anak** (keras) — `usia_min_bulan` di matriks. Tumis dan Goreng minimum 12 bulan, jadi bayi 6-11 bulan hanya punya Kukus dan Rebus.
2. **Batas goreng** — maksimal 2x/minggu per anak.
3. **Pasangan (bahan, cara) belum pernah dipakai di rencana ini** — cara yang belum pernah dipakai bahan itu didahulukan. Karena tiap sesi kini memakai protein berbeda, cara masak tidak perlu dipaksa beda antar sesi.

Bayi < 12 bulan punya lebih sedikit pilihan: kukus dan rebus, ditambah orak-arik untuk telur (usia minimum 6 bulan di matriks). Tumis dan goreng baru dari 12 bulan.

### Pra-olah & marinasi
Telur dan hati **tidak** memakai marinasi `marinasi.json` (yang menulis "lumuri ayam"); keduanya memakai kolom marinasi di matriks (telur: tanpa marinasi, hati: jeruk nipis).

- **Protein:** `ambil_marinasi()` dari `marinasi.json` dipakai lebih dulu karena punya takaran, waktu, dan pra-perlakuan per usia (mis. "REBUS LAMA 30 menit sampai empuk" untuk sapi, "Rebus 8 menit" untuk hati agar tidak berpasir). Kolom `marinasi` di matriks jadi cadangan bila `marinasi.json` tidak punya entri. Instruksi masak yang menempel di ekor teks marinasi dibuang agar tidak bertentangan dengan cara masak pilihan matriks.
- **Sayur:** kolom `pra_olah` memberi perlakuan agar tidak pahit/getir. Prinsipnya rebus **tanpa penutup** supaya senyawa sulfur/glukosinolat menguap — bukan menambah garam, karena garam terlarang di bawah 12 bulan.

| Sayur | Pra-olah |
| :--- | :--- |
| Daun singkong | Rebus 10-15 menit tanpa penutup, **buang air rebusan pertama** (rasa pahit + senyawa sianida) |
| Kembang kol | Rendam air 5 menit, masak tanpa penutup maksimal 5 menit |
| Sawi | Rebus 1-2 menit tanpa penutup lalu tiriskan |
| Daun kelor | Pakai daun muda, masak maksimal 3 menit |
| Brokoli, daun kubis, terong, bayam, kangkung, pakcoy | Masak singkat tanpa penutup |

Sayur yang tidak pahit (wortel, tomat, buncis, kacang panjang, labu, jagung, oyong, tauge) tidak diberi pra-olah.

### Sayur tinggi nitrat

Bayam, kangkung, sawi, pakcoy dibatasi lewat `safety.json` → `ingredient_caps` (dasar: EFSA CONTAM 2010, ADI nitrat 3,7 mg/kg BB/hari — lihat [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md)):

- **Maksimal 1 jenis per hari.** Tanpa aturan ini bayam + kangkung bisa muncul di hari yang sama dan paparan nitrat anak 10 kg mencapai 164% ADI.
- Pantangan khusus anak mengikuti catatan dokter; `kondisi`/gejala bukan input profil baru dan tidak boleh dipakai untuk mengaktifkan aturan gejala legacy secara otomatis.
- **Peringatan jangan disimpan/dipanaskan ulang** di langkah pra-olah (nitrat berubah jadi nitrit).

Pembatasan keamanan dan pantangan dokter tidak dilepas saat fallback, berbeda dari pengecualian variasi (`exclude_sayur`) yang dapat dilonggarkan bila kandidat habis.

### Takaran bumbu
`bumbu_takaran.tsv` menyimpan gram per 100 g bahan, lalu diskalakan ke berat bahan sesi itu. Contoh bawang putih 2 g/100 g → untuk ikan 6.4 g menjadi `0.32 g (acuan: 0.5 siung per 100 g bahan)`.

### Batas gula & garam per sesi (`batas_gula_garam()`)
Diturunkan dari data proyek, bukan angka tetap:

```
garam (g) = (UL natrium - target natrium harian) / 393 mg per g garam / 3 sesi
```

| Band usia | UL natrium | Target harian | Garam per sesi | Gula per sesi |
| :--- | :--- | :--- | :--- | :--- |
| 6-11 bln | — | 370 mg | **0 g** | **0 g** |
| 12-47 bln (1-3 th) | 1200 mg | 800 mg | 0.34 g | **0 g** (< 24 bln) |
| 48-83 bln (4-6 th) | 1500 mg | 900 mg | 0.51 g | 5% energi sesi |

Garam 0 di bawah 12 bulan dan gula 0 di bawah 24 bulan mengikuti `hard_exclude_by_age` di `safety.json`. Gula tidak dilacak sebagai zat gizi sehingga memakai batas WHO 5% energi (1 g gula = 4 kkal).

Catatan yang muncul di output menghitung garam/gula yang **sudah** diresepkan bumbu resep dan mengurangkannya dari jatah, contoh: *"batasi penggunaan garam 0 g (jatah 0.34 g sudah terpakai bumbu resep)"*.

Garam di `marinasi.json` untuk usia 24-60 bulan **sudah diturunkan dari 0.5 g menjadi 0.2 g** karena 0.5 g melebihi jatah 0.34 g per sesi. Sisanya 0.14 g masih boleh dipakai bumbu lain.

Dasar setiap angka di atas dicatat di [SUMBER.md di repo AI](../../../nusagizi_ai/SUMBER.md).

### Estimasi waktu masak
`persiapan 10 menit + marinasi + metode terlama + 5 menit per bahan lain`. Menjumlahkan waktu semua bahan melebih-lebihkan karena bahan dimasak berbarengan.

---

## 5. Tahap Menjalankan `feedback_susu.py`

1. Orang tua menyalin template `output/meals_absorb.json` ke `input/meals_absorb.json`, lalu mengisi persentase makanan yang dihabiskan per sesi. Template itu **dipelihara manual** di repo, bukan dihasilkan `buat_menu.py`.
2. Skrip membaca `output/meals_1.json` … `meals_7.json`, `input/milk_formula.json` (opsional), dan `input/meals_absorb.json`.
3. Untuk tiap anak & hari, pada sesi utama:
   - Hitung energi tersedia vs persen yang dimakan (default 100% bila tidak diisi).
   - Hitung kekurangan energi terhadap target per sesi.
   - Hanya **50%** kekurangan (`FAKTOR_SUSU = 0.5`) yang ditambal susu, agar tidak menggantikan makanan padat.
   - Konversi ke gram bubuk/takaran saji bila ada `milk_formula.json`, atau ke ml ASI/susu sapi (70 kkal per 100 ml).
4. Selingan tidak dihitung sebagai target energi — hanya dicatat persen yang dimakan.
5. Hasil disimpan ke `output/rekomendasi_susu.json`.

---

## 6. Cara Menjalankan

```bash
python buat_menu.py                    # opsi: --input <folder> --output <folder>
# isi input/meals_absorb.json
python feedback_susu.py
```

---

## 7. Gerbang Keamanan

Gerbang pertumbuhan berlaku per anak dan tanggal; pemeriksaan akhir berlaku atas seluruh hasil menu:

| # | Titik cek | Kondisi | Hasil |
| :--- | :--- | :--- | :--- |
| 1 | Pertumbuhan | `refer_urgent`, tanpa catatan yang dipakai | Anak dilewati; ID dan pesan masuk `anak_dirujuk`; anak lain lanjut |
| 2 | Pertumbuhan | `need_catatan_dokter`, tanpa catatan yang dipakai | Anak dilewati; ID masuk `anak_perlu_catatan_dokter`; anak lain lanjut |
| 1/2 | Pertumbuhan dan evaluasi harian | Salah satu status awal di atas, catatan aktif pada tanggal menu | Menu dokter dengan aksi output `plan_with_note`; di luar durasi anak dilewati sesuai status awal |
| Awal rencana | Setelah kedua gerbang per anak | Tidak ada anak yang lolos | Error dengan `pertumbuhan` berkunci ID dan daftar terkait; API `422` tanpa `hari` |
| 3 | Pemeriksaan akhir | Alergi/pantangan dokter dilanggar | Seluruh hasil menu ditolak; API `500` tanpa menu |

HCFA tidak diperiksa untuk gerbang `need_catatan_dokter` berdasarkan batas LHFA/WFL(WFH)/WFA di luar -2 s.d. +2 SD. `plan_with_note` tidak dengan sendirinya berarti anak terhalang: menu tetap dibuat, termasuk saat hasil antropometri masih di luar normal tetapi dokter menangani anak tersebut.

Kondisi kesehatan yang dilaporkan orang tua tidak memicu penyesuaian menu otomatis; perubahan karena kondisi anak mengikuti catatan dokter. Identitas catatan, state pribadi, warning, dan error memakai ID, tanpa fallback nama. Detail keluaran dan contoh status tersedia pada [pemetaan pertumbuhan](../new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md).
