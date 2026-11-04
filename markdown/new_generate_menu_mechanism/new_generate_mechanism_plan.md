# Rancangan: Jalur Generate Menu Backend (v18)

> **Pembaruan dokumentasi (28 Oktober 2026):** Profil AI tanpa nama, catatan dokter berkunci ID, `pertumbuhan.id`, dan identitas komponen selingan mengikuti [spesifikasi terbaru](endpoint_AI%20Engine_implementation_plan.md) dan [pemetaan status](MAPPING_OUTPUT_STATUS_PERTUMBUHAN.md). Semua kode di dokumen ini adalah rancangan/pseudocode, bukan bukti bahwa perubahan telah diterapkan. Daftar pekerjaan dan temuan snapshot lama tersedia di [refactor_child_blocked.md](refactor_child_blocked.md).

> [!NOTE]
> Versi 18 — Penyesuaian kontrak:
>
> 1. **Cakupan keluarga**: Kedua jalur mengirim seluruh anak yang memenuhi syarat beserta catatan dokter relevan. Hasil dapat sebagian per anak dan tanggal; marker keluarga bukan bukti semua anak mendapat tujuh hari menu.
> 2. **Identitas ID**: `anak[].id` wajib, tidak kosong, dan unik. Map dokter memakai ID yang sama persis. `nama` lama diabaikan AI; output profil/pertumbuhan tidak mengembalikan nama.
> 3. **Penyimpanan aman**: Lepaskan relasi resep yang diganti dan hapus hanya resep yang tidak lagi direferensikan; pertahankan konsumsi dan report reuse.
> 4. **Slot makan dan komponen berbeda**: Lima slot makan wajib hanya untuk anak yang mendapat menu. Selingan memiliki `id=s1/s2`, slot bahan `s1a-0` dan seterusnya, serta ID alternatif komponen.
>
> **Status**: Rancangan dokumentasi diselaraskan; kebijakan transaksi/cakupan, masalah angka, dan implementasi kode tetap diaudit melalui dokumen refactor. Perubahan dokumen ini tidak mengubah kode, JSON, SQL, atau route.

---

## 1. Keputusan Arsitektur & Aturan Domain

### 1.1 Keputusan Pokok (Final)

| Poin                        | Keputusan                                                                                                                                            |
| --------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Endpoint Lama**           | `POST /menu/generate` → **DIHAPUS**                                                                                                                  |
| **Endpoint 1 Baru**         | `POST /menu/generate/from-child` — fetch seluruh profil anak milik ibu dari DB secara otomatis (Full Replace)                                        |
| **Jalur 2 Medis**           | `GenerateFromMedical()` dipicu event catatan dokter; `POST /menu/generate/from-medical` merupakan rancangan route manual, belum bukti route terdaftar |
| **Autentikasi Go Backend**  | **Wajib JWT Auth Header** (`Authorization: Bearer <token>`) di kedua endpoint                                                                        |
| **Hubungan antar endpoint** | **Independen** — tidak digabungkan, beda skenario                                                                                                    |

### 1.1.1 Detail Penyesuaian & Mitigasi Gap Integrasi (Selaras dengan Dokumen Sistem)

Berikut adalah rincian lengkap mitigasi dari evaluasi lintas dokumen (_gap review_) yang wajib diterapkan dalam arsitektur Backend Go:

1. **Penanganan Anak Terhalang Per Tanggal**:
    - **Mekanisme**: Respons `200` dapat berisi `hari[].catatan.anak_perlu_catatan_dokter: []string` dan `anak_dirujuk: [{id, pesan[]}]`. Anak terhalang tidak ada pada `hari[].anak`; anak lain tetap mendapat menu.
    - **Aksi Go**: Cocokkan ID terhadap request dan kepemilikan; simpan menu yang valid, terangkan alasan/tanggal yang terhalang, dan resolve nama tampilan dari metadata DB lokal. Bedakan kebutuhan catatan dokter dan rujukan; jangan menganggap `plan_with_note` selalu terhalang.
    - **Semua terhalang di gerbang awal**: AI mengembalikan `422` tanpa `hari`; baca `error`, `pertumbuhan` berkunci ID, dan daftar terhalang pada root. Kegagalan pemeriksaan akhir memakai `500`, bukan `200` domain error recalculate.

2. **Konsistensi Struktur & Nullability Field `catatan_dokter`**:
    - **Keputusan**: Root request generate `catatan_dokter` berupa map ID dan default `{}`, bukan `null`. Output per anak boleh berupa objek atau `null`.
    - **Aksi Go**: Gunakan map ID untuk request generate, dan DTO output dokter nullable yang terpisah; jangan memakai pointer string untuk objek dokter.

3. **Validasi Kelengkapan Response AI & Kebijakan Partial Persistence**:
    - **Mekanisme**: Mencegah penyimpanan data parsial atau korup dari AI Engine.
    - **Aksi Go**: Validasi tujuh hari/tanggal unik, ID/`pertumbuhan.id`, kepemilikan, dan lima slot wajib untuk setiap anak yang mendapat menu. Anak yang hilang harus mempunyai alasan pada daftar terhalang tanggal tersebut; `anak: []` boleh bila semua terhalang hari itu. Validasi sebelum mutasi. Hasil klinis sebagian yang sah berbeda dari respons rusak atau DB gagal; batas transaksi/recovery harus ditetapkan, tidak otomatis rollback seluruh keluarga karena satu anak terhalang.

4. **Keamanan Penghapusan Resep (_Safe Recipe Deletion_)**:
    - **Prinsip**: Saat proses regenerasi menu, **hindari penghapusan fisik record master tabel `recipes` (`DELETE FROM recipes`)** secara sembarangan karena dapat merusak integritas data riwayat menu lama (_active history_) atau menghapus resep yang sedang direferensikan oleh anak lain dalam satu keluarga.
    - **Aksi Go**: Cukup lakukan **pemutusan relasi pada tabel penghubung (_junction table_ / `menu_items` atau `child_nutrition_recipes`)**. Pastikan resep terikat secara unik per instance riwayat aktif (`menu_history_id`).

5. **Klarifikasi Scope Fitur Input Pendukung**:
    - **Status**: Fitur input pendukung seperti `bahan_sendiri`, `milk_formula`, dan `medicine` untuk sementara **[HOLD / DITUNDA]** pengembangannya sampai ada arahan atau perencanaan modul lanjutan yang definitif.

---

### 1.2 Aturan Domain Gizi & Keputusan Desain Payload (_Side-by-Side Envelope_)

