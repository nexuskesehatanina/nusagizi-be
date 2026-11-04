# Rencana Penutupan Gap Integrasi Generate dan Recalculate Recipe

Pembaruan dokumentasi: **28 Oktober 2026 (WIB)**. Dokumen ini adalah rancangan pekerjaan; perubahan `.md` tidak membuktikan implementasi kode telah selesai. Acuan utama adalah [spesifikasi HTTP AI terbaru](endpoint_AI%20Engine_implementation_plan.md), [pemetaan status pertumbuhan](MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md), dan [rangkuman refactor](refactor_child_blocked.md).

## 1. Ruang lingkup dan perbedaan kontrak terbaru

Backend Go merakit payload AI dari database serta memeriksa kepemilikan anak; frontend tidak mengirim profil AI yang dipercaya mentah. Jalur reguler dan medis sama-sama memanggil `POST /api/v1/menu/generate`. Generate menghasilkan rencana penuh atau sebagian per anak/tanggal. Recalculate menghitung panduan untuk pilihan pengganti tanpa mengubah DB AI; mutasi DB Go mengikuti kontrak Endpoint 34.

| Bagian | Kontrak terbaru |
| :--- | :--- |
| `anak[].id` | Wajib mengandung karakter selain spasi, unik; produksi Go mengirim UUID database |
| `nama` anak | Tidak dikirim Go ke AI; payload lama yang masih mengirim nama diabaikan AI, bukan sumber identitas atau fallback |
| Map dokter generate | `catatan_dokter[id_anak]`; key sama persis dengan `anak[].id`, default `{}`, bukan `null` |
| Output identitas | Profil memakai `id`; pertumbuhan memakai `pertumbuhan.id`; nama anak tidak dikembalikan |
| Error pertumbuhan root | Map berkunci ID anak; daftar kebutuhan dokter dan rujukan juga memakai ID |
| Warning kecukupan | Awalan ID, bukan nama; nama tampilan tetap diambil backend dari metadata database |
| Sukses generate | Root `meta` dan `hari`, tanpa `error: null` |
| Nama domain lain | Nama dokter, bahan, resep, dan nama tampilan DB/frontend tetap ada sesuai domainnya |

Map nama bukan lagi kontrak yang perlu dipertimbangkan. Dua anak dengan nama tampilan sama tetap mempunyai ID berbeda, dan perubahan nama tidak mengubah relasi catatan dokter. Ketentuan ini berlaku juga untuk profil anak pada request recalculate.

## 2. Delapan gap yang perlu ditutup

### Gap 1 — Status terhalang harus dibaca per ID dan tanggal

| Status awal | Tanpa catatan yang berlaku | Catatan aktif pada tanggal menu |
| :--- | :--- | :--- |
| `plan` | Mendapat menu | Mendapat menu dengan target dokter |
| `plan_with_note` | Mendapat menu dengan catatan pertumbuhan | Mendapat menu dengan catatan pertumbuhan dan target dokter |
| `need_catatan_dokter` | Tidak ada pada `hari[].anak`; ID masuk `catatan.anak_perlu_catatan_dokter` | Mendapat menu; aksi efektif `plan_with_note` |
| `refer_urgent` | Tidak ada pada `hari[].anak`; `{id,pesan[]}` masuk `catatan.anak_dirujuk` | Mendapat menu; aksi efektif `plan_with_note` |

Periksa dua daftar pada setiap hari, bukan hanya hari pertama atau anak yang masih ada dalam menu. Anak yang mensyaratkan dokter tidak mendapat menu di luar durasi catatan; jangan memberikan fallback AKG untuk anak tersebut. Daftar dan jumlah anak dapat berubah antarhari. Menu anak lain yang sah tetap dapat disimpan.

Tindakan yang direncanakan:

- DTO terpisah untuk daftar rujukan, kebutuhan catatan dokter, kecukupan, dan output dokter.
- ID dicocokkan ke indeks request milik pengguna; nama tampilan diambil dari profil lokal, termasuk untuk anak yang tidak muncul dalam output.
- Hasil service/handler menerangkan cakupan serta alasan dan tanggal terhalang; rekomendasi flag `NEEDS_DOCTOR_NOTE` berbeda dari `REFERRED_URGENT`.
- Notifikasi dibedakan menurut alasan dan dideduplikasi per anak/periode/event, termasuk bila seluruh anak terhalang pada error root.
- `plan_with_note` dan kecukupan `kurang` tidak otomatis berarti anak terhalang.

### Gap 2 — Request, output dokter, dan profil perlu tipe yang berbeda

