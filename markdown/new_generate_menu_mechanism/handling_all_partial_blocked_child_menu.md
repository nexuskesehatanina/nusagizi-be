# Rancangan penanganan anak yang terblokir saat generate menu

## Tujuan dan batas fase

Rancangan ini menangani hasil klinis dari AI Engine ketika sebagian atau semua anak tidak mendapat menu karena `need_catatan_dokter` atau `refer_urgent`. Status harus tetap dapat ditampilkan ketika pengguna melakukan fetch menu anak di lain waktu, bukan hanya dikirim sekali pada response generate.

Yang disimpan adalah **status terstruktur**, bukan pesan bebas dari AI. UI menampilkan pesan baku berdasarkan status:

- `need_catatan_dokter` → “Menu belum dibuat karena anak memerlukan catatan dokter.”
- `refer_urgent` → “Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan.”

Tidak perlu menyimpan pesan AI, notifikasi persisten, atau membuat pipeline baru pada fase ini.

## Kontrak AI yang menjadi dasar

Mengacu pada [MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md](file:///F:/Project/ProjectLomba/nusagizi_be/markdown/new_generate_menu_mechanism/MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md#L128-L188):

- HTTP `200` dapat berisi menu tujuh hari, hasil partial, atau all-blocked.
- Partial: setiap hari memiliki daftar `anak` penerima menu serta `catatan.anak_perlu_catatan_dokter` dan `catatan.anak_dirujuk`. Kumpulan anak dapat berbeda antarhari sesuai keputusan AI.
- All-blocked: root berisi `anak: []`, `catatan`, dan `pertumbuhan`, tanpa `hari`.
- `pertumbuhan` berkunci ID anak. Daftar blocker menggunakan ID anak; rujukan dari AI juga menyediakan pesan, tetapi pesan tersebut **tidak perlu dipersist**.
- Backend menggunakan hasil AI per hari dan tidak menghitung ulang masa berlaku catatan dokter.

## Schema database saat ini

1. [`child_nutrition_reports`](file:///F:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L297-L318) menyimpan konsumsi dan target nutrisi, dengan nilai nutrisi `NOT NULL` dan unique `(child_id, report_date)`. Jangan gunakan tabel ini untuk status blocker.
2. [`child_nutrition_recipes`](file:///F:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L341-L354) menghubungkan report dengan resep yang dikonsumsi; blocker bukan resep/konsumsi.
3. Folder migration saat ini tidak menyediakan tabel hasil blocker per anak/tanggal. Maka status perlu tabel baru terpisah agar dapat dibaca pada fetch berikutnya.
4. Tabel [`notifications`](file:///F:/Project/ProjectLomba/nusagizi_be/migrations/000011_add_reminder_notification_types.up.sql#L17-L29) bukan penyimpanan status: ia tidak memiliki `child_id`, tanggal menu, atau status terstruktur.

## Schema baru yang disarankan

Tambahkan migration `create_child_menu_statuses` dengan tabel `child_menu_statuses`:

```sql
CREATE TYPE child_menu_status AS ENUM (
    'menu_created',
    'need_catatan_dokter',
    'refer_urgent'
);

CREATE TABLE child_menu_statuses (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    child_id    UUID NOT NULL REFERENCES children(id) ON DELETE CASCADE,
    menu_date   DATE NOT NULL,
    status      child_menu_status NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (child_id, menu_date)
);

CREATE INDEX idx_child_menu_statuses_child_date
    ON child_menu_statuses(child_id, menu_date);
```

Catatan desain:

- `id` (dapat direferensikan sebagai `child_menu_status_id`) adalah identifier unik baris status.
- `child_id` adalah UUID internal backend, bukan ID fixture AI seperti `CH001`; mapping dilakukan dari request yang dikirim ke AI.
- `menu_date` merepresentasikan tanggal status menu harian yang bersangkutan.
- `generation_id` **tidak digunakan** karena query dan kebutuhan pengguna murni berbasis `(child_id, menu_date)`. Menghilangkan `generation_id` menyederhanakan lifecycle dan operasi selective replace menu.
- `menu_created` menandai anak/tanggal yang memang memperoleh menu. Dua status lain menyimpan blocker klinis (`need_catatan_dokter` dan `refer_urgent`).
- Jangan simpan `pesan` AI. API/UI memilih pesan baku berdasarkan kolom `status`.
- Unique `(child_id, menu_date)` memastikan satu anak tepat memiliki satu status aktif per tanggal (sejalan dengan `UNIQUE (child_id, report_date)` pada `child_nutrition_reports`).
- Generate ulang untuk tanggal yang sama langsung melakukan upsert (`ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status, updated_at = now()`), sehingga status blocker lama otomatis tertimpa ketika menu baru berhasil dibuat tanpa menyisakan data usang.

> Bila database/project tidak memakai PostgreSQL enum secara konsisten untuk status domain baru, gunakan `VARCHAR` dengan CHECK constraint. Pilih satu bentuk sesuai konvensi migration yang berjalan; jangan menambah kompleksitas lebih dari itu.

## Alur generate minimal

### 1. Parse dan validasi response AI

- `200` dengan `hari`: hasil penuh/partial.
- `200` tanpa `hari`, dengan `anak: []`, `catatan`, dan `pertumbuhan`: all-blocked.
- Tolak response malformed sebelum persistence.
- Cocokkan semua ID hasil AI dengan anak pada request berdasarkan ID, bukan nama.
- Untuk setiap tanggal dan anak request, pastikan hasilnya tepat satu: memperoleh menu, `need_catatan_dokter`, atau `refer_urgent`. Anak yang mendapat menu tidak boleh sekaligus diblokir pada tanggal yang sama.
- Jumlah anak antarhari tidak harus sama; validasi dilakukan per tanggal berdasarkan output AI.

### 2. Simpan menu dan status dalam satu transaksi

Untuk seluruh tanggal pada proses tujuh hari:

- Anak pada `hari[].anak`: simpan menu/report sesuai alur yang ada, lalu upsert status `menu_created`.
- ID pada `hari[].catatan.anak_perlu_catatan_dokter`: upsert status `need_catatan_dokter`.
- ID pada `hari[].catatan.anak_dirujuk`: upsert status `refer_urgent`.
- All-blocked tanpa `hari`: respons AI secara eksplisit membawa `meta` root (`tanggal_mulai` dan `total_hari`). Gunakan `meta.tanggal_mulai` dengan iterasi sebanyak `meta.total_hari` untuk mendapatkan seluruh tanggal rencana generate, lalu simpan status blocker yang sesuai (`need_catatan_dokter` untuk ID di `catatan.anak_perlu_catatan_dokter` dan `refer_urgent` untuk ID di `catatan.anak_dirujuk`) untuk masing-masing anak di seluruh tanggal tersebut.

Simpan seluruh operasi menu dan status anak dalam **satu database transaction (atomic)**. Jika salah satu operasi gagal (baik penyimpanan menu maupun status anak), seluruh transaksi di-rollback agar tidak ada data parsial atau inkonsistensi. Pada proses generate ulang/replacement, pembaruan menu dan penimpaan status pada rentang tanggal yang sama juga wajib dieksekusi dalam transaksi atomik tersebut.

### 3. Fetch menu dan laporan nutrisi anak per hari (Mekanisme LEFT JOIN)

Untuk membaca data menu/nutrisi harian anak secara efisien dan konsisten, backend menggunakan pendekatan **LEFT JOIN (1 kali round-trip query ke DB)** antara `child_menu_statuses` dan `child_nutrition_reports` berbasis composite key `(child_id, menu_date / report_date)`:

```sql
SELECT
    cms.status,
    cnr.id AS report_id,
    cnr.target_calories,
    cnr.target_protein,
    cnr.target_fat,
    cnr.target_carbohydrate,
    cnr.calories,
    cnr.protein,
    cnr.fat,
    cnr.carbohydrate
FROM child_menu_statuses cms
LEFT JOIN child_nutrition_reports cnr
    ON cnr.child_id = cms.child_id
    AND cnr.report_date = cms.menu_date
WHERE cms.child_id = $1
  AND cms.menu_date = $2;
```

#### Alur evaluasi hasil query di backend:

1. **Row tidak ditemukan (No Row / `pgx.ErrNoRows`):**
    - Belum pernah dilakukan generate menu untuk anak pada tanggal tersebut.
    - Kembalikan respons standar "belum ada menu/data" (pertahankan perilaku existing).

2. **Row ditemukan dengan `cms.status = 'menu_created'`:**
    - Karena penyimpanan menu dan status dilakukan dalam satu database transaction (atomic), baris `cnr` dijamin ada (not null).
    - Backend memetakan target dan konsumsi makro dari kolom `cnr.*`.
    - Lanjutkan fetch resep detail dari [`child_nutrition_recipes`](file:///F:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L341-L354) menggunakan `report_id`.
    - Kembalikan menu harian lengkap ke UI.

3. **Row ditemukan dengan `cms.status = 'need_catatan_dokter'`:**
    - Kolom `cnr.*` bernilai `NULL` (karena anak tidak dibuatkan menu/report).
    - Jangan melakukan query resep.
    - Kembalikan status blocker `need_catatan_dokter` beserta pesan baku:
      _"Menu belum dibuat karena anak memerlukan catatan dokter."_

4. **Row ditemukan dengan `cms.status = 'refer_urgent'`:**
    - Kolom `cnr.*` bernilai `NULL`.
    - Jangan melakukan query resep.
    - Kembalikan status blocker `refer_urgent` beserta pesan baku:
      _"Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan."_

#### Mengapa mekanisme ini lebih baik:

- **Efisien (1 Query):** Tidak perlu melakukan 2 kali query round-trip terpisah (cek status dulu baru fetch report). Status dan data gizi diperoleh sekaligus.
- **Konsisten:** Menghindari race condition antara pembacaan status dan data report.
- **Fleksibel:** Jika nantinya UI memerlukan data 7 hari sekaligus, query ini dengan mudah dapat diperluas menggunakan `WHERE cms.child_id = $1 AND cms.menu_date BETWEEN $2 AND $3` dalam 1 query batch.

## Mapping response AI Engine ke database

### Identitas anak: ID bukan nama

AI Engine mengembalikan field `id` pada tiap anak yang merupakan UUID internal backend — nilai yang sama persis dikirim saat request. Tidak ada konversi nama ke UUID; mapping langsung via `child.id` → `uuid.Parse()` ke `children.id`.

> **Catatan**: File seed seperti `new_output.json` dan `meals_2.json` menggunakan ID dummy `CH001`, `CH002`, dst. Pada produksi, nilai `id` adalah UUID backend sebenarnya.

### Struktur response partial (ada `hari[]`)

Setiap elemen `hari[]` memiliki:

```
hari[i]
├── meta.hari_ke          → offset hari (1-based); targetDate = startDate + (hari_ke - 1) hari
├── meta.tanggal          → string tanggal (hanya untuk referensi, tidak digunakan untuk kalkulasi)
├── anak[]                → anak yang MENDAPAT menu pada hari ini
│   ├── id                → UUID anak → child_id
│   ├── catatan_dokter    → jika aktif & ada target_harian, dipakai sebagai target gizi
│   ├── pertumbuhan.usia_bulan → usia dalam bulan (digunakan lookup AKG day_need.json jika tanpa catatan dokter)
│   └── menu.sesi + .selingan → detail menu → disimpan ke child_nutrition_recipes
└── catatan
    ├── anak_perlu_catatan_dokter: ["<child_id>", ...]
    └── anak_dirujuk: [{"id": "<child_id>", "pesan": [...]}]
```

#### Aturan Penentuan Target Nutrisi Harian (`target_calories`, `target_protein`, `target_fat`, `target_carbohydrate`):

Target nutrisi harian di [`child_nutrition_reports`](file:///F:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L299-L314) merepresentasikan **total kebutuhan nutrisi tubuh harian anak** (ceiling nutrisi per hari), bukan sekadar akumulasi target porsi makanan padat/sesi.

> **Catatan Penting terkait `sumDayTargets()`**:
> Fungsi legacy `sumDayTargets()` yang ada pada [`menu_service.go L382`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L382) (yang menjumlahkan target makro dari per-sesi menu AI) **sudah tidak relevan dan ditinggalkan**. Target harian tidak lagi dihitung dari akumulasi porsi menu AI, melainkan ditentukan langsung dari profil kebutuhan gizi harian anak:

1. **Prioritas 1 (Opsi C): Catatan Dokter Aktif (`catatan_dokter.target_harian`)**
   Jika anak memiliki `catatan_dokter != null` dan membawa objek `target_harian` (misalnya target kejar tumbuh), maka gunakan nilai spesifik dari dokter:
    - `target_calories` = `catatan_dokter.target_harian.energi`
    - `target_protein` = `catatan_dokter.target_harian.protein`
    - `target_fat` = `catatan_dokter.target_harian.lemak`
    - `target_carbohydrate` = `catatan_dokter.target_harian.karbo`

2. **Prioritas 2 (Opsi B): Standar AKG 2019 Penuh ([`seed/day_need.json`](file:///F:/Project/ProjectLomba/nusagizi_be/seed/day_need.json#L15-L21)) Berdasarkan Usia Bulan**
   Jika `catatan_dokter` bernilai `null` atau tidak memiliki `target_harian`, target gizi diambil dari standar AKG harian penuh sesuai kelompok usia anak (usia bulan dihitung dari tanggal lahir anak `child.date_of_birth` terhadap `menu_date`):

    | Rentang Usia              | Energi (`target_calories`) | Protein (`target_protein`) | Lemak (`target_fat`) | Karbohidrat (`target_carbohydrate`) |
    | :------------------------ | :------------------------- | :------------------------- | :------------------- | :---------------------------------- |
    | **0–5 bulan**             | 550 kkal                   | 9 g                        | 31 g                 | 59 g                                |
    | **6–11 bulan**            | 800 kkal                   | 15 g                       | 35 g                 | 105 g                               |
    | **12–47 bulan** (1–3 thn) | 1350 kkal                  | 20 g                       | 45 g                 | 215 g                               |
    | **48–83 bulan** (4–6 thn) | 1400 kkal                  | 25 g                       | 50 g                 | 220 g                               |

3. **Realisasi Konsumsi Awal:**
   Kolom konsumsi realisasi (`calories`, `protein`, `fat`, `carbohydrate`) diisi nilai default `0` saat generate menu (bertambah saat ibu mencatat konsumsi makan anak).

**Mapping per hari per anak:**

| Sumber Data                                                     | Target DB                                                                | Tabel                                            | Keterangan                                           |
| --------------------------------------------------------------- | ------------------------------------------------------------------------ | ------------------------------------------------ | ---------------------------------------------------- |
| `hari[i].meta.hari_ke`                                          | `report_date`, `menu_date`                                               | `child_nutrition_reports`, `child_menu_statuses` | `menu_date = startDate + (hari_ke-1)`                |
| `hari[i].anak[j].id`                                            | `child_id`                                                               | `child_nutrition_reports`, `child_menu_statuses` | UUID anak                                            |
| `catatan_dokter.target_harian` ATAU Standar AKG `day_need.json` | `target_calories`, `target_protein`, `target_fat`, `target_carbohydrate` | `child_nutrition_reports`                        | Target gizi harian (sesuai aturan prioritas di atas) |
| Inisialisasi awal generate                                      | `calories = 0`, `protein = 0`, `fat = 0`, `carbohydrate = 0`             | `child_nutrition_reports`                        | Belum ada konsumsi riil                              |
| `hari[i].anak[j].menu.sesi` + `.selingan`                       | Detail resep per slot                                                    | `child_nutrition_recipes`                        | Resep makan utama dan selingan                       |
| Anak hadir di `hari[i].anak[]`                                  | `status = 'menu_created'`                                                | `child_menu_statuses`                            | Menu berhasil dibuat                                 |
| `hari[i].catatan.anak_perlu_catatan_dokter[k]` (string ID)      | `status = 'need_catatan_dokter'`                                         | `child_menu_statuses`                            | Blocker catatan dokter                               |
| `hari[i].catatan.anak_dirujuk[k].id` (object)                   | `status = 'refer_urgent'`                                                | `child_menu_statuses`                            | Blocker rujukan faskes/dokter                        |

**Catatan penting struktur blocker:**

- `anak_perlu_catatan_dokter` → array of **string** (langsung ID anak).
- `anak_dirujuk` → array of **object** `{id, pesan}`. Gunakan `.id`, **abaikan `.pesan`**.
- Anak yang ada di `anak[]` TIDAK akan muncul di `catatan` blocker pada hari yang sama — keduanya mutually exclusive per hari per anak.

### Struktur response all-blocked (tidak ada `hari[]`)

```
{root}
├── meta.tanggal_mulai    → startDate untuk iterasi
├── meta.total_hari       → jumlah hari (umumnya 7)
├── anak: []              → kosong, tidak ada menu
├── catatan
│   ├── anak_perlu_catatan_dokter: ["<child_id>", ...]
│   └── anak_dirujuk: [{"id": "<child_id>", "pesan": [...]}]
└── pertumbuhan           → map keyed by child_id (tidak dipersist)
```

**Mapping all-blocked — iterasi manual tanggal:**

```
startDate = parse(meta.tanggal_mulai)
for offset := 0; offset < meta.total_hari; offset++ {
    targetDate = startDate + offset hari
    for each childID in catatan.anak_perlu_catatan_dokter:
        upsert child_menu_statuses(child_id, menu_date=targetDate, status='need_catatan_dokter')
    for each entry in catatan.anak_dirujuk:
        upsert child_menu_statuses(child_id=entry.id, menu_date=targetDate, status='refer_urgent')
}
```

Tidak ada `child_nutrition_reports` atau `child_nutrition_recipes` yang dibuat pada kasus all-blocked.

## Bentuk response generate

Response generate dapat tetap mengembalikan blocker untuk UX langsung setelah generate, tetapi **response bukan sumber kebenaran jangka panjang**. Fetch berikutnya harus membaca status tersimpan. Status persistensi tidak menyimpan pesan AI; baik response generate maupun endpoint fetch dapat membentuk pesan baku dari status.

## Perilaku HTTP backend minimum

- AI `200` dengan menu: simpan menu dan status per anak/tanggal, kembalikan hasil success/partial.
- AI `200` all-blocked: simpan status blocker; jangan membuat menu/report/resep; kembalikan outcome klinis normal.
- AI `422`: input/domain tidak valid, bukan timeout atau “AI unavailable”.
- AI `500`, timeout, atau network error: upstream failure; jangan menyimpan status/menu dari response gagal.

Tidak perlu retry kompleks, asynchronous job, event bus, notification pipeline, atau pelacakan generation ID.

## Checklist implementasi

- [x] Tambahkan migration tabel `child_menu_statuses` per `(child_id, menu_date)` dengan tiga status enum/varchar.
- [x] Validasi response penuh/partial/all-blocked sebelum persistence.
- [x] Cocokkan ID AI ke UUID anak backend melalui request.
- [x] Simpan status per anak/tanggal; jangan menyimpan pesan bebas.
- [x] Simpan menu dan status dalam satu database transaction (atomic rollback jika gagal).
- [x] Pastikan generate ulang melakukan upsert status pada `(child_id, menu_date)` yang sama.
- [x] Implementasikan fetch menu per hari via LEFT JOIN `child_menu_statuses` dan `child_nutrition_reports` beserta penanganan pesan baku blocker.
- [x] Implementasikan penentuan target nutrisi harian `child_nutrition_reports` sesuai aturan prioritas (Opsi C: Catatan Dokter `target_harian`, Opsi B: Standar AKG penuh `day_need.json`) dan hapus/tinggalkan fungsi legacy `sumDayTargets()`.
- [x] Jangan membuat `child_nutrition_reports` untuk blocker.
- [x] Bedakan AI `422` dari `500`/timeout/network.

---

## === improvement ===

Bagian ini mendokumentasikan serangkaian penyempurnaan desain dan pembersihan arsitektur berdasarkan evaluasi mendalam terhadap codebase, mencakup eliminasi auto-generate (lazy generation), standarisasi format response saat status terblokir (Endpoint 29 & Endpoint 38), serta perancangan HTTP response semantik untuk Endpoint Generate (`POST /menu/generate/from-child`).

### 1. Pencegahan Infinite Loop: Penghapusan Mekanisme Auto-Generate / Lazy Generation (`TriggerIfNeeded`)

#### Masalah pada Mekanisme Existing:

Pada [`child_nutrition_handler.go:L147-L153`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go#L147-L153), terdapat logika fallback otomatis:

```go
if errors.Is(err, repository.ErrNotFound) {
    if h.menuService != nil {
        isGenerating, _ := h.menuService.TriggerIfNeeded(c.Request.Context(), requester.ID)
        if isGenerating {
            c.JSON(http.StatusAccepted, gin.H{"status": "generating", "message": "menu sedang disiapkan oleh server"})
            return
        }
    }
    c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "today's nutrition report not found"}})
    return
}
```

Ketika seorang anak terblokir (`need_catatan_dokter` atau `refer_urgent`), `child_nutrition_reports` untuk anak tersebut sengaja **tidak dibuat**. Jika mekanisme `TriggerIfNeeded` dibiarkan aktif:

1. Setiap kali user/caregiver membuka halaman nutrisi anak, endpoint me-return `ErrNotFound` karena report memang tidak ada.
2. Handler mendeteksi `ErrNotFound` lalu memicu `TriggerIfNeeded` via background goroutine.
3. Menu di-generate ulang ke AI Engine, AI kembali memblokir anak, dan tetap tidak ada row report yang tercipta.
4. Terjadi **infinite retry loop** dan pemborosan kuota AI yang fatal setiap kali user membuka aplikasi.
5. Mekanisme lazy generation ini juga **tidak pernah ada dalam skenario bisnis/SRS**.

#### Solusi & Rincian Penghapusan (Dead Code Removal):

1. **Hapus fallback di Handler:**
   Pada [`child_nutrition_handler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go#L147-L153), hapus blok pemanggilan `TriggerIfNeeded` dan respons `202 Accepted`. Jika menu belum ada, kembalikan `404 Not Found` standar.
2. **Hapus method `TriggerIfNeeded`:**
   Hapus implementasi `func (s *MenuService) TriggerIfNeeded(...)` di [`menu_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L443-L465).
3. **Hapus method repository pendukung yang hanya dipakai oleh lazy generate:**
    - [`GetLastMenuGenerateDateByUserID`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/mother_profile_repository.go#L104-L125) pada `mother_profile_repository.go` beserta definisinya di repository interface.
4. **Alur Pembuatan Menu Baku:**
   Menu hanya dibuat melalui 2 jalur deterministik:
    - **Manual:** Melalui pemanggilan langsung `POST /menu/generate/from-child` (Endpoint 39) atau event pembuatan profil anak.
    - **Terjadwal (Cron):** Cron mingguan sistem.

---

### 2. Format Response Fetch saat Terblokir (Endpoint 29 & Endpoint 38)

Ketika status anak pada tanggal terkait adalah `need_catatan_dokter` atau `refer_urgent`, response fetch harus tetap memberikan status semantik dan pesan baku yang informatif tanpa memecah kontrak response di sisi client.

#### A. Endpoint 29: `GET /children/{child_id}/nutrition/today?date=YYYY-MM-DD` (POV Mother)

Menggunakan mekanisme **LEFT JOIN** antara `child_menu_statuses` dan `child_nutrition_reports`:

1. **Kasus 1: Belum Pernah Generate (Row `child_menu_statuses` tidak ditemukan)**
    - **HTTP Status:** `404 Not Found`
    - **Body:**
        ```json
        {
            "error": {
                "code": "NOT_FOUND",
                "message": "belum ada menu untuk tanggal ini"
            }
        }
        ```

2. **Kasus 2: Menu Berhasil Dibuat (`cms.status = 'menu_created'`)**
    - **HTTP Status:** `200 OK`
    - **Body:** Format existing tetap dipertahankan (seluruh data nutrisi aktual & target, kalkulasi status pencapaian gizi, detail menu resep, dan shopping list lengkap). Field tambahan `menu_status: "menu_created"` dan `message: null` disertakan untuk konsistensi.

3. **Kasus 3: Terblokir (`cms.status = 'need_catatan_dokter'` atau `'refer_urgent'`)**
    - **HTTP Status:** `200 OK` (Permintaan berhasil diproses; status klinis anak valid dan ditemukan).
    - **Body Semantik:**
        ```json
        {
            "id": null,
            "report_date": "2026-08-14",
            "menu_status": "need_catatan_dokter",
            "message": "Menu belum dibuat karena anak memerlukan catatan dokter.",
            "can_regenerate": false,
            "calories": 0,
            "target_calories": 0,
            "protein": 0,
            "target_protein": 0,
            "fat": 0,
            "target_fat": 0,
            "carbohydrate": 0,
            "target_carbohydrate": 0,
            "status": null,
            "menu": null,
            "shopping_list": []
        }
        ```
        > **Catatan Struktur:**
        >
        > - `menu_status`: Mengindikasikan status klinis menu (`need_catatan_dokter` / `refer_urgent`).
        > - `message`: Pesan baku UI yang langsung siap ditampilkan ke pengguna.
        > - `status`: Bernilai `null` (karena status pencapaian gizi seperti "Normal", "Kurang Optimal" hanya berlaku jika menu/laporan gizi sudah ada).
        > - `menu` bernilai `null` dan `shopping_list` berupa array kosong `[]`.

#### B. Endpoint 38: `GET /children/{child_id}/nutrition-reports/today/shopping?date=YYYY-MM-DD` (POV Caregiver)

1. **Kasus 1: Belum Pernah Generate (Row `child_menu_statuses` tidak ditemukan)**
    - **HTTP Status:** `200 OK`
    - **Body:**
        ```json
        {
            "menu_status": null,
            "message": null,
            "menu": null,
            "shopping_list": []
        }
        ```

2. **Kasus 2: Menu Berhasil Dibuat (`cms.status = 'menu_created'`)**
    - **HTTP Status:** `200 OK`
    - **Body:**
        ```json
        {
            "menu_status": "menu_created",
            "message": null,
            "menu": {
                "id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
                "created_at": "2026-08-14T07:00:00Z",
                "recipes": [ ... ]
            },
            "shopping_list": [ ... ]
        }
        ```

3. **Kasus 3: Terblokir (`cms.status = 'need_catatan_dokter'` atau `'refer_urgent'`)**
    - **HTTP Status:** `200 OK`
    - **Body Semantik:**
        ```json
        {
            "menu_status": "refer_urgent",
            "message": "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan.",
            "menu": null,
            "shopping_list": []
        }
        ```
        _(Caregiver langsung mengetahui bahwa tidak ada bahan belanja hari ini karena anak memerlukan tindakan rujukan dokter)._

---

### 3. HTTP Response dari Generate Endpoint (`POST /menu/generate/from-child`)

Endpoint generate menu harus mengembalikan status dan body yang secara semantik merefleksikan hasil generate: apakah semua anak berhasil dibuatkan menu, sebagian terblokir, atau semuanya terblokir.

#### A. Penentuan Kode Status HTTP:

- **Kasus Full Success:** **`201 Created`**
  Semua anak dalam keluarga berhasil dibuatkan menu lengkap 7 hari.
- **Kasus Partial Success:** **`200 OK`**
  Sebagian anak mendapat menu, sementara anak lainnya terblokir klinis. Kode `200 OK` digunakan (bukan `201`) karena tidak semua entitas menu berhasil tercipta, namun operasi bisnis keseluruhan selesai dengan sukses.
- **Kasus All-Blocked:** **`200 OK`** (Direkomendasikan) atau **`422 Unprocessable Entity`**
    - **Mengapa Direkomendasikan `200 OK`:**
      Dari kacamata sistem backend, proses klasifikasi klinis AI Engine berjalan sukses dan status blocker masing-masing anak **berhasil disimpan secara atomik ke database** (`child_menu_statuses`). Ini bukan kesalahan format input client (bukan `400`), bukan kegagalan server (bukan `500`), dan penggunaan `200 OK` mencegah HTTP client pada mobile app masuk ke blok exception / network error interceptor.
    - **Opsi Alternatif `422 Unprocessable Entity`:**
      Digunakan jika mobile client memang menghendaki response error non-2xx untuk trigger state error di UI generator.
    - **Keputusan Desain:** Standardisasikan ke **`200 OK`** dengan payload semantik berstatus `"all_blocked"`.

#### B. Format Response Body Semantik:

1. **Full Success (`201 Created`):**

```json
{
    "status": "created",
    "message": "7 hari menu berhasil di-generate untuk semua anak",
    "summary": {
        "total_children": 2,
        "success_count": 2,
        "blocked_count": 0
    },
    "details": {
        "menu_created": [
            {
                "child_id": "c1388147-3a13-43f9-ba8d-a417e29cb040",
                "child_name": "Alya"
            },
            {
                "child_id": "8e31fc57-faee-4613-8ae8-202a0a2df360",
                "child_name": "Budi"
            }
        ],
        "blocked": []
    }
}
```

2. **Partial Success (`200 OK`):**

```json
{
    "status": "partial_success",
    "message": "Menu berhasil dibuat untuk sebagian anak, sebagian anak memerlukan tindakan medis.",
    "summary": {
        "total_children": 2,
        "success_count": 1,
        "blocked_count": 1
    },
    "details": {
        "menu_created": [
            {
                "child_id": "c1388147-3a13-43f9-ba8d-a417e29cb040",
                "child_name": "Alya"
            }
        ],
        "blocked": [
            {
                "child_id": "8e31fc57-faee-4613-8ae8-202a0a2df360",
                "child_name": "Budi",
                "status": "need_catatan_dokter",
                "message": "Menu belum dibuat karena anak memerlukan catatan dokter."
            }
        ]
    }
}
```

3. **All-Blocked (`200 OK`):**

```json
{
    "status": "all_blocked",
    "message": "Seluruh anak memerlukan tindakan medis sebelum menu dapat dibuat.",
    "summary": {
        "total_children": 2,
        "success_count": 0,
        "blocked_count": 2
    },
    "details": {
        "menu_created": [],
        "blocked": [
            {
                "child_id": "c1388147-3a13-43f9-ba8d-a417e29cb040",
                "child_name": "Alya",
                "status": "need_catatan_dokter",
                "message": "Menu belum dibuat karena anak memerlukan catatan dokter."
            },
            {
                "child_id": "8e31fc57-faee-4613-8ae8-202a0a2df360",
                "child_name": "Budi",
                "status": "refer_urgent",
                "message": "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan."
            }
        ]
    }
}
```

#### C. Refactor Signature Service Go:

Signature method [`GenerateFromChild`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L44) diperbarui agar mengembalikan struct hasil generate, bukan sekadar `error`:

```go
type GenerateMenuChildDetail struct {
    ChildID   uuid.UUID `json:"child_id"`
    ChildName string    `json:"child_name"`
    Status    string    `json:"status,omitempty"`
    Message   string    `json:"message,omitempty"`
}

type GenerateMenuSummary struct {
    TotalChildren int `json:"total_children"`
    SuccessCount  int `json:"success_count"`
    BlockedCount  int `json:"blocked_count"`
}

type GenerateMenuResult struct {
    Status   string              `json:"status"` // "created" | "partial_success" | "all_blocked"
    Message  string              `json:"message"`
    Summary  GenerateMenuSummary `json:"summary"`
    Details  struct {
        MenuCreated []GenerateMenuChildDetail `json:"menu_created"`
        Blocked     []GenerateMenuChildDetail `json:"blocked"`
    } `json:"details"`
}

// Signature baru:
func (s *MenuService) GenerateFromChild(ctx context.Context, userID string, startDate time.Time) (*GenerateMenuResult, error)
```

---

### 4. Audit & Mitigasi Potensi Bug Integrasi AI Engine (Codebase Existing)

Berdasarkan audit mendalam terhadap alur eksekusi [`menu_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go) saat ini, ditemukan 3 potensi bug konkret yang dapat menggagalkan implementasi mekanisme blocker jika tidak dimitigasi secara eksplisit:

#### A. Bug 1 (Kritis): `catatanMap` Dikunci dengan Nama Anak, Bukan UUID Anak

- **Lokasi Codebase:** [`menu_service.go#L204`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L204)
- **Kode Saat Ini:**
    ```go
    catatanMap := make(map[string]menu.FoodEngineCatatanDokterInput)
    for _, c := range children {
        ...
        cid, _ := uuid.Parse(c.ID)
        if noteDetail, ok := activeNotes[cid]; ok && noteDetail != nil {
            catatanMap[c.Nama] = utils.MapMedicalDetailToAIInput(noteDetail) // BUG: Key adalah Nama anak
        }
    }
    ```
- **Masalah & Potensi Bug:**
    - Definisi kontrak AI pada [`menu_dto.go:L20-L24`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/models/menu/menu_dto.go#L20-L24) adalah `CatatanDokter map[string]FoodEngineCatatanDokterInput`.
    - Jika key map diisi dengan `c.Nama` (misal `"Alya"`), AI Engine yang mengekspektasikan UUID anak (`c.ID`) tidak akan dapat mencocokkan catatan dokter dengan profil anak yang bersangkutan.
    - Selain itu, jika terdapat anak dalam satu keluarga dengan nama identik/panggilan mirip, entri catatan dokter akan saling menimpa (overwrite).
- **Solusi Mitigasi:**
  Kunci map catatan dokter **harus selalu menggunakan UUID anak (`c.ID`)**:
    ```go
    catatanMap[c.ID] = utils.MapMedicalDetailToAIInput(noteDetail)
    ```

#### B. Bug 2 (Sedang/Kritis): Guard & Validasi Menolak Response Kasus All-Blocked

- **Lokasi Codebase:**
    - Guard kosong: [`menu_service.go#L99-L113`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L99-L113)
    - Validasi panjang hari: [`menu_service.go#L481-L483`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L481-L483)
- **Kode Saat Ini:**
    ```go
    if len(aiResponse.Hari) == 0 {
        err := errors.New("ai engine returned no menu data")
        // Langsung return error, penyimpanan DB tidak pernah dieksekusi!
        return err
    }
    if err := validateMenuResponse(aiResponse); err != nil { // len(aiResponse.Hari) != 7 -> ERROR
        return err
    }
    ```
- **Masalah & Potensi Bug:**
    - Pada skenario **All-Blocked** (semua anak membutuhkan tindakan dokter), AI Engine tidak menghasilkan menu makanan 7 hari (`len(aiResponse.Hari) == 0`).
    - Akibat guard di atas, alur eksekusi langsung melempar error `500` / `err` sebelum status blocker sempat disimpan ke tabel `child_menu_statuses`.
    - Status terblokir tidak pernah tercatat di database, dan client menerima respons error teknis alih-alih status semantik `all_blocked`.
- **Solusi Mitigasi:**
    - Periksa indikasi klinis blocker pada respon AI sebelum memvalidasi ketiadaan array menu.
    - Jika seluruh anak teridentifikasi berada dalam daftar blocker (`anak_perlu_catatan_dokter` atau `anak_dirujuk`), alur dialihkan untuk mencatat status blocker ke `child_menu_statuses` selama rentang 7 hari tersebut, lalu mengembalikan hasil `all_blocked` (`200 OK`) tanpa melempar error teknis.
    - Validasi kelengkapan 7 hari (`validateMenuResponse`) hanya diwajibkan jika terdapat anak yang statusnya berhasil dibuatkan menu (`success_count > 0`).

#### C. Bug 3 (Ringan/Pencegahan): Evaluasi Blocker pada `saveMenuResponse` Menggunakan Key Nama

- **Lokasi Codebase:** [`menu_service.go#L345-L355`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L345-L355) dan [`L367`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L367)
- **Kode Saat Ini:**
    ```go
    blocked := make(map[string]bool, len(hariPayload.Catatan.AnakPerluCatatanDokter))
    for _, nama := range hariPayload.Catatan.AnakPerluCatatanDokter {
        blocked[nama] = true
    }
    ...
    if blocked[child.Nama] || (len(child.Menu.Sesi) == 0 && len(child.Menu.Selingan) == 0) {
        skipped++
        continue
    }
    ```
- **Masalah & Potensi Bug:**
    - Pada rancangan status blocker berbasis `child_menu_statuses`, identifikasi anak harus mengacu pada `child_id` (UUID).
    - Pengecekan berbasis string nama rentan terhadap ketidakcocokan akibat whitespace, trailing spasi, atau perbedaan kapitalisasi antara response AI dan database.
    - Jika lookup blocker gagal mencocokkan, anak yang seharusnya terblokir justru akan dipaksakan masuk ke alur penyimpanan menu nutrisi, yang dapat memicu error validasi atau data korup.
- **Solusi Mitigasi:**
    - Standardisasikan pengecekan blocker menggunakan UUID anak (`child.ID`).
    - Sediakan normalisasi fallback case-insensitive untuk nama anak guna menjamin toleransi terhadap respon AI:
    ```go
    blockedID := make(map[string]bool)
    blockedName := make(map[string]bool)
    // Isi mapping dengan ID dan nama (lowercase & trimmed)
    if blockedID[child.ID] || blockedName[strings.ToLower(strings.TrimSpace(child.Nama))] {
        // Tangani sebagai anak terblokir
    }
    ```

#### D. Bug 4: False Notification pada `RunDailyMenuCron` saat Kondisi All-Blocked

- **Lokasi Codebase:** [`menu_service.go#L434-L439`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L434-L439)
- **Kode Saat Ini:**
    ```go
    if err := s.GenerateFromChild(ctx, profile.UserID, today); err != nil {
        slog.ErrorContext(ctx, "cron menu generation failed for mother", "user_id", profile.UserID, "error", err)
        continue
    }
    s.notifSvc.NotifyWeeklyMenuGeneratedAsync(profile.UserID)
    ```

##### 1. Akar Masalah

Pada dokumen rancangan ini, fungsi `GenerateFromChild` diubah _signature_-nya dari:

```go
// Lama
func (s *MenuService) GenerateFromChild(ctx context.Context, userID string, startDate time.Time) error

// Baru
func (s *MenuService) GenerateFromChild(ctx context.Context, userID string, startDate time.Time) (*GenerateMenuResult, error)
```

Di mana `result.Status` dapat bernilai salah satu dari 3 kondisi:

1. `"created"`: Seluruh anak berhasil dibuatkan menu.
2. `"partial_success"`: Sebagian anak berhasil dibuatkan menu, sebagian terblokir klinis.
3. `"all_blocked"`: Seluruh anak terblokir klinis (tidak ada menu makanan yang terbuat).

**Titik Cacatnya:**

- Saat kondisi **`all_blocked`**, AI Engine mengidentifikasi semua anak membutuhkan rujukan/catatan dokter. Ini adalah kondisi klinis yang valid, **bukan error teknis aplikasi** (`err == nil`).
- Karena `err == nil`, cron lama akan langsung mengeksekusi `NotifyWeeklyMenuGeneratedAsync`.
- Ibu dan _caregiver_ akan mendapatkan notifikasi:
    > _"📋 Menu Minggu Ini Siap! Menu makanan si kecil untuk 7 hari ke depan sudah selesai disiapkan. Yuk lihat menunya!"_
- Padahal kenyataannya: **Tidak ada satupun menu yang dibuat** karena semua anak terblokir klinis. Ini adalah **notifikasi palsu/menyesatkan (_false/misleading notification_)**.

##### 2. Solusinya Seperti Apa?

Solusinya sangat ringkas, semantik, dan **tidak overengineering** (menambahkan guard evaluasi pada hasil generate di cron):

**Logika Percabangan Cron:**  
Cron memeriksa `result.Summary.SuccessCount` atau status `result.Status`:

```go
// Di dalam loop RunDailyMenuCron:
result, err := s.GenerateFromChild(ctx, profile.UserID, today)
if err != nil {
    slog.ErrorContext(ctx, "cron menu generation failed for mother",
        "user_id", profile.UserID, "error", err)
    continue
}

// Hanya kirim notifikasi "Menu Siap" jika memang ada menu yang berhasil dibuat
if result.Summary.SuccessCount > 0 {
    s.notifSvc.NotifyWeeklyMenuGeneratedAsync(profile.UserID)
} else {
    slog.InfoContext(ctx, "cron menu generation skipped weekly menu notification: all children blocked",
        "user_id", profile.UserID, "blocked_count", result.Summary.BlockedCount)
}
```

##### 3. Bagaimana Nasib Notifikasi Ibu Saat `all_blocked` atau `partial_success`?

1. **Untuk Skenario `all_blocked`:**
    - Notifikasi _"Menu Siap"_ **tidak dikirim** (mencegah kebingungan pengguna).
    - Notifikasi blocker (_"⚠️ Catatan Dokter Diperlukan untuk si kecil [Nama]"_) **sudah otomatis dikirim** oleh alur internal `GenerateFromChild` melalui [`NotifyBlockedChildrenNeedDoctorNoteAsync`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go#L426-L457).
    - Hasilnya tepat: Ibu hanya menerima peringatan bahwa anak membutuhkan tindakan dokter, tanpa spam notifikasi menu baru.

2. **Untuk Skenario `partial_success`:**
    - `SuccessCount > 0`, sehingga notifikasi _"Menu Siap"_ **tetap dikirim** (karena ada anak yang menunya memang sudah siap).
    - Anak yang terblokir tetap mendapatkan notifikasi catatan dokter dari internal `GenerateFromChild`.

3. **Untuk Skenario `created` (Normal):**
    - Berjalan seperti biasa, notifikasi _"Menu Siap"_ dikirim ke ibu dan pengasuh.

#### E. Bug 5: False Notification kepada Caregiver pada Manual Generate (`menu_handler.go`)

- **Lokasi Codebase:** [`menu_handler.go#L41-L50`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/menu_handler.go#L41-L50)
- **Kode Saat Ini:**
    ```go
    err := h.menuService.GenerateFromChild(c.Request.Context(), requester.ID, startDate)
    if err == nil {
        if h.notifService != nil {
            uID := requester.ID
            go func() {
                ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
                defer cancel()
                _ = h.notifService.NotifyCaregiversWeeklyMenuGenerated(ctx, uID)
            }()
        }
        ...
    }
    ```
- **Masalah & Potensi Bug:**
    - Persis seperti kasus pada cron (`RunDailyMenuCron`), saat manual generate menghasilkan kondisi **`all_blocked`**, fungsi `GenerateFromChild` mengembalikan `err == nil` karena terblokir klinis adalah hasil normal bisnis, bukan error teknis.
    - Namun karena handler hanya mengecek `err == nil`, handler langsung memicu `NotifyCaregiversWeeklyMenuGenerated` ke semua caregiver:
        > _"📋 Menu Minggu Ini Siap! Menu makanan baru untuk si kecil sudah disiapkan oleh Bunda. Yuk cek daftar menunya!"_
    - Saat caregiver membuka aplikasi (Endpoint 38), tidak ada menu yang tersedia (`menu: null`, `shopping_list: []`). Ini menimbulkan kebingungan bagi pengasuh akibat notifikasi palsu (_false notification_).
- **Solusi Mitigasi:**
  Evaluasi return object `result` pada `menu_handler.go`. Notifikasi ke caregiver **hanya dikirimkan jika `result.Summary.SuccessCount > 0`**:
    ```go
    result, err := h.menuService.GenerateFromChild(c.Request.Context(), requester.ID, startDate)
    if err == nil {
        if result.Summary.SuccessCount > 0 && h.notifService != nil {
            uID := requester.ID
            go func() {
                ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
                defer cancel()
                _ = h.notifService.NotifyCaregiversWeeklyMenuGenerated(ctx, uID)
            }()
        }
        ...
    }
    ```

#### F. Bug 6: Potensi Nil-Pointer Dereference Panic pada `child_nutrition_service.go` (Endpoint 29)

- **Lokasi Codebase:** [`child_nutrition_service.go#L67-L76`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/child_nutrition_service.go#L67-L76)
- **Kode Saat Ini:**

    ```go
    resp, err := s.repo.GetTodayNutritionReport(ctx, childID, reportDate)
    if err != nil {
        return nil, err
    }

    isReused, _ := s.repo.IsReportReused(ctx, resp.ID)
    resp.CanRegenerate = !isReused

    if resp != nil {
        resp.Status = DetermineNutritionStatus(...)
        for i := range resp.Menu.Recipes { // <-- Potensi runtime PANIC jika Menu bernilai nil!
            resp.Menu.Recipes[i].ImageURL = utils.ResolvePublicPhotoURL(s.r2PublicURL, resp.Menu.Recipes[i].ImageURL)
        }
    }
    ```

- **Masalah & Potensi Bug:**
    - Pada spesifikasi Endpoint 29 saat anak terblokir (`need_catatan_dokter` / `refer_urgent`), `child_nutrition_reports` memang sengaja tidak dibuat, sehingga `resp.Menu` bernilai `nil` dan `resp.ID` adalah `nil` (atau zero-value).
    - Jika logika di atas tetap mengeksekusi `IsReportReused(resp.ID)` dan perulangan `resp.Menu.Recipes`, server backend akan mengalami **runtime panic: nil pointer dereference** atau error query database.
- **Solusi Mitigasi:**
  Berikan guard status blocker di service sebelum mengakses menu dan resep. Jika anak terblokir, langsung set `CanRegenerate = false` dan kembalikan response blocker semantik tanpa memproses resep atau status pencapaian nutrisi:
    ```go
    if resp.MenuStatus != "" && resp.MenuStatus != "menu_created" {
        resp.CanRegenerate = false
        return resp, nil
    }
    ```

#### G. Bug 7: Infinite Retry Loop pada `GenerateFromMedical` saat AI Mengembalikan Kondisi Blocker/All-Blocked

- **Lokasi Codebase:**
    - [`medical_service.go#L78-L102`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/medical_service.go#L78-L102)
    - [`menu_service.go#L165-L170`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L165-L170)
- **Kode Saat Ini:**
  Di `menu_service.go`:
    ```go
    func (s *MenuService) GenerateFromMedical(ctx context.Context, userID string) error {
        ...
        if len(aiResponse.Hari) == 0 {
            return errors.New("ai engine returned no menu data") // Mengembalikan error teknis!
        }
        ...
    ```
    Di `medical_service.go`:
    ```go
    for attempt := 1; attempt <= maxRetries; attempt++ {
        err := s.menuService.GenerateFromMedical(bgCtx, userID)
        if err == nil { return }
        time.Sleep(backoff) // Retry hingga 3 kali!
    }
    ```
- **Masalah & Potensi Bug:**
    - Ketika ibu mengunggah catatan dokter baru, `medical_service` memicu `GenerateFromMedical` di background dengan retry 3 kali (backoff 5 detik, 10 detik).
    - Jika anak ternyata oleh AI tetap dinilai memerlukan rujukan darurat RS (`refer_urgent`) atau terdapat anak lain yang all-blocked, AI mengembalikan respons all-blocked tanpa array `Hari`.
    - Karena `GenerateFromMedical` masih memakai guard lama `len(aiResponse.Hari) == 0 -> return error`, `medical_service` mengira ini kegagalan jaringan sementara dan **melakukan retry 3 kali berturut-turut** ke AI Engine.
    - Hal ini membuang kuota AI Engine dan status `refer_urgent` tidak pernah tersimpan ke database `child_menu_statuses`.
- **Solusi Mitigasi:**
    - Selaraskan alur `GenerateFromMedical` di `menu_service.go` agar menggunakan penanganan status blocker yang sama dengan `GenerateFromChild` (memproses all-blocked/partial tanpa melempar error teknis dan menyimpan status blocker ke `child_menu_statuses`).
    - Mengembalikan `nil` jika penyimpanan status blocker berhasil, sehingga retry loop pada `medical_service.go` berhenti secara normal.

---

### 5. Checklist Penyesuaian Terkait Improvement

- [x] Hapus pemanggilan `TriggerIfNeeded` dan respons 202 di [`child_nutrition_handler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go).
- [x] Hapus method `TriggerIfNeeded` di [`menu_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go).
- [x] Hapus method repository pendukung yang sudah usang (`GetLastMenuGenerateDateByUserID`) di [`mother_profile_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/mother_profile_repository.go) dan interfacenya.
- [x] Sesuaikan DTO & response fetch Endpoint 29 dan Endpoint 38 untuk menyertakan `menu_status` dan `message` saat terblokir.
- [x] Perbarui return type `GenerateFromChild` menjadi `(*GenerateMenuResult, error)` dan perbarui [`menu_handler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/menu_handler.go) agar mengembalikan response semantik (`created`, `partial_success`, `all_blocked`).
- [x] Perbaiki mapping `catatanMap` pada `buildEnvelopePayload` agar menggunakan key `c.ID` (UUID anak) bukan `c.Nama`.
- [x] Sesuaikan alur `GenerateFromChild` dan `validateMenuResponse` agar tidak melempar error teknis saat respons AI adalah kasus all-blocked (`Hari` kosong atau menu kosong untuk semua anak), melainkan memproses penyimpanan status blocker ke `child_menu_statuses`.
- [x] Perbarui evaluasi pengecekan blocker pada `saveMenuResponse` agar menggunakan key `child_id` (UUID) serta fallback nama yang dinormalisasi.
- [x] Sesuaikan pemanggilan `GenerateFromChild` di `RunDailyMenuCron` agar hanya memicu `NotifyWeeklyMenuGeneratedAsync` jika `result.Summary.SuccessCount > 0`.
- [x] Guard notifikasi caregiver di `menu_handler.go` agar `NotifyCaregiversWeeklyMenuGenerated` hanya dikirim jika `result.Summary.SuccessCount > 0`.
- [x] Berikan nil/status guard di `child_nutrition_service.go` (`GetTodayNutritionReport`) agar tidak mengeksekusi `IsReportReused` atau perulangan `resp.Menu.Recipes` saat menu anak berstatus blocker (`need_catatan_dokter` / `refer_urgent`).
- [x] Sinkronisasi alur `GenerateFromMedical` di `menu_service.go` dan `medical_service.go` agar memperlakukan status all-blocked/blocker sebagai hasil normal tanpa melempar error teknis, mencegah retry loop 3x sia-sia, dan menyimpan status blocker ke `child_menu_statuses`.

## Analisis: Bisakah status `menu_created` berbalik menjadi blocker saat re-generate?

Pertanyaan ini relevan dalam konteks desain upsert `child_menu_statuses`: apakah perlu logika khusus untuk menangani transisi `menu_created → need_catatan_dokter / refer_urgent` pada re-generate di rentang tanggal yang sama?

### Kesimpulan: Tidak Mungkin Terjadi dalam Praktik Normal

Transisi ini **secara by-design sangat tidak mungkin terjadi**, dengan alasan berikut:

#### 1. Catatan dokter aktif justru **mencegah** blocker, bukan menyebabkan

Mekanisme [`buildEnvelopePayload()`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go#L183) mengambil catatan dokter aktif (`end_date >= CURRENT_DATE`) via [`FetchActiveMedicalNotesByChildIDs()`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/medical_repository.go#L643) dan mengirimkannya ke AI bersama data anak.

Jika anak sudah memiliki catatan dokter aktif → catatan itu ikut dikirim ke AI → AI memiliki dasar klinis untuk membuat menu → anak **tidak masuk** ke `anak_perlu_catatan_dokter`.

Sebaliknya, jika anak berhasil di-generate normal pada generate pertama (artinya AI tidak menilai perlunya catatan dokter), re-generate pada rentang yang sama menggunakan data yang belum berubah → AI tidak akan tiba-tiba memblokir anak yang sama.

#### 2. Status `refer_urgent` belum diimplementasikan di model Go existing

Struct [`FoodEngineCatatan`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/models/menu/menu_dto.go#L111) saat ini hanya memiliki field:

```go
type FoodEngineCatatan struct {
    Peringatan             []string `json:"peringatan"`
    PeringatanKecukupan    []string `json:"peringatan_kecukupan"`
    AnakPerluCatatanDokter []string `json:"anak_perlu_catatan_dokter"`
}
```

Field `anak_dirujuk` (yang menghasilkan `refer_urgent`) belum ada. Ini perlu ditambahkan saat implementasi mekanisme `child_menu_statuses`.

#### 3. Edge case teoritis yang perlu diakui (bukan diabaikan)

Satu-satunya skenario di mana transisi ini bisa terjadi adalah pada **periode generate yang berbeda** (bukan re-generate pada rentang tanggal yang sama):

- **Generate minggu #1:** z-score berat anak normal → AI buat menu → `menu_created`
- Beberapa hari kemudian: ibu menginput data pengukuran baru, berat turun drastis, z-score masuk zona kritis
- **Generate cron minggu #2 (7 hari berikutnya):** data pertumbuhan terbaru ikut terkirim → AI menilai perlu rujukan → `refer_urgent`

Namun ini terjadi pada **tanggal yang berbeda**, sehingga upsert `(child_id, menu_date)` tidak akan bertabrakan dengan data minggu sebelumnya. Mekanisme upsert sudah menangani ini secara natural.

### Implikasi untuk Implementasi

Tidak perlu logika khusus untuk menangani transisi `menu_created → blocker`. Cukup **upsert status tanpa syarat** pada `(child_id, menu_date)`:

```sql
INSERT INTO child_menu_statuses (child_id, menu_date, status)
VALUES ($1, $2, $3)
ON CONFLICT (child_id, menu_date)
DO UPDATE SET status = EXCLUDED.status, updated_at = now();
```

Jika di masa mendatang ada kasus re-generate yang mengubah status, upsert ini sudah menanganinya secara otomatis tanpa perlu kode kondisional tambahan.

---