Terdapat aturan ketat dalam domain gizi `nusagizi_ai` ([validasi_input.py](file:///f:/Project/ProjectLomba/nusagizi_ai/mpasi/validasi_input.py)):

> ⚠️ **Aturan Domain**: Data resep dokter **DILARANG KERAS** disisipkan/ditempelkan ke dalam objek profil anak. Objek anak diwajibkan murni merepresentasikan data fisik dan pertumbuhan anak. Jika ada field dokter di dalam profil anak, validator domain FastAPI akan melempar galat penolakan HTTP `422`.

Oleh karena itu, satu-satunya format yang sah, konsisten, dan memenuhi kebutuhan arsitektur terpadu adalah **Pola Side-by-Side Envelope**:

- Di tingkat root payload JSON, terdapat key **`anak`** (daftar profil anak) dan key **`catatan_dokter`** (kamus instruksi medis per ID anak).
- Keduanya dikirim bersamaan dalam satu request body tanpa mencampuradukkan struktur internal masing-masing.

Identitas yang digunakan pada semua jalur, termasuk recalculate:

- `id` wajib mengandung karakter selain spasi dan unik antar anak. Produksi Go mengirim UUID database, bukan mengubah UUID menjadi kode contoh `CH002`.
- Key `catatan_dokter` harus sama persis dengan `anak[].id`; tidak ada fallback nama atau pencocokan fuzzy. `nama` dari payload lama dibuang, sedangkan field dokter/`kondisi` lama dalam profil tetap ditolak.
- Output `hari[].anak[].id` dan `pertumbuhan.id` memakai ID yang sama; error root `pertumbuhan` berkunci ID, dan awalan warning kecukupan memakai ID.
- Nama anak hanya metadata tampilan backend/frontend dari database. Nama dokter, nama bahan, dan nama resep tetap dipertahankan sesuai domainnya.
- Sukses generate hanya memiliki root `meta` dan `hari`, tanpa `error: null`. Snapshot lama yang masih memuat nama bukan fixture sukses kontrak baru.

### 1.3 Identitas komponen selingan

| Objek | Identitas dari engine | Cakupan |
| :--- | :--- | :--- |
| Selingan pertama/kedua | `id=s1` / `s2` | Satu anak-hari |
| Bahan utama selingan | `slot=s1a-0`, `s1b-0`, `s2a-0` dan seterusnya; tanpa field `id` tambahan pada bahan | Satu komponen resep selingan |
| Pengganti komponen | `id=s1a-1`, `s1a-2`, `s1b-1` dan seterusnya | Alternatif komponen asal |
| Bahan sesi utama | `slot=karbo`, `protein`, `protein_tambahan`, `sayur`, `lemak` | Satu resep sesi utama |

Pertahankan slot/ID komponen dari engine. Identitas ini boleh berulang pada anak atau hari lain; jangan membuatnya global atau menggantinya dengan slot generik `selingan`. Seluruh bahan utama merupakan komponen simultan, bukan alternatif satu sama lain. Tidak diperlukan identitas sintetis/migration baru hanya untuk menggantikan identitas yang sudah disediakan engine. Audit deduplikasi bahan yang sama pada komponen berbeda, penyimpanan gram, dan keterkaitan alternatif dengan komponen asal.

Kontrak recalculate saat ini menerima slot bahan sesi utama, bukan otomatis seluruh kode selingan `s1a-0`; dukungan penggantian selingan harus mengikuti batas schema AI.

```mermaid
graph TD
    subgraph Client [Backend Go / nusagizi_be]
        REQ[1 Single JSON Request Body]
    end

    subgraph Payload [Struktur Payload Terpadu]
        A[Key: anak] -->|Array Profil Murni| AN[CH001, CH002]
        D[Key: catatan_dokter] -->|Map ID Anak ke Resep| CD[Resep CH002 Dr. Sp.A]
    end

    subgraph API [FastAPI main.py]
        VAL[Pydantic Validation schemas.py]
        ADP[In-Memory Engine Adapter buat_menu.py]
    end

    subgraph Output [Response 7 Hari]
        M[Output per hari sesuai kontrak ID terbaru]
    end

    REQ --> Payload
    Payload --> VAL
    VAL --> ADP
    ADP --> Output
```

---

## 2. Endpoint 1: `POST /menu/generate/from-child`

### 2.1 Konsep & Skenario

Endpoint ini adalah **penerus langsung dari endpoint lama** (`/menu/generate`):

- **Di-protect oleh Middleware JWT** (`authMiddleware`): Backend Go secara otomatis mengekstrak `user_id` dari token JWT claims (`c.GetString("userID")`).
- Mekanisme pengambilan data dari DB **identik** dengan yang sudah ada di [`getChildrenDataForMenu()`](../../internal/services/menu_service.go#L233) — melakukan batch query ke tabel-tabel berikut:

| Query                       | Tabel                     | Keterangan                             |
| --------------------------- | ------------------------- | -------------------------------------- |
| `FetchChildren()`           | `children`                | Semua anak aktif milik mother          |
| `FetchAllergies()`          | `child_allergy_profiles`  | Alergi per anak (batch)                |
| `FetchGrowthHistory()`      | `child_growth_reports`    | Riwayat berat 4 terbaru per anak       |
| `FetchActiveMedicalNotes()` | `medical_notes`           | Medical note aktif terbaru per anak    |
| `FetchNutritionTargets()`   | `daily_nutrition_targets` | Target kalori/protein dari note dokter |

Setelah semua data terkumpul, dirakit menjadi payload envelope (`GenerateMenuRequest`):

- Key `anak`: daftar profil fisik murni seluruh anak.
- Key `catatan_dokter`: map instruksi dokter aktif untuk anak yang memilikinya (jika tidak ada anak dengan catatan dokter aktif, bernilai `{}`).
  Lalu dikirim ke AI Engine.

### 2.2 Strategi Query Database Backend (`nusagizi_be`) & Pencegahan Masalah Performa (N+1)

Kekhawatiran dalam arsitektur database relasional adalah: _apakah menggabungkan data dari tabel anak dan tabel catatan dokter akan memicu query terpisah satu per satu yang boros resource dan latency?_

Backend Go **tidak boleh menggunakan pola N+1 query**:

#### A. Masalah: Pola N+1 Query (Anti-Pattern / Dilarang)

Jika backend Go melakukan iterasi query per anak:

```sql
-- Query 1: Ambil semua profil anak
SELECT * FROM children WHERE mother_profile_id = ?;

-- Query 2..N: Ambil catatan dokter per anak (dieksekusi N kali!)
SELECT * FROM medical_notes WHERE child_id = ?;
...
```

Pola ini membebani koneksi DB (misal 5 anak = 6 kali round-trip network & execution). ❌

#### B. Dua Opsi Solusi yang Bersih & Cepat di Go

1. **Opsi 1: Query dengan `LEFT JOIN` (rancangan)**
   Backend Go dapat menjalankan **1 kali query saja** menggunakan `LEFT JOIN` (karena catatan dokter bersifat opsional; anak sehat tidak memiliki catatan dokter aktif):

    ```sql
    SELECT
        c.id, c.name, c.sex, c.birth_date,
        gr.weight_kg, gr.height_cm, gr.head_circ_cm,
        mn.doctor_name, mn.str_number, mn.start_date, mn.end_date,
        dnt.calorie, dnt.protein, dnt.fat, dnt.carbohydrate,
        mn.textures, mn.primary_intervention_goal, mn.evaluation_target
    FROM children c
    LEFT JOIN child_growth_reports gr ON gr.child_id = c.id AND gr.is_latest = TRUE
    LEFT JOIN medical_notes mn ON mn.child_id = c.id AND mn.is_active = TRUE
    LEFT JOIN daily_nutrition_targets dnt ON dnt.medical_note_id = mn.id
    WHERE c.mother_profile_id = $1 AND c.deleted_at IS NULL;
    ```

2. **Opsi 2: Batch `IN` Query (target jumlah query konstan)**
   Menggunakan batch query terisolir dengan klausa `WHERE child_id IN (...)`:
    - `FetchChildren()` (1 query)
    - `FetchAllergies()` (1 query batch)
    - `FetchGrowthHistory()` (1 query batch)
    - `FetchActiveMedicalNotes()` (1 query batch)
    - `FetchNutritionTargets()` (1 query batch)  
      _Target_: Memanfaatkan batch repository tanpa loop query per anak/catatan. Daftar lima query ini adalah ilustrasi arsitektur; detail dokter saat ini masih perlu diaudit karena pemanggilan detail dalam loop tidak memenuhi jumlah query konstan.

#### C. Mapping Hasil Query di Layer Go ke Payload Envelope

Dari hasil query (baik Opsi 1 maupun Opsi 2), Go memetakan data langsung ke struct payload `GenerateMenuRequest`:

```go
// Mapping ke struct Envelope di Go
anakList := make([]FoodEnginePayloadChild, 0, len(children))
catatanMap := make(map[string]FoodEngineCatatanDokterInput)

for _, c := range children {
    anakList = append(anakList, childPhysicalData)

    // Jika anak memiliki catatan dokter aktif, petakan ke map
    if note, ok := medicalNotesByChild[c.ID]; ok {
        catatanMap[c.ID.String()] = mapMedicalNoteToAIFormat(note, targetsByNote[note.ID])
    }
}

// c.ID bertipe UUID dari database; childPhysicalData.ID memakai c.ID.String().
// Payload memakai map terinisialisasi agar kosong menjadi {}, bukan null.
payload := GenerateMenuRequest{
    TanggalMulai:  startDate.Format("2006-01-02"),
    Anak:          anakList,
    CatatanDokter: catatanMap,
}
```

#### D. Matriks Efisiensi Performa Database

| Pendekatan Query di Go                                          | Jumlah Query DB  |         Beban Latency Network DB          |      Rekomendasi       |
| :-------------------------------------------------------------- | :--------------: | :---------------------------------------: | :--------------------: |
| **N+1 Query Loop** (Query anak lalu loop query dokter per anak) |     $N + 1$      |         ❌ Sangat Tinggi & Boros          |        Dilarang        |
| **Batch `IN` Query** (target seluruh detail batch)              | Konstan terhadap jumlah anak | Rendah jika seluruh tabel turunan dibatch | Rancangan yang didukung |
| **Single `LEFT JOIN`**                                          |   **1 Query**    | ✅ **Sangat Rendah (Minimal Round-trip)** |     Paling Optimal     |

---

### 2.3 Request Header & Body

- **Header**: `Authorization: Bearer <token_jwt_user>` (**Wajib**)
- **Body**: Tidak wajib mengirim body (atau `{}` kosong), karena `userID` otomatis didapatkan dari token JWT pengguna yang sedang login.

```http
POST /menu/generate/from-child
Authorization: Bearer eyJhbGciOiJIUzI1Ni...
Content-Type: application/json
```

### 2.4 Perilaku `last_menu_generate_date`

> [!IMPORTANT]
> Cron/lazy trigger mengevaluasi marker dan cakupan menu ketika belum tersedia atau perlu diperbarui. Marker keluarga tidak boleh dianggap bukti seluruh anak mempunyai menu tujuh hari; hasil per anak/tanggal dapat sebagian.
> Kapan marker diperbarui dan apakah nilainya tanggal awal rencana atau waktu sukses harus ditetapkan bersama kebijakan cakupan. Tanggal menu menggunakan hari kalender WIB.

Jangan menyimpulkan tanggal pasti belum memiliki menu hanya dari umur marker. Manual retry, event medis, dan proses konkuren dapat menargetkan tanggal yang sama. Full replace harus tetap menjaga report reuse/riwayat yang dilindungi dan memakai validasi serta proteksi konkurensi.

### 2.5 Alur Service

```mermaid
sequenceDiagram
    Client->>+MenuHandler: POST /menu/generate/from-child (Bearer JWT)
    MenuHandler->>MenuHandler: Extract userID from JWT Context
    MenuHandler->>+MenuService: GenerateFromChild(ctx, userID, startDate)
    MenuService->>MotherRepo: GetByUserID(userID) → motherProfileID
    MenuService->>ChildRepo: FetchChildren(motherProfileID)
    MenuService->>ChildRepo: FetchAllergies(childIDs)
    MenuService->>ChildRepo: FetchGrowthHistory(childIDs)
    MenuService->>ChildRepo: FetchActiveMedicalNotes(childIDs)
    MenuService->>ChildRepo: FetchNutritionTargets(noteIDs)
    MenuService->>MenuService: Rakit GenerateMenuRequest (anak + catatan_dokter opsional dari DB)
    MenuService->>AIEngine: POST /api/v1/menu/generate
    AIEngine-->>MenuService: FoodEngineResponse (7 hari)
    MenuService->>MenuService: Validasi seluruh hari, identitas dan daftar terhalang
    MenuService->>MenuRepo: Simpan hanya menu valid sesuai kebijakan replace
    MenuService->>MotherRepo: Update marker/cakupan sesuai hasil commit
    MenuService-->>MenuHandler: Hasil penuh/sebagian dan metadata terhalang
    MenuHandler-->>-Client: Respons sesuai hasil yang benar-benar tersimpan
```

### 2.6 Kode yang Diubah

- **`menu_service.go`**: Rename `GenerateMenu()` → `GenerateFromChild(ctx, userID, startDate)`
- **`menu_handler.go`**: Handler `GenerateFromChild()` mengekstrak `userID` dari JWT context (`c.GetString("userID")`), lalu teruskan ke service
- Builder, client, validator, dan penyimpanan perlu diselaraskan dengan kontrak ID dan hasil per tanggal; rename fungsi saja tidak mencukupi.

### 2.7 AI Engine: Endpoint & Payload (Jalur 1: Reguler)

> [!IMPORTANT]
> Berdasarkan [`endpoint_AI Engine_implementation_plan`](endpoint_AI%20Engine_implementation_plan.md), kedua jalur generate menggunakan **endpoint AI yang sama**:
>
> ```
> POST /api/v1/menu/generate
> ```

Pola payload yang digunakan adalah **Side-by-Side Envelope**: satu JSON Object dengan dua key di root level (`anak` dan `catatan_dokter`).

Pada Jalur 1, `catatan_dokter` bersifat **kondisional/opsional** berdasarkan data di database:

1. **Jika salah satu/semua anak memiliki catatan dokter relevan di DB**, data tersebut dipetakan ke dalam map `catatan_dokter[child.ID]`, dengan key identik pada profil anak.
2. **Jika tidak ada anak yang memiliki catatan dokter aktif**, key `catatan_dokter` dikirim sebagai `{}`.

#### Contoh 1A: Anak memiliki catatan dokter aktif di Database (dikirim keduanya)

```json
{
    "tanggal_mulai": "2026-10-16",
    "anak": [
        {
            "id": "<child-uuid>",
            "sex": "boys",
            "usia_bulan": 12,
            "berat_kg": 9.5,
            "panjang_cm": 76.0,
            "preferensi_harga": "seimbang",
            "alergi": ["SOY"]
        }
    ],
    "catatan_dokter": {
        "<child-uuid>": {
            "nama_dokter": "Dr. Siti, Sp.A",
            "nomor_str": "1234567890",
            "durasi": { "mulai": "2026-10-16", "selesai": "2026-11-16" },
            "target_harian": {
                "energi_kkal": 650.0,
                "protein_g": 20.0,
                "lemak_g": 25.0,
                "karbo_g": 85.0
            },
            "tekstur": "lembek",
            "tujuan": "kejar_tumbuh"
        }
    }
}
```

#### Contoh 1B: Tidak ada anak yang memiliki catatan dokter aktif di Database (reguler murni)

```json
{
    "tanggal_mulai": "2026-10-16",
    "anak": [
        {
            "id": "<child-uuid>",
            "sex": "boys",
            "usia_bulan": 12,
            "berat_kg": 9.5,
            "panjang_cm": 76.0,
            "preferensi_harga": "seimbang",
            "alergi": ["SOY"]
        }
    ],
    "catatan_dokter": {}
}
```

> [!NOTE]
> Field `anak[].id` adalah satu-satunya kunci pencocokan catatan dokter. Gunakan UUID dari database yang sama persis pada profil dan key map dokter. Nama anak tidak dikirim ke AI; perubahan atau kesamaan nama tampilan tidak mengubah relasi ini.

### 2.8 Autentikasi ke AI Engine

> [!NOTE]
> Endpoint AI Engine **tidak menggunakan autentikasi** (tidak ada `Authorization` header). Keamanan dijamin oleh **network boundary / VPC** — AI Engine hanya bisa diakses dari dalam jaringan internal, tidak terekspos ke publik.

```go
// Di callAIEngine() — tidak ada Authorization header
req.Header.Set("Content-Type", "application/json")
req.Header.Set("Accept", "application/json")
// X-Request-ID opsional, berguna untuk tracing log antar service
req.Header.Set("X-Request-ID", uuid.New().String())
```

---

## 3. Jalur Medis dan Rancangan Route Manual

### 3.1 Konsep, Skenario & Filosofi Desain

Endpoint ini dirancang untuk menangani intervensi gizi khusus ketika seorang anak mendapatkan **catatan medis / resep nutrisi baru dari dokter**.

- **Autentikasi**: **Wajib JWT Auth Header** (`Authorization: Bearer <token>`). `userID` diekstrak dari JWT token pengguna.
- **Pemicu (Trigger)**: Service dipanggil setelah create/update catatan dokter. `POST /menu/generate/from-medical` adalah rancangan trigger manual dan tidak boleh dianggap route yang sudah terdaftar tanpa pemeriksaan wiring.
- **Cakupan Generasi (Family-Wide)**: Mengambil seluruh anak eligible milik ibu beserta catatan relevan. AI mengembalikan tujuh hari rencana, tetapi daftar anak yang mendapat menu dapat berubah per tanggal. Anak yang mensyaratkan dokter hanya mendapat menu pada masa catatan aktif; anak lain tetap diproses.
- **Sifat Eksekusi**: Simpan menu yang tersedia dengan selective replace dan proteksi konsumsi/reuse. Marker diperbarui menurut hasil commit dan kebijakan cakupan; keberhasilan service tidak boleh menyatakan seluruh anak memperoleh tujuh hari menu.

---

### 3.2 Kedudukan `seed/catatan_dokter.json` (Murni Contoh Dummy Data)

Untuk memastikan kode tetap bersih (_clean code_) dan menghindari _overengineering_:

1. **`seed/catatan_dokter.json` adalah Dummy Data**:
   File JSON seed murni artefak contoh/pengujian lokal, bukan sumber runtime. `all_child.json`, `meals_2.json`, dan `new_output.json` yang masih bernama/slot generik adalah snapshot format lama; hanya fixture yang sudah cocok dengan kontrak ID boleh dipakai sebagai contoh sukses terbaru.
2. **TIDAK ADA File I/O di Runtime**:
   Sistem backend Go **TIDAK PERLU** membaca atau menulis berkas fisik ke disk saat aplikasi berjalan. Tidak ada komponen file updater, tidak ada mutex file lock, dan tidak ada risiko _race condition_ I/O.
3. **100% Query Langsung dari Database (PostgreSQL)**:
   Saat Endpoint 2 dieksekusi, backend langsung menarik data terbaru dari tabel relasional:
    - **`medical_notes`** ([migrasi `000009`](../../migrations/000009_refactor_medical_notes_structure.up.sql#L21-L36)): `doctor_name`, `str_number`, durasi (`start_date` s.d. `end_date`), batasan klinis (`max_sugar`, `max_sodium`, `max_liquid`), tujuan klinis, dan target evaluasi.
    - **`daily_nutrition_targets`**: `calorie`, `protein`, `fat`, `carbohydrate`.
    - **`medical_restrictions`**: `prohibition`, `spice`, `cooking_method`.
    - **`food_textures`**: tekstur MPASI yang diresepkan.
4. **Perakitan In-Memory**:
   Data hasil query dari tabel-tabel di atas langsung dimapping _in-memory_ ke struct `CatatanDokterInput` (mengikuti format kontrak yang dicontohkan di `seed/catatan_dokter.json`) untuk dikirim ke AI Engine.

---

### 3.3 Alur Event-Driven: Create Medical Note → Trigger Generate (Sequence Diagram)

```mermaid
sequenceDiagram
    autonumber
    actor Client as Ibu
    participant MH as MedicalHandler
    participant MS as MedicalService
    participant MR as MedicalRepo
    participant MenS as MenuService
    participant MotR as MotherRepo
    participant CR as ChildRepo
    participant AI as AI Engine (FastAPI)
    participant MenR as MenuRepo
    participant Push as OneSignal Pusher

    Client->>+MH: POST /medical/notes (Input Catatan Dokter)
    MH->>+MS: CreateMedicalNote(ctx, input)
    MS->>+MR: SaveMedicalNote(tx, note, targets, restrictions)
    MR-->>-MS: noteID (tersimpan di DB)

    Note over MS,MenS: Hook After-Create dieksekusi secara asinkron (Goroutine + Retry)
    MS-)MenS: GenerateFromMedical(bgCtx, userID)
    MS-->>-MH: noteID
    MH-->>-Client: 201 Created (Respons cepat ke ibu)

    activate MenS
    MenS->>+MotR: GetByUserID(userID) → motherProfileID
    MotR-->>-MenS: motherProfileID
    MenS->>+CR: getChildrenDataForMenu(motherProfileID) → allChildrenData
    CR-->>-MenS: allChildrenData
    MenS->>+MR: FetchActiveMedicalNotesForMother(motherProfileID) → notesMap
    MR-->>-MenS: notesMap (resep aktif per ID anak)
    MenS->>MenS: Rakit GenerateMenuRequest (Envelope: seluruh anak + catatan_dokter)
    MenS->>+AI: POST /api/v1/menu/generate
    AI-->>-MenS: Rencana 7 hari penuh/sebagian atau error root
    MenS->>MenS: Validasi identitas, tanggal, cakupan dan alasan terhalang
    MenS->>+MenR: SelectiveReplaceMenu(menu valid dengan proteksi riwayat)
    MenR-->>-MenS: Hasil commit atau error persistensi
    MenS->>+MotR: Update marker/cakupan sesuai hasil commit
    MotR-->>-MenS: nil
    MenS->>Push: Notifikasi sesuai cakupan dan alasan yang benar-benar terjadi
    deactivate MenS
```

> [!IMPORTANT]
> Selain jalur event, route `POST /menu/generate/from-medical` dapat disediakan sebagai trigger manual **bila tetap diputuskan sebagai kebutuhan produk**. Contoh handler di bawah adalah rancangan, bukan klaim implementasi:
>
> - **Autogenerate manual** (misal tombol manual generate dari sisi aplikasi jika dibutuhkan)
> - **Force-regenerate** berdasarkan data medical notes aktif terbaru di database

### 3.4 AI Engine: Endpoint & Payload (Jalur 2: Intervensi Dokter)

> [!IMPORTANT]
> **Endpoint AI Engine yang dipanggil SAMA** dengan Jalur 1 — hanya 1 endpoint tunggal:
>
> ```
> POST /api/v1/menu/generate
> ```
>
> Perbedaannya **hanya pada isi payload**: field `catatan_dokter` sekarang **terisi** dengan data instruksi klinis dokter.

**Pola Payload (Side-by-Side Envelope) — Jalur 2:**

```json
{
    "tanggal_mulai": "2026-10-16",
    "anak": [
        {
            "id": "<child-uuid>",
            "sex": "girls",
            "usia_bulan": 14,
            "berat_kg": 7.5,
            "panjang_cm": 72.0,
            "preferensi_harga": "seimbang",
            "alergi": []
        }
    ],
    "catatan_dokter": {
        "<child-uuid>": {
            "nama_dokter": "Dr. Siti, Sp.A",
            "nomor_str": "9876543210",
            "durasi": { "mulai": "2026-10-01", "selesai": "2027-04-01" },
            "target_harian": {
                "energi_kkal": 650,
                "protein_g": 18.0,
                "lemak_g": 22.0,
                "karbo_g": 85.0
            },
            "tekstur": "lembek",
            "tujuan": "kejar_tumbuh",
            "pantangan_bahan": [],
            "bumbu_dihindari": ["merica", "cabai"],
            "cara_masak_dihindari": ["goreng"]
        }
    }
}
```

> [!WARNING]
> **Aturan Domain Kritis dari AI Engine:** Data catatan dokter **DILARANG KERAS** disisipkan ke dalam objek anak (`anak[]`). Validator Pydantic di AI Engine akan menolak request dengan `422` jika ada field dokter di dalam objek anak. Keduanya harus tetap terpisah di root level payload (_Side-by-Side Envelope_).

#### Mapping dari `catatan_dokter.json` ke Field Payload AI Engine

| Field Payload AI Engine     |     Tipe     | Sumber di `catatan_dokter.json`                                                                  |
| --------------------------- | :----------: | ------------------------------------------------------------------------------------------------ |
| Key object (ID anak)        |   `string`   | `child_id`                                                                                     |
| `nama_dokter`               |   `string`   | `doctor_name`                                                                                    |
| `nomor_str`                 |   `string`   | `str_number`                                                                                     |
| `durasi.mulai`              | `YYYY-MM-DD` | `start_date`                                                                                     |
| `durasi.selesai`            | `YYYY-MM-DD` | `end_date`                                                                                       |
| `target_harian.energi_kkal` |   `float`    | `daily_nutrition_targets[nutrient=calorie].quantity`                                             |
| `target_harian.protein_g`   |   `float`    | `daily_nutrition_targets[nutrient=protein].quantity`                                             |
| `target_harian.karbo_g`     |   `float`    | `daily_nutrition_targets[nutrient=carbo].quantity`                                               |
| `target_harian.lemak_g`     |   `float`    | `daily_nutrition_targets[nutrient=fat].quantity`                                                 |
| `tekstur`                   |    `enum`    | `textures[0]` (ambil pertama)                                                                    |
| `tujuan`                    |    `enum`    | `primary_intervention_goal` (mapped ke `"kejar_tumbuh"` / `"maintenance"` / `"penurunan_berat"`) |
| `pantangan_bahan`           |  `string[]`  | `restrictions.prohibitions`                                                                      |
| `bumbu_dihindari`           |  `string[]`  | `restrictions.spices`                                                                            |
| `cara_masak_dihindari`      |  `string[]`  | `restrictions.cooking_methods`                                                                   |
| `bahan_prioritas`           |  `object[]`  | `{bahan: item_name, maks_per_minggu: quantity}` dari prioritas bahan                                |
| `cara_masak_prioritas`      |  `object[]`  | `{cara: item_name, maks_per_minggu: quantity}` dari prioritas cara masak                            |
| `batas_gula`                | `BatasInput` | `max_sugar` → `{"mode": "sesuai_usia"}` jika null                                                |
| `batas_garam`               | `BatasInput` | `max_sodium` → `{"mode": "sesuai_usia"}` jika null                                               |
| `target_evaluasi`           |   `string`   | `evaluation_target`                                                                              |

Field `anak[]` dirakit dari data fisik anak via `getChildrenDataForMenu()` — identik dengan Jalur 1, tanpa `nama`. Nama tampilan tetap dapat dibaca dari DB untuk metadata lokal. Validasi target HTTP berupa angka positif; string `AKG` pada dokumentasi CLI tidak boleh diteruskan ke schema HTTP. Audit semantik `max_sodium` sebelum memetakan ke gram garam; mg natrium bukan sekadar gram garam setelah dibagi 1.000.

#### Autentikasi (sama dengan Jalur 1)

Tidak ada `Authorization` header. Keamanan dijamin oleh network boundary — sama persis dengan §2.7.

### 3.5 Selective Replace: Jangan Timpa Meal yang Sudah Dimakan

> [!IMPORTANT]
> Ini adalah perbedaan **paling krusial** antara Endpoint 2 dan Endpoint 1.
> Karena Endpoint 2 bisa dipanggil **kapan saja** (tidak terikat 7-hari), ada kemungkinan ia me-replace menu di hari yang **sedang berjalan** — saat user mungkin sudah mencentang sebagian sesi makan.

#### 3.5.1 Konsep Selective Replace

Kolom `portions_consumed` di tabel `child_nutrition_recipes` berfungsi sebagai **indikator apakah suatu sesi makan sudah dikonsumsi** oleh anak:

- `portions_consumed = 0` → **belum dimakan** → **boleh di-replace**
- `portions_consumed > 0` → **sudah dimakan** → **JANGAN di-replace**

> [!IMPORTANT]
> **`portions_consumed` bersifat irreversible (immutable once set)**. Begitu sebuah sesi makan berubah dari `0` menjadi `> 0`, nilainya **tidak dapat di-revert kembali ke `0`**. Tidak ada mekanisme "batalkan konsumsi" di sistem ini. Ini menjamin bahwa logika selective replace selalu deterministik dan konsisten.

| Step | Aksi                                                                                                                                    |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | User generate menu hari Senin → semua `portions_consumed = 0`                                                                           |
| 2    | User mencentang Sarapan, Selingan 1, Makan Siang → `portions_consumed` ketiga resep berubah menjadi > 0                                 |
| 3    | Ibu menambahkan catatan dokter baru → Endpoint 2 terpicu (event-driven)                                                                 |
| 4    | AI Engine menghasilkan menu baru untuk **7 hari penuh** (misalnya Senin s.d. Minggu)                                                    |
| 5    | Backend iterasi 7 hari dari response AI; **cek apakah tiap tanggal sudah ada di DB**                                                    |
| 6    | **Hari Senin, Selasa, Rabu** (sudah ada di DB): → **Selective Replace** — cek `portions_consumed` tiap slot                             |
| 7    | → Slot `portions_consumed > 0` (Sarapan, Selingan 1, Makan Siang di Senin) → **DIPERTAHANKAN**                                          |
| 8    | → Slot `portions_consumed = 0` (Makan Malam, Selingan 2 di Senin; semua slot Selasa, Rabu) → **DIHAPUS dan diganti resep baru dari AI** |
| 9    | **Hari Kamis, Jumat, Sabtu, Minggu** (belum ada di DB): → **Full Insert biasa** (langsung masukkan menu baru tanpa cek apapun)          |

---

#### 3.5.2 Keputusan: Target Makro Selalu Diambil dari AI Engine Generasi Baru (Opsi 1)

> [!IMPORTANT]
> **Keputusan Final (v7)**: Kolom `target_*` di `child_nutrition_reports` **selalu di-update langsung dari kebutuhan harian AI Engine yang baru digenerate** — tidak dihitung ulang dari resep yang ada di DB.

**Mengapa ini keputusan yang tepat:**

Target harian adalah **tujuan klinis** yang ditetapkan oleh dokter / AI (misalnya: 650 kkal). Fakta bahwa anak sudah terlanjur makan sarapan dengan menu lama (150 kkal) di pagi hari sebelum catatan dokter baru terbit adalah **realitas transisi yang jujur dan wajar secara klinis**.

| Skenario                                            | Kalori Target di DB |                Resep aktual di jadwal hari itu                | % Capaian saat semua dihabiskan |
| --------------------------------------------------- | :-----------------: | :-----------------------------------------------------------: | :-----------------------------: |
| Menu lama (pagi)                                    |      500 kkal       |                           500 kkal                            |              100%               |
| **Setelah catatan dokter baru + selective replace** |    **650 kkal**     | 600 kkal (150 sarapan lama + 250 siang baru + 200 malam baru) |             **92%**             |
| Besok (menu penuh catatan dokter dari pagi)         |      650 kkal       |                           650 kkal                            |              100%               |

**Kenapa 92% itu BENAR dan JUJUR:**

- Dashboard menampilkan kenyataan bahwa hari ini target dokter 650 kkal, tetapi sarapannya masih menggunakan menu lama yang hanya 150 kkal.
- Besoknya, ketika menu berjalan penuh dari pagi, dashboard akan menampilkan 100%.
- **Target tidak dikurangi menjadi 600 kkal**, karena kebutuhan anak tetap 650 kkal — bukan kesalahan sistem, melainkan konsekuensi alami dari transisi intervensi dokter di tengah hari.

**Perbandingan pendekatan:**

|                                                   | Opsi 1 (Dipilih ✅)                                       | ~~Opsi 2 (Ditolak)~~                            |
| ------------------------------------------------- | --------------------------------------------------------- | ----------------------------------------------- |
| **`target_*` diisi dari**                         | Total target utuh dari AI response                        | SUM resep aktual yang ada di DB                 |
| **Nilai `target_calories` pada skenario di atas** | **650 kkal** (goal dokter)                                | ~~600 kkal (menyesuaikan realitas resep)~~      |
| **Kompleksitas implementasi**                     | ✅ **Sangat sederhana** — ambil langsung dari response AI | ❌ Butuh SQL agregasi tambahan setelah replace  |
| **Makna klinis**                                  | ✅ Target tetap mencerminkan standar gizi dokter          | ❌ Target ikut menyusut karena kondisi transisi |
| **% Capaian saat semua makanan habis**            | 92% (jujur & wajar)                                       | 100% (menyembunyikan efek transisi)             |

---

#### 3.5.3 Implementasi: Update `target_*` dari AI Response

Target harian diambil dari `child.Kebutuhan`, bukan jumlah nutrisi resep atau jumlah target sesi ditambah selingan. Selingan menambah nutrisi menu, bukan menaikkan kebutuhan dokter/AKG:

```go
// Rancangan service layer — setelah kebutuhan dan respons divalidasi.
targetCalories := child.Kebutuhan.Energi
targetProtein := child.Kebutuhan.Protein
targetFat := child.Kebutuhan.Lemak
targetCarbo := child.Kebutuhan.Karbo
// Nilai ini diteruskan ke SelectiveReplaceMenu() dan di-UPDATE ke CNR row.
```

Nilai `targetCalories` dll kemudian di-`UPDATE` ke baris `child_nutrition_reports` yang sudah ada:

```sql
-- Dalam transaksi yang sama dengan selective replace
UPDATE child_nutrition_reports
SET
    target_calories     = $1,
    target_protein      = $2,
    target_fat          = $3,
    target_carbohydrate = $4
WHERE id = $5;
```

> [!TIP]
> **Konsistensi dengan jalur reguler**: Kedua jalur harus memakai `Kebutuhan` sebagai sumber target yang sama. Perubahan ini tetap merupakan pekerjaan implementasi; inkonsistensi nilai nutrisi sesi/bahan pada snapshot lama perlu dituntaskan sesuai dokumen refactor sebelum menjadi acuan angka produksi.

#### 3.5.4 Pseudocode Implementasi: `SelectiveReplaceMenu()` dan Penghapusan Determinisik

Anak yang mendapat menu wajib mempunyai tepat lima slot makan (`sarapan`, `selingan_1`, `siang`, `selingan_2`, `malam`). Anak terhalang tidak ada pada daftar menu; tidak dibuat objek menu kosong sebagai penggantinya.

Untuk mencegah kesalahan _foreign key constraint violation_ di PostgreSQL (karena `child_nutrition_recipes` merujuk ke `recipes(id)` tanpa `ON DELETE CASCADE`), operasi penghapusan slot unconsumed dilakukan secara **deterministik**:

1. Cari `recipe_id` lama dari junction `child_nutrition_recipes` yang memiliki `meal_time` bersangkutan.
2. Hapus baris relasi di junction `child_nutrition_recipes` terlebih dahulu.
3. Hapus baris resep hanya bila tidak lagi direferensikan report lain; detail mengikuti aturan cascade yang benar. Jangan menghapus resep bersama hanya karena relasi satu report telah dilepas.

```go
// Pseudocode — internal/repository/menu_repository.go
func (r *MenuRepository) deleteSlotRecipe(tx pgx.Tx, reportID uuid.UUID, mealTime string) error {
    var oldRecipeID uuid.UUID
    err := tx.QueryRow(context.Background(), `
        SELECT cnr.recipe_id
        FROM child_nutrition_recipes cnr
        JOIN recipes r ON cnr.recipe_id = r.id
        WHERE cnr.child_nutrition_report_id = $1 AND r.meal_time = $2
    `, reportID, mealTime).Scan(&oldRecipeID)

    if errors.Is(err, pgx.ErrNoRows) {
        return nil // Slot belum ada, tidak perlu dihapus
    }
    if err != nil {
        return err
    }

    // 1. Hapus junction terlebih dahulu (mencegah FK violation)
    if _, err := tx.Exec(context.Background(), `
        DELETE FROM child_nutrition_recipes
        WHERE child_nutrition_report_id = $1 AND recipe_id = $2
    `, reportID, oldRecipeID); err != nil {
        return err
    }

    // 2. Hapus hanya orphan; report lain tetap mempertahankan resepnya.
    _, err = tx.Exec(context.Background(), `
        DELETE FROM recipes r WHERE r.id = $1
        AND NOT EXISTS (SELECT 1 FROM child_nutrition_recipes j WHERE j.recipe_id = r.id)
    `, oldRecipeID)
    return err
}

// Dipanggil per anak dan per hari dari service
func (r *MenuRepository) SelectiveReplaceMenu(
    ctx context.Context,
    childID uuid.UUID,
    date time.Time,          // tanggal spesifik (H, H+1, ..., H+6)
    targetCalories, targetProtein, targetFat, targetCarbo float64,
    newMenuData menu.FoodEngineMenu,
) error {
    tx, err := r.pool.Begin(ctx)
    if err != nil {
        return err
    }
    defer tx.Rollback(ctx)

    // STEP 1: Cek apakah sudah ada CNR untuk child + tanggal ini di DB
    existingCNR := r.getReportByChildAndDate(tx, childID, date)
    if existingCNR == nil {
        // Belum ada menu di DB untuk tanggal ini → Full Insert biasa
        if err := r.fullInsertDayMenu(tx, childID, date, targetCalories, targetProtein, targetFat, targetCarbo, newMenuData); err != nil {
            return err
        }
        return tx.Commit(ctx)
    }

    // Sudah ada menu di DB → Selective Replace

    // STEP 2: Update target_* ke nilai baru dari AI Engine
    if _, err := tx.Exec(ctx, `
        UPDATE child_nutrition_reports
        SET target_calories = $1, target_protein = $2,
            target_fat = $3, target_carbohydrate = $4
        WHERE id = $5
    `, targetCalories, targetProtein, targetFat, targetCarbo, existingCNR.ID); err != nil {
        return err
    }

    // STEP 3: Ambil slot yang sudah dikonsumsi (portions_consumed > 0)
    consumedSlots := r.getConsumedMealSlots(tx, existingCNR.ID)

    // STEP 4: Selective replace per slot (tepat 5 sesi)
    for mealTime, newSesi := range newMenuData.Sesi {
        dbMealTime := mapMealTime(mealTime)
        if consumedSlots[dbMealTime] {
            continue // sudah dimakan (portions_consumed > 0) → pertahankan
        }
        if err := r.deleteSlotRecipe(tx, existingCNR.ID, dbMealTime); err != nil {
            return err
        }
        if err := r.insertSlotRecipe(tx, existingCNR.ID, dbMealTime, newSesi); err != nil {
            return err
        }
    }
    for mealTime, newSelingan := range newMenuData.Selingan {
        dbMealTime := mapMealTime(mealTime)
        if consumedSlots[dbMealTime] {
            continue // sudah dimakan → pertahankan
        }
        if err := r.deleteSlotRecipe(tx, existingCNR.ID, dbMealTime); err != nil {
            return err
        }
        if err := r.insertSelinganSlot(tx, existingCNR.ID, dbMealTime, newSelingan); err != nil {
            return err
        }
    }

    return tx.Commit(ctx)
}
```

Di layer service, contoh rancangan penyimpanan memakai array `FoodEngineResponse.Hari` setelah validasi request/response:

```go
// Rancangan internal/services/menu_service.go — saveFromMedicalResponse().
// Response telah divalidasi terhadap request, kepemilikan dan tanggal sebelum fungsi ini.
func (s *MenuService) saveFromMedicalResponse(
    ctx context.Context,
    startDate time.Time,
    aiResponse *menu.FoodEngineResponse,
) error {
    for _, hariPayload := range aiResponse.Hari {
        targetDate := startDate.AddDate(0, 0, hariPayload.Meta.HariKe-1)
        // Daftar terhalang sudah menjadi metadata hasil; anaknya tidak ada di Anak.

        for _, childData := range hariPayload.Anak {
            childID, err := uuid.Parse(childData.ID)
            if err != nil {
                return fmt.Errorf("invalid child uuid %s from ai engine: %w", childData.ID, err)
            }

            // Kebutuhan harian berbeda dari nutrisi aktual menu/selingan.
            targetCal, targetPro := childData.Kebutuhan.Energi, childData.Kebutuhan.Protein
            targetFat, targetCarbo := childData.Kebutuhan.Lemak, childData.Kebutuhan.Karbo

            if err := s.menuRepo.SelectiveReplaceMenu(ctx, childID, targetDate, targetCal, targetPro, targetFat, targetCarbo, childData.Menu); err != nil {
                return fmt.Errorf("failed to save day %d menu for child %s: %w", hariPayload.Meta.HariKe, childID, err)
            }
        }
    }
    // Hasil persistence parsial/recovery mengikuti kebijakan transaksi yang dipilih.
    return nil
}
```

### 3.6 Implementasi Service & Handler

#### A. Hook di `MedicalService.CreateMedicalNote()`

```go
// Rancangan internal/services/medical_service.go; bukan implementasi final.
func (s *MedicalService) CreateMedicalNote(ctx context.Context, userID string, input *medical.CreateMedicalNoteInput) (uuid.UUID, error) {
    // ... validasi input & kepemilikan ibu ...

    noteID, err := s.repo.CreateMedicalNote(ctx, input)
    if err != nil {
        return uuid.Nil, err
    }

    // Hook: Trigger generate menu intervensi dokter secara asinkron dengan Retry & Backoff
    go func() {
        const maxRetries = 3
        backoff := 5 * time.Second

        for attempt := 1; attempt <= maxRetries; attempt++ {
            // Berikan timeout 60 detik per attempt untuk mengakomodasi cold-start/latency AI Engine
            bgCtx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
            err := s.menuService.GenerateFromMedical(bgCtx, userID)
            cancel()

            if err == nil {
                slog.Info("menu successfully regenerated from medical note", "user_id", userID, "attempt", attempt)
                return // Berhasil, keluar dari goroutine
            }

            // Helper rancangan berbasis typed error: 422/domain/clinical blocker
            // dan pemeriksaan akhir deterministik tidak diulang tanpa perubahan input.
            if !isRetryableMenuError(err) {
                slog.Warn("menu generation needs input correction", "user_id", userID, "error", err)
                return
            }

            slog.Warn("generate from medical failed, retrying...", "attempt", attempt, "max", maxRetries, "error", err)

            if attempt < maxRetries {
                time.Sleep(backoff)
                backoff *= 2 // 5s -> 10s -> 20s
            }
        }

        slog.Error("all retries exhausted for generate menu from medical note", "user_id", userID)
    }()

    return noteID, nil
}
```

#### B. `MenuService.GenerateFromMedical()`

```go
// Rancangan internal/services/menu_service.go; nama display disimpan lokal.
func (s *MenuService) GenerateFromMedical(ctx context.Context, userID string) error {
    // 0. Tentukan startDate dengan timezone Asia/Jakarta (WIB) — konsisten dengan menu_handler & cron
    wib, err := time.LoadLocation("Asia/Jakarta")
    if err != nil {
        wib = time.FixedZone("WIB", 7*3600)
    }
    now := time.Now().In(wib)
    startDate := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, wib)

    motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID)
    if err != nil {
        return fmt.Errorf("mother profile not found: %w", err)
    }

    // 1. Ambil data fisik SELURUH anak milik ibu dari DB (batch query)
    children, err := s.getChildrenDataForMenu(ctx, motherProfileID)
    if err != nil {
        return fmt.Errorf("failed to build children data: %w", err)
    }
    if len(children) == 0 {
        return errors.New("no children found for this mother")
    }

    // 2. Ambil catatan dokter aktif untuk seluruh anak dari DB
    childIDs := make([]uuid.UUID, 0, len(children))
    seenIDs := make(map[uuid.UUID]struct{}, len(children))
    for _, c := range children {
        id, err := uuid.Parse(c.ID)
        if err != nil || id == uuid.Nil {
            return fmt.Errorf("invalid child id %q", c.ID)
        }
        if _, duplicate := seenIDs[id]; duplicate {
            return fmt.Errorf("duplicate child id %q", c.ID)
        }
        seenIDs[id] = struct{}{}
        childIDs = append(childIDs, id)
    }
    medicalNotesByChild, err := s.childRepo.FetchActiveMedicalNotes(ctx, childIDs)
    if err != nil {
        return fmt.Errorf("failed to fetch active medical notes: %w", err)
    }

    noteIDs := make([]uuid.UUID, 0, len(medicalNotesByChild))
    for _, note := range medicalNotesByChild {
        noteIDs = append(noteIDs, note.ID)
    }
    targetsByNote, err := s.childRepo.FetchNutritionTargets(ctx, noteIDs)
    if err != nil {
        return fmt.Errorf("failed to fetch nutrition targets: %w", err)
    }

    // 3. Rakit catatanMap (ID anak -> resep medis)
    catatanMap := make(map[string]FoodEngineCatatanDokterInput)
    for _, c := range children {
        cid, _ := uuid.Parse(c.ID)
        if note, ok := medicalNotesByChild[cid]; ok {
            catatanMap[c.ID] = mapMedicalNoteToAIFormat(note, targetsByNote[note.ID])
        }
    }

    payload := GenerateMenuRequest{
        TanggalMulai:  startDate.Format("2006-01-02"),
        Anak:          children, // seluruh anak dikirim
        CatatanDokter: catatanMap,
    }
    payloadBytes, err := json.Marshal(payload)
    if err != nil {
        return err
    }

    // 4. Call AI Engine: POST /api/v1/menu/generate (internal service, tanpa auth)
    aiResponse, err := s.callAIEngine(ctx, payloadBytes)
    if err != nil {
        return err
    }

    // 5. Rancangan helper: validasi semua hari/ID/pertumbuhan.id sebelum write.
    if err := validateMenuResponseForRequest(aiResponse, children, startDate); err != nil {
        return err
    }
    // Simpan menu yang tersedia; anak terhalang menjadi metadata hasil.
    if err := s.saveFromMedicalResponse(ctx, startDate, aiResponse); err != nil {
        return err
    }

    // 6. Update marker mengikuti commit dan kebijakan cakupan, bukan asumsi semua anak mendapat menu.
    return s.motherRepo.UpdateLastMenuGenerateDate(ctx, motherProfileID, startDate)
}
```

#### C. Handler Manual: `POST /menu/generate/from-medical`

```go
// Rancangan route manual, belum menyatakan route ini sudah terdaftar.
// Handler final harus memakai typed error dan hasil penuh/sebagian dari service.
func (h *MenuHandler) GenerateFromMedical(c *gin.Context) {
    // userID diambil dari JWT context (wajib, sama persis dengan GenerateFromChild)
    userID := c.GetString("userID")
    if userID == "" {
        c.JSON(http.StatusUnauthorized, gin.H{"error": "Unauthorized: user not found in context"})
        return
    }

    // Optional bind untuk menerima request body jika client mengirim metadata tambahan
    var req GenerateFromMedicalRequest
    _ = c.ShouldBindJSON(&req)

    if err := h.menuService.GenerateFromMedical(c.Request.Context(), userID); err != nil {
        c.JSON(http.StatusInternalServerError, gin.H{"error": err.Error()})
        return
    }

    // Respons final menyertakan cakupan tersimpan dan metadata terhalang,
    // bukan pesan sukses seluruh keluarga tanpa pemeriksaan hasil.
    c.JSON(http.StatusCreated, gin.H{"message": "Permintaan regenerasi menu selesai diproses"})
}
```

---

## 4. Keputusan kontrak dan kebijakan yang masih terbuka

Kontrak identitas sudah ditetapkan: ID wajib dan unik; nama anak tidak dikirim/dikembalikan AI; map dokter, `pertumbuhan`, dan warning memakai ID. Ini bukan pertanyaan yang perlu diputuskan lagi. Lima slot makan juga sudah ditentukan untuk anak yang mendapat menu.

Kebijakan yang masih perlu dituntaskan mengikuti [rangkuman refactor](refactor_child_blocked.md#8-kebijakan-yang-masih-perlu-diputuskan-sebelum-implementasi-final):

| Kebijakan | Batas yang harus dijaga |
| :--- | :--- |
| Hasil dan kode HTTP backend untuk generate sebagian | Status/body menyatakan cakupan menu yang benar-benar tersimpan; HTTP sukses AI tidak otomatis sukses penuh backend |
| Transaksi dan recovery DB | Validasi seluruh respons sebelum write; bedakan sebagian klinis yang sah dari gagal simpan di tengah transaksi |
| Marker keluarga dan tanggal | Tanggal menu WIB; marker tidak menjamin tujuh hari menu seluruh anak; event dokter tidak tertahan marker tujuh hari |
| Menu lama saat anak terhalang | Pertahankan riwayat konsumsi/reuse, tetapi jangan tampilkan sebagai rekomendasi baru yang sudah lolos |
| Beberapa catatan per anak dalam satu minggu | Kontrak hanya satu objek catatan per ID; tentukan pemilihan/penolakan konflik dan jangan memilih berdasarkan nama |
| Angka nutrisi | Selesaikan perbedaan makro sesi, bahan, dan kecukupan pada snapshot lama; kebutuhan harian berasal dari `Kebutuhan` |
| Route medis manual | Event service dan route HTTP adalah hal berbeda; tambah route hanya bila tetap menjadi target produk |

Contoh kode sebelumnya tetap perlu disesuaikan menjadi hasil service terstruktur dan typed error; contoh tersebut bukan implementasi final kebijakan transaksi atau kontrak respons frontend.

## 5. Perbandingan jalur

| Aspek | Jalur reguler | Jalur medis |
| :--- | :--- | :--- |
| Trigger | Manual/cron/lazy trigger sesuai kebijakan | Event create/update catatan dokter; manual bila route tersebut diputuskan |
| Route Go | `POST /menu/generate/from-child` | Service `GenerateFromMedical()`; route manual masih rancangan |
| Route AI | `POST /api/v1/menu/generate` | Sama |
| Profil AI | Profil fisik seluruh anak eligible, ID-only | Sama |
| Map dokter | `{}` atau catatan relevan berdasarkan ID | Catatan relevan berdasarkan ID seluruh anak |
| Auth | JWT pada route publik; jaringan internal untuk AI | JWT pada route publik jika ada; ownership event tetap diverifikasi |
| Hasil AI | Penuh/sebagian per tanggal, atau error root | Sama |
| Persistensi | Full replace dengan proteksi riwayat/reuse | Selective replace slot yang belum dikonsumsi dan proteksi reuse |
| Target harian | `child.Kebutuhan` | Sama; tidak disusutkan menjadi jumlah resep aktual |
| Marker/cakupan | Sesuai hasil commit dan kebijakan cakupan | Tidak boleh menyatakan semua anak mendapat menu hanya karena service berhasil |

### 5.1 Hubungan dengan recalculate

Penggantian bahan menggunakan **`POST /api/v1/menu/recalculate-recipe`** di AI internal; URL tetap singular meski request batch. Request `resep` berisi 1–5 item, response `hasil` dipasangkan lewat `request_id` unik. Setiap item membawa profil ID-only, `sesi`, `tanggal_sesi`, slot bahan, kode/gram alternatif, dan catatan dokter terpisah.

`catatan_dokter` per item recalculate merupakan objek atau `null`, berbeda dari map root request generate. Domain error per item dapat berada dalam HTTP `200` batch recalculate. Kode `422` generate ketika semua anak terhalang tidak boleh dipaksa mengikuti konvensi recalculate. Ownership, perlindungan resep yang dikonsumsi, dan atomicity mutasi Endpoint 34 mengikuti [rencananya](../../endpoint_34_implementation_plan.md).

Slot recalculate pada schema saat review masih terbatas pada slot sesi utama. Identitas selingan baru tidak dengan sendirinya menambah dukungan slot `s1a-0` pada endpoint ini.

## 6. Modul implementasi yang terdampak

Tabel berikut adalah rencana pekerjaan kode berikutnya, **bukan perubahan kode dalam pembaruan dokumentasi ini**.

| Modul | Perubahan yang perlu diverifikasi/diterapkan |
| :--- | :--- |
| `internal/models/menu/menu_dto.go` | Profil AI tanpa nama, pertumbuhan ID, rujukan/kecukupan/dokter output, identitas selingan/pengganti |
| `internal/services/menu_service.go` | Builder ID-keyed, validasi request/response, typed error, target dari kebutuhan, hasil per anak/tanggal |
| `internal/utils/menu_ai_helpers.go` | Profil recalculate ID-only, mapping medis dan batas yang benar |
| `internal/handlers/menu_handler.go` | Hasil penuh/sebagian, error domain/upstream/persistensi yang berbeda |
| `internal/repository/menu_repository.go` | Gram/komponen dipertahankan, cleanup orphan, proteksi riwayat |
| `internal/repository/medical_repository.go` | Pemilihan catatan relevan rentang rencana dan batch detail |
| `internal/services/medical_service.go` | Event dan retry selektif, tidak mengulang domain error tanpa perubahan input |
| `internal/services/notification_service.go` | Nama lokal dari ID, dua alasan terhalang, deduplikasi per event/periode |
| `internal/repository/child_nutrition_repository.go` | Shopping list per komponen dan payload recalculate dari data tersimpan yang dapat dipercaya |
| Scheduler/marker/route wiring | WIB, cakupan yang belum lengkap, marker NULL, idempotensi; route medis manual bila diperlukan |

Tidak ada migration baru hanya untuk menciptakan ID komponen selingan: engine sudah menyediakan slot/ID. Kebutuhan migration snapshot/status/nutrisi per bahan tetap dianalisis terpisah. Kolom gram telah ada tetapi jalur insert perlu memakainya.

## 7. Urutan implementasi dan verifikasi

1. Kunci kontrak ID dan bentuk error dengan acuan terbaru; pasangkan fixture request/response baru. Snapshot `new_output.json` yang masih bernama/slot generik adalah bukti format lama.
2. Sesuaikan DTO/builder generate dan helper profil recalculate. Uji ID hilang/kosong/duplikat, key dokter asing, legacy nama yang diabaikan, serta nama lokal yang sama tanpa benturan map.
3. Validasi semua tanggal, lima slot, identitas profil/pertumbuhan, dan cakupan setiap anak sebelum write. Uji partial klinis, `anak: []`, dan error root `422`.
4. Perbaiki sumber target, selesaikan inkonsistensi angka dengan engine, simpan gram serta identitas komponen yang sudah disediakan, dan tangani alternatif nol sesuai kebijakan.
5. Terapkan persistence/recovery, hasil service/handler, snapshot/status yang dapat dibaca ulang, serta proteksi konsumsi/reuse/resep bersama.
6. Selaraskan event, marker/cakupan, WIB, retry, notifikasi dan idempotensi. Uji event catatan dokter yang hanya berlaku sebagian minggu dan beberapa trigger bersamaan.
7. Verifikasi seluruh alur memakai fixture baru; jangan mengklaim penerapan runtime hanya dari perubahan dokumentasi. Daftar pengujian lengkap ada pada [matriks refactor](refactor_child_blocked.md#7-matriks-verifikasi-yang-harus-ditambahkan-saat-implementasi).

_Versi 18 — Dokumentasi diselaraskan pada 28 Oktober 2026. Kode backend, seed JSON, SQL, dan route tidak diubah oleh pembaruan dokumen ini._