- Request generate: `catatan_dokter` adalah map ID; kosong diserialisasi `{}`.
- Output dokter per anak: objek atau `null`; jangan memakai pointer string.
- Recalculate: `catatan_dokter` per item adalah objek input dokter atau `null`, bukan map keluarga.
- DTO output dokter berbeda dari input karena nama field target/prioritas, progres, dan batas angka/string berbeda.
- DTO profil AI tidak menserialisasi nama tampilan; DTO pertumbuhan mempunyai `id`, bukan ketergantungan pada `nama`.
- ID kosong/duplikat dan key dokter yang tidak cocok harus ditangani sebagai input tidak valid. Go tidak boleh mengubah nama menjadi ID, mengoreksi key secara fuzzy, atau mengizinkan response UUID asing hanya karena dapat diparse.
- Hapus penggunaan field legacy dokter/`kondisi` dalam profil pada rancangan builder; nama lama diabaikan AI, tetapi larangan field dokter lama tetap berlaku.
- Target dokter HTTP tetap angka positif sesuai schema HTTP; string `AKG` di panduan CLI bukan dukungan otomatis pada endpoint HTTP.

### Gap 3 — Validasi lengkap berbeda dari kebijakan transaksi

Validasi sebelum mutasi database:

1. Tujuh hari dengan `hari_ke` unik 1–7 dan tanggal berurutan sesuai awal rencana; root metadata konsisten.
2. Setiap ID menu, rujukan, atau kebutuhan dokter berasal dari request dan berada di bawah pengguna yang benar.
3. `pertumbuhan.id` sama dengan ID profil; tidak ada ID duplikat atau overlap menu dan daftar terhalang pada tanggal yang sama.
4. Setiap anak request tercakup sebagai mendapat menu, perlu dokter, atau dirujuk pada setiap tanggal; anak hilang tanpa alasan adalah respons invalid.
5. Anak yang mendapat menu mempunyai key `sarapan`, `siang`, `malam`, `selingan_1`, `selingan_2`; jumlah lima saja tidak memadai.
6. `anak: []` sah bila seluruh anak terhalang hari itu dan pencatatan lengkap. Anak dengan menu kosong tanpa alasan bukan blokir klinis yang sah.

Partial klinis sesuai kontrak bukan data korup. Pilih kebijakan transaksi/recovery untuk kegagalan DB di tengah penyimpanan; transaksi per anak-hari tidak boleh didokumentasikan sebagai rollback seluruh keluarga. Marker keluarga dan notifikasi sukses mengikuti hasil commit nyata.

### Gap 4 — Identitas komponen selingan sudah disediakan engine

| Objek | Identitas |
| :--- | :--- |
| Selingan pertama/kedua | `id=s1` / `s2` |
| Komponen bahan | `slot=s1a-0`, `s1b-0`, `s2a-0` dan seterusnya; tidak ada `id` bahan tambahan |
| Pengganti komponen | `id=s1a-1`, `s1a-2`, `s1b-1` dan seterusnya |
| Sesi utama | Slot `karbo`, `protein`, `protein_tambahan`, `sayur`, `lemak` |

Identitas selingan bercakupan satu anak-hari/resep, boleh berulang pada konteks lain. Pertahankan slot dari AI; jangan memadatkan semua bahan menjadi `slot=selingan`, membuat primary global dari `s1`, atau menciptakan identitas sintetis baru tanpa kebutuhan.

Semua bahan utama selingan digunakan bersamaan. Priority alternatif berlaku pada komponen asal, bukan untuk menyembunyikan bahan utama lainnya. Audit deduplikasi resep yang dapat menghilangkan kode bahan sama pada komponen berbeda, penyimpanan gram asli/alternatif, dan shopping list yang harus menampilkan seluruh komponen aktif. Migration tidak otomatis diperlukan hanya untuk mengganti identitas yang telah disediakan engine; kebutuhan snapshot/status/nutrisi per bahan dianalisis terpisah.

Kode slot selingan baru belum masuk enum slot recalculate saat review. Jangan menganggap penambahan identitas selingan otomatis memberi dukungan penggantian selingan pada endpoint tersebut.

### Gap 5 — Target dan data nutrisi belum boleh disamakan

Ambil target harian dari `child.Kebutuhan`, bukan jumlah target sesi ditambah makro selingan, dan bukan jumlah resep tersimpan. Pisahkan kebutuhan, kecukupan menu rencana, serta konsumsi aktual berbasis `portions_consumed`.

Snapshot format sebelumnya memperlihatkan perbedaan makro sesi dan jumlah nutrisi bahan; audit angka selengkapnya tersedia pada [dokumen refactor](refactor_child_blocked.md#35-ada-ketidakkonsistenan-angka-yang-perlu-ditelusuri-ke-ai-engine). Temuan itu belum membuktikan penyebab rumus engine dan perlu diperiksa ulang pada output kontrak terbaru.

Simpan gram dan data bahan yang diperlukan untuk merakit recalculate dari sumber terpercaya. Jangan mengambil gram presisi dari satuan tampilan yang dibulatkan, menebak nutrisi per bahan, atau menawarkan alternatif dengan gram nol sebagai pilihan aktif. Status kecukupan `kurang` adalah warning, bukan pengganti status kelayakan menu.

### Gap 6 — Riwayat, cakupan, dan catatan dokter harus aman

- Pertahankan report reuse dan slot yang sudah dikonsumsi; lepaskan relasi resep yang diganti, lalu hapus hanya orphan yang benar-benar tidak direferensikan report lain.
- Jangan menghapus riwayat anak hanya karena tidak ada pada output baru. Tentukan penandaan menu lama pada tanggal terhalang agar tidak dianggap rekomendasi baru yang telah lolos.
- Anak terhalang tanpa report baru tetap perlu status yang dapat dibaca frontend; pilih penyimpanan status/snapshot yang sesuai.
- Gagal query catatan dokter tidak sama dengan tidak ada catatan. Pemilihan catatan mengikuti rentang rencana dan aturan konflik beberapa catatan per ID.
- `last_menu_generate_date` keluarga bukan jaminan cakupan tujuh hari semua anak. Event dokter harus dapat memperbaiki cakupan sebelum tujuh hari berlalu.
- Gunakan tanggal bisnis WIB, proses profil tanpa marker, retry selektif, dan idempotensi/proteksi konkurensi.

### Gap 7 — Kontrak error generate dan recalculate berbeda

| Kondisi | HTTP AI | Tindakan Go yang direncanakan |
| :--- | :--- | :--- |
| Generate penuh/sebagian | `200` | Validasi `meta/hari`, cakupan menu dan dua daftar terhalang per tanggal |
| Semua terhalang pada gerbang awal | `422` | Parse root `error`, `pertumbuhan` berkunci ID, dan daftar terkait; tanpa `hari` |
| Schema/domain input gagal | `422` | Bedakan `detail` schema dan `error` domain; jangan otomatis dianggap semua terhalang |
| Pemeriksaan akhir atau internal generate gagal | `500` | Tanpa menu yang boleh disimpan |
| Recalculate batch dengan galat domain item | `200` | Parse setiap `hasil` dan korelasikan `request_id`; mutasi Go mengikuti atomicity Endpoint 34 |
| Recalculate schema/batch invalid | `422` | Tidak ada item yang diproses |
| Recalculate internal gagal | `500` | Gagalkan request; jangan menyimpan panduan sebagian yang ambigu |

Gunakan typed error; semua non-2xx tidak boleh diratakan sebagai AI tidak tersedia. Mapping HTTP backend perlu ditetapkan dan didokumentasikan terpisah dari HTTP internal. Jangan membocorkan raw body internal atau menuduh frontend salah mengirim profil AI yang sebenarnya dirakit oleh Go.

### Gap 8 — Dokumen, fixture, dan batas input pendukung

- Sinkronkan [rencana generate](new_generate_mechanism_plan.md), panduan AI, Endpoint 39/34, cron, dan notifikasi; gunakan spesifikasi utama sebagai satu kontrak aktif.
- Fixture ID-only harus dihasilkan ulang dari engine bersama request pasangannya. `new_output.json` bernama/slot generik adalah snapshot format sebelumnya, bukan fixture sukses kontrak terbaru.
- `CH002` adalah contoh ID engine. Produksi memakai UUID DB; fixture integrasi harus memetakan semua ID secara konsisten pada profil, key dokter, pertumbuhan, error, dan daftar terhalang.
- Nama dokter, bahan, dan resep bukan identitas anak; jangan menghapusnya dalam migrasi dokumentasi.
- `bahan_sendiri`, `milk_formula`, dan `medicine` tetap **HOLD** pada kontrak generate utama sampai ada perencanaan tersendiri; jangan menyisipkan field pendukung berdasarkan asumsi.

## 3. Recalculate Recipe batch

### 3.1. Akses dan endpoint

AI internal tetap **`POST /api/v1/menu/recalculate-recipe`**: path singular, bentuk payload/result batch. Nama kelas `RecalculateRecipesRequest` tidak mengubah URL. Route frontend tetap mengikuti Endpoint 34, bukan membuka endpoint AI langsung kepada publik.

Backend mengambil sesi aktif, profil ID-only, alternatif, gram, tanggal menu, dan catatan dokter dari DB milik pengguna. Kepemilikan, relasi report-resep, status konsumsi, dan prioritas divalidasi ulang sebelum mutasi.

### 3.2. Bentuk payload dan response

Contoh berikut memperlihatkan envelope dan satu item minimum secara ringkas, bukan fixture numerik lengkap untuk pengujian menu:

```json
{
  "resep": [
    {
      "request_id": "report-slot-preview-1",
      "sesi": {
        "bahan": [
          { "slot": "karbo", "kode": "AR001", "nama": "Beras", "gram_mentah": 25.0, "gram_matang": 50.0 }
        ],
        "makro": { "energi": { "target": 315.0 } }
      },
      "anak": { "id": "CH002", "sex": "girls", "usia_bulan": 36, "berat_kg": 10.0, "panjang_cm": 88.0, "alergi": [] },
      "catatan_dokter": null,
      "tanggal_sesi": "2026-10-22",
      "slot": "karbo",
      "kode_pengganti": "BR030",
      "gram_mentah_pengganti": 63.0,
      "gram_matang_pengganti": 69.3
    }
  ]
}
```

`resep` wajib 1–5 item; `request_id` unik per batch. `catatan_dokter` per item boleh objek atau `null`; bila memakai catatan, isinya mengikuti DTO input dokter lengkap, bukan teks bebas. Profil anak tidak mempunyai nama. Contoh `nama` pada bahan adalah nama bahan, bukan nama anak.

Bentuk hasil:

```json
{
  "hasil": [
    {
      "request_id": "report-slot-preview-1",
      "error": "Contoh galat domain pada item ini"
    }
  ]
}
```

Item sukses membawa `panduan_masak`; item gagal domain membawa `error`. Cocokkan seluruh `request_id`, jangan mengandalkan urutan saja. ID hasil hilang/asing/duplikat, panduan invalid, atau galat item harus ditangani sebelum repository dipanggil. Atomisitas pilihan Endpoint 34 tetap mengikuti [rencana Endpoint 34](../../endpoint_34_implementation_plan.md), meskipun AI dapat mengembalikan hasil batch campuran.

### 3.3. Instruksi dan dukungan slot

Frontend tidak mengganti placeholder bahan secara ad-hoc untuk mensimulasikan resep baru. Panduan pengganti diperoleh melalui AI agar takaran/cara masak sesuai konteks. Kontrak slot recalculate saat review: `karbo`, `protein`, `protein_tambahan`, `sayur`, `lemak`; tambahan dukungan `s1a-0` dan komponen selingan memerlukan keputusan/schema AI, bukan perubahan dokumentasi enum sepihak.

## 4. Kebijakan yang masih terbuka

| Keputusan | Ketentuan yang sudah pasti / pekerjaan berikutnya |
| :--- | :--- |
| Hasil parsial backend | Pertahankan menu valid anak lain; tentukan field dan HTTP sukses parsial, berbeda dari gagal simpan DB |
| Transaksi/recovery | Jangan menjanjikan rollback global jika commit masih per anak-hari |
| Marker dan status terhalang | Cakupan per anak/tanggal harus dapat ditelusuri; marker keluarga tidak cukup |
| Menu lama dan snapshot | Riwayat konsumsi tetap; status rekomendasi aktif dan asal angka setelah mutasi harus jelas |
| Beberapa catatan dokter per ID | Kontrak hanya satu catatan per ID; tetapkan pemilihan/penolakan konflik |
| Sumber nutrisi konsisten | Telusuri perbedaan makro/bahan/kecukupan dan hasilkan ulang fixture; jangan koreksi angka diam-diam |
| Dukungan selingan di recalculate | Tetap ikuti enum slot saat ini sampai kontrak AI diperluas secara eksplisit |
| Route medis manual | Bedakan rancangan route dari service event yang sudah ada; kebutuhan route manual tetap diputuskan produk |

ID-keyed mapping, penghapusan nama dari JSON AI, kelengkapan lima slot bagi anak yang mendapat menu, serta objek dokter request/output bukan lagi pertanyaan terbuka.

## 5. Tahapan implementasi berikutnya

1. **Kontrak dan fixture:** validasi ID-only, key dokter, `pertumbuhan.id`, warning ID, selingan unik per komponen, root success/error; hasilkan fixture berpasangan.
2. **DTO/client/validator:** pemodelan data dokter dan kecukupan, typed error, ownership, cakupan per hari; tidak ada fallback nama atau menu buatan.
3. **Data dan persistence:** target dari kebutuhan, perbaikan angka dengan AI, simpan gram/komponen/snapshot, proteksi konsumsi/reuse/resep bersama, hasil commit/recovery yang jujur.
4. **Read API dan event:** status anak terhalang tanpa report baru, nama tampilan lokal, notifikasi, WIB, marker/cakupan, retry selektif dan idempotensi.
5. **Recalculate dan verifikasi:** payload batch dari data terpercaya, dukungan slot sesuai schema, atomicity Endpoint 34, regression dan integration test status penuh/sebagian/error serta metadata round-trip.

Daftar pengujian terperinci tersedia pada [matriks refactor](refactor_child_blocked.md#7-matriks-verifikasi-yang-harus-ditambahkan-saat-implementasi). Dokumen ini tidak mengubah kode Go/Python, seed JSON, migration SQL, atau route.
