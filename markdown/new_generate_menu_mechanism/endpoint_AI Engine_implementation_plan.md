# Implementation Plan: Endpoint API NusaGizi Food Engine (v9)

Dokumen ini merancang spesifikasi dan rencana implementasi endpoint HTTP API pada **FastAPI (`main.py`)** untuk mengeksekusi logika penyusunan menu MPASI ([buat_menu.py](file:///f:/Project/ProjectLomba/nusagizi_ai/buat_menu.py)), menggantikan ketergantungan pada pembacaan berkas fisik di disk (`input/all_child.json` dan `input/catatan_dokter.json`).

---

## 1. Analisis Kebutuhan & Keputusan Desain Arsitektur

### 1.1. Konteks Arsitektur Sistem Klien / Backend Go (`nusagizi_be`)

- **Tidak ada pemisahan murni**: Sistem klien tidak menghendaki pemisahan endpoint (misal satu endpoint untuk anak dan satu lagi untuk dokter) ataupun pengunggahan multi-file (`multipart/form-data`).
- **Satu Pintu (Single Endpoint & Single Request Body)**: Semua data yang diperlukan untuk menyusun rencana menu dikirim dalam **1 kali pemanggilan HTTP POST** dengan **1 request payload JSON utuh**.

### 1.2. Keputusan Desain Payload: _Side-by-Side Envelope_ (Wajib)

Terdapat aturan penting dalam domain gizi `nusagizi_ai` ([validasi_input.py](file:///f:/Project/ProjectLomba/nusagizi_ai/mpasi/validasi_input.py)):

> ⚠️ **Aturan Domain**: Data resep dokter **DILARANG KERAS** disisipkan/ditempelkan ke dalam objek profil anak. Objek anak diwajibkan murni merepresentasikan data fisik dan pertumbuhan anak. Jika ada field dokter di dalam profil anak, validator domain akan melempar galat penolakan.

Oleh karena itu, satu-satunya format yang sah, konsisten, dan memenuhi kebutuhan arsitektur terpadu adalah **Pola Side-by-Side Envelope**:

- Di tingkat root payload JSON, terdapat key **`anak`** (daftar profil anak setara `all_child.json`) dan key **`catatan_dokter`** (kamus instruksi medis setara `catatan_dokter.json`).
- Keduanya dikirim bersamaan dalam satu request body tanpa mencampuradukkan struktur internal masing-masing.

```mermaid
graph TD
    subgraph Client [Backend Go / nusagizi_be]
        REQ[1 Single JSON Request Body]
    end

    subgraph Payload [Struktur Payload Terpadu]
        A[Key: anak] -->|Array Profil Murni| AN[CH001, CH002]
        D[Key: catatan_dokter] -->|Map ID Anak ke Resep| CD[Resep CH002]
    end

    subgraph API [FastAPI main.py]
        VAL[Pydantic Validation schemas.py]
        ADP[In-Memory Engine Adapter buat_menu.py]
    end

    subgraph Output [Response 7 Hari]
        M[meals_1 s.d. meals_7 Format Ground Truth: meals_2.json]
    end

    REQ --> Payload
    Payload --> VAL
    VAL --> ADP
    ADP --> Output
```

### 1.3. Strategi Query Database Backend (`nusagizi_be`) & Pencegahan Masalah Performa (N+1)

Kekhawatiran yang wajar dalam arsitektur database relasional adalah: _apakah menggabungkan data dari tabel anak dan tabel catatan dokter akan memicu query terpisah satu per satu yang boros resource dan latency?_

Jawabannya: **Tidak, asalkan backend Go tidak menggunakan pola N+1 query.**

#### A. Masalah: Pola N+1 Query (Anti-Pattern / Dihindari)

Jika backend Go melakukan iterasi query per anak:

```sql
-- Query 1: Ambil semua profil anak
SELECT * FROM anak WHERE user_id = ?;

-- Query 2..N: Ambil catatan dokter per anak (dieksekusi N kali!)
SELECT * FROM catatan_dokter WHERE anak_id = 1;
SELECT * FROM catatan_dokter WHERE anak_id = 2;
...
```

Pola ini membebani koneksi DB (misal 10 anak = 11 kali round-trip network & query execution). ❌

#### B. Solusi Terbaik: 1 Single Query dengan `LEFT JOIN` (Optimal)

Backend Go cukup menjalankan **1 kali query saja** menggunakan `LEFT JOIN` (karena catatan dokter bersifat opsional; anak sehat tidak memiliki catatan dokter aktif):

```sql
SELECT
    a.id, a.nama, a.sex, a.tanggal_lahir, a.berat_kg, a.panjang_cm, a.alergi,
    cd.nama_dokter, cd.nomor_str, cd.durasi_mulai, cd.durasi_selesai,
    cd.target_energi_kkal, cd.target_protein_g, cd.target_lemak_g, cd.target_karbo_g,
    cd.tekstur, cd.tujuan, cd.target_evaluasi
FROM anak a
LEFT JOIN catatan_dokter cd
    ON cd.anak_id = a.id AND cd.is_active = TRUE
WHERE a.user_id = ?;
```

#### C. Mapping Hasil Query di Layer Go ke Payload Envelope

Dari hasil 1 kali query tersebut, Go memetakan baris database langsung ke struktur payload `GenerateMenuRequest`:

```go
// Pseudocode Go di service/repository nusagizi_be
rows, err := db.QueryContext(ctx, queryJoin, userID)
// ...
anakList := []AnakInput{}
catatanMap := map[string]CatatanDokterInput{}

for rows.Scan(&a.ID, &a.Nama, ..., &cd.NamaDokter, ...) {
    anakList = append(anakList, child)

    // Jika anak memiliki catatan dokter aktif (tidak NULL), petakan ke map
    if cd.NamaDokter.Valid {
        catatanMap[child.ID] = doctorNote
    }
}

// Payload siap dikirim ke Python FastAPI engine via HTTP POST
payload := GenerateMenuRequest{
    TanggalMulai:  time.Now().Format("2006-01-02"),
    Anak:          anakList,
    CatatanDokter: catatanMap,
}
```

#### D. Matriks Efisiensi Performa Database

| Pendekatan Query di Go                                                       | Jumlah Query DB |         Beban Latency Network DB          |         Rekomendasi         |
| :--------------------------------------------------------------------------- | :-------------: | :---------------------------------------: | :-------------------------: |
| **N+1 Query Loop** (Query anak lalu query dokter per anak satu per satu)     |     $N + 1$     |         ❌ Sangat Tinggi & Boros          |          Dilarang           |
| **Batch `IN` Query** (`SELECT * FROM catatan_dokter WHERE anak_id IN (...)`) |     2 Query     |               🟡 Cukup Baik               | Alternatif jika tanpa JOIN  |
| **Single `LEFT JOIN`**                                                       |   **1 Query**   | ✅ **Sangat Rendah (Minimal Round-trip)** | **Sangat Direkomendasikan** |

---

## 2. Spesifikasi Endpoint

### 2.1. Identitas Endpoint

| Atribut                         | Nilai                                                                                                                       |
| :------------------------------ | :-------------------------------------------------------------------------------------------------------------------------- |
| **HTTP Method**                 | `POST`                                                                                                                      |
| **Base URL (Python AI Engine)** | `http://localhost:8000` _(internal service, tidak terekspos langsung ke publik)_                                            |
| **Full Path**                   | `/api/v1/menu/generate`                                                                                                     |
| **Full URL (Contoh Internal)**  | `http://nusagizi-ai-engine:8000/api/v1/menu/generate`                                                                       |
| **Content-Type (Request)**      | `application/json`                                                                                                          |
| **Accept (Response)**           | `application/json`                                                                                                          |
| **Execution Mode**              | Synchronous (`def`, bukan `async def`). Dieksekusi di _threadpool_ Starlette agar tidak memblokir event loop utama FastAPI. |
| **Estimated Latency**           | 800 ms – 4 detik tergantung jumlah anak (benchmark lokal, CPU-bound).                                                       |

### 2.2. HTTP Headers

| Header         | Nilai                                              | Status    |
| :------------- | :------------------------------------------------- | :-------- |
| `Content-Type` | `application/json`                                 | **Wajib** |
| `Accept`       | `application/json`                                 | **Wajib** |
| `X-Request-ID` | UUID v4 bebas (direkomendasikan untuk tracing log) | Opsional  |

> [!NOTE]
> Endpoint ini **tidak menggunakan autentikasi** (no `Authorization` header) karena berada di layer internal service-to-service (`nusagizi_be` → `nusagizi_ai`). Keamanan dijamin oleh network boundary / VPC, bukan oleh token.

### 2.3. HTTP Status Code Respons

|         HTTP Status         | Kondisi Pemicu                                                               | Keterangan                                                                                                                                                                                                                                      |
| :-------------------------: | :--------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
|          `200 OK`           | Request valid, menu berhasil digenerate                                      | Body berisi payload menu lengkap 7 hari.                                                                                                                                                                                                        |
|    `200 OK` _(partial)_     | Sebagian anak perlu catatan dokter atau rujukan                              | Anak terhalang tidak ada di `hari[].anak`; ID masuk `hari[].catatan.anak_perlu_catatan_dokter` atau `hari[].catatan.anak_dirujuk`. Anak lain tetap mendapat menu.                                                                               |
|  `200 OK` _(all blocked)_   | Semua anak memerlukan catatan dokter atau seluruhnya harus dirujuk           | Outcome klinis tanpa `hari`: `meta` root (`total_hari`, `jumlah_anak`, `tanggal_mulai`), `anak: []`, `catatan` dengan `anak_perlu_catatan_dokter`/`anak_dirujuk`, dan `pertumbuhan`. Struktur `meta` dan `catatan` mirip respons normal/harian. |
| `422 Unprocessable Entity`  | Payload gagal validasi skema/domain                                          | Galat skema memakai `detail`; galat domain memakai `error` dan rincian terkait.                                                                                                                                                                 |
| `500 Internal Server Error` | Pemeriksaan akhir alergi/pantangan gagal atau kesalahan internal tak terduga | Pemeriksaan keamanan mengembalikan `error` dan `detail`; kegagalan internal mengembalikan pesan generik. Menu tidak dikirim.                                                                                                                    |

> [!WARNING]
> Response `200 OK` **tidak selalu berarti menu berhasil dibuat**. Untuk hasil sebagian, caller (`nusagizi_be`) wajib memeriksa `hari[].catatan.anak_perlu_catatan_dokter` dan `hari[].catatan.anak_dirujuk` pada **setiap hari**. Bila seluruh anak terblokir, respons tidak memiliki `hari`, memiliki `meta` root (`total_hari`, `jumlah_anak`, `tanggal_mulai`), `anak: []`, `catatan` dengan `anak_perlu_catatan_dokter`/`anak_dirujuk`, dan `pertumbuhan`. Hanya galat input memakai HTTP **422**, sedangkan kegagalan pemeriksaan keamanan akhir memakai **500**.

### 2.4. Batas & Batasan (Constraints)

| Parameter                           | Nilai                                                                                      |
| :---------------------------------- | :----------------------------------------------------------------------------------------- |
| Maksimal jumlah anak per request    | Tidak ada batas hard-limit dari engine, tapi praktis **≤ 20 anak** untuk latency wajar     |
| Ukuran maksimal request body        | Tidak dikonfigurasi eksplisit (default FastAPI/Uvicorn: **1 MB**)                          |
| Timeout koneksi (dari Go ke Python) | Diatur di sisi `nusagizi_be` HTTP client (rekomendasi: **30 detik**)                       |
| Concurrent request                  | Ditangani oleh Starlette threadpool (default: `max_workers = min(32, os.cpu_count() + 4)`) |

---

## 3. Desain Skema Request Body

### 3.1. Root Object: `GenerateMenuRequest`

```
POST /api/v1/menu/generate
Content-Type: application/json

{
  "tanggal_mulai": "YYYY-MM-DD" | null,
  "anak": AnakInput[],
  "catatan_dokter": { [id_anak: string]: CatatanDokterInput }
}
```

| Field            | Tipe                             |  Status   | Default | Validasi & Constraint                                                                                                                        |
| :--------------- | :------------------------------- | :-------: | :-----: | :------------------------------------------------------------------------------------------------------------------------------------------- |
| `tanggal_mulai`  | `date` (format ISO `YYYY-MM-DD`) | Opsional  | `null`  | Harus tanggal valid; bila tidak diberikan engine memakai tanggal server.                                                                     |
| `anak`           | `AnakInput[]`                    | **Wajib** |    —    | Array minimal satu anak. Field tidak dikenal ditolak; `resep_dokter` dan `kondisi` juga ditolak dengan pesan khusus.                         |
| `catatan_dokter` | `Dict[str, CatatanDokterInput]`  | Opsional  |  `{}`   | Peta catatan dokter dengan key `id` anak; objek root tidak nullable menurut skema aktif. Model mengizinkan field tambahan (`extra="allow"`). |

---

### 3.2. Objek `AnakInput`

> ⚠️ **Domain Rule Penting**: Objek `AnakInput` **murni** hanya boleh berisi data fisik dan preferensi anak. Field apapun yang berkaitan dengan resep dokter (misal: `resep_dokter`, `kondisi`, `catatan_klinis`) **akan ditolak oleh validator Pydantic** dengan error `422`.

| Field               | Tipe              |  Status   |   Default    | Validasi & Nilai yang Diizinkan                                                                   |
| :------------------ | :---------------- | :-------: | :----------: | :------------------------------------------------------------------------------------------------ |
| `id`                | `string`          | **Wajib** |      —       | Wajib berisi karakter selain spasi dan unik antar anak; satu-satunya kunci identitas anak.        |
| `nama`              | —                 | Diabaikan |      —       | Bila payload lama masih mengirim nama, nilainya dibuang; tidak dipakai atau diteruskan ke output. |
| `sex`               | `string` (enum)   | **Wajib** |      —       | `"boys"` atau `"girls"`.                                                                          |
| `usia_bulan`        | `integer`         | **Wajib** |      —       | Rentang `6`–`60`.                                                                                 |
| `berat_kg`          | `float`           | **Wajib** |      —       | Harus `> 0`.                                                                                      |
| `panjang_cm`        | `float`           | **Wajib** |      —       | Harus `> 0`.                                                                                      |
| `preferensi_harga`  | `string` (enum)   | Opsional  | `"seimbang"` | `"hemat"`, `"seimbang"`, `"premium"`, `"murah"`, `"sedang"`, atau `"mahal"`.                      |
| `alergi`            | `string[]`        | Opsional  |     `[]`     | Daftar kode alergi standar; skema menerima string tanpa enum pembatas.                            |
| `lingkar_kepala_cm` | `float` \| `null` | Opsional  |    `null`    | Lingkar kepala dalam cm.                                                                          |
| `riwayat_berat`     | `float[][]`       | Opsional  |     `[]`     | Riwayat sebagai pasangan `[usia_bulan, berat_kg]`; elemen numerik.                                |
| `edema`             | `boolean`         | Opsional  |   `false`    | Indikator edema.                                                                                  |
| `lila_mm`           | `float` \| `null` | Opsional  |    `null`    | Lingkar lengan atas dalam mm.                                                                     |

---

### 3.3. Objek `CatatanDokterInput`

> Objek ini adalah value dari `catatan_dokter[id_anak]`. Key harus sama persis dengan `anak[].id`.

| Field                  | Tipe                        |  Status   |         Default          | Validasi & Keterangan                                                                                                                                                                       |
| :--------------------- | :-------------------------- | :-------: | :----------------------: | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `nama_dokter`          | `string`                    | **Wajib** |            —             | Minimal 1 karakter.                                                                                                                                                                         |
| `nomor_str`            | `string`                    | **Wajib** |            —             | Minimal 1 karakter.                                                                                                                                                                         |
| `durasi`               | `DurasiInput`               | **Wajib** |            —             | `mulai` dan `selesai` adalah tanggal ISO `YYYY-MM-DD`. Masa berlaku diperiksa per tanggal menu, termasuk kedua batas; anak yang mensyaratkan dokter hanya mendapat menu pada hari tercakup. |
| `target_harian`        | `TargetHarianInput`         | **Wajib** |            —             | Semua nilai harus angka positif (`> 0`); string `"AKG"` tidak diterima skema aktif.                                                                                                         |
| `tekstur`              | `string` \| `null`          | Opsional  |     `"sesuai_umur"`      | String bebas menurut schema; tidak dibatasi enum di Pydantic.                                                                                                                               |
| `tujuan`               | `string` \| `null`          | Opsional  |     `"kejar_tumbuh"`     | String bebas menurut schema; tidak dibatasi enum di Pydantic.                                                                                                                               |
| `bahan_prioritas`      | `BahanPrioritasInput[]`     | Opsional  |           `[]`           | Tiap item berbentuk `{"bahan": string, "maks_per_minggu": integer \| string}`. Keterangan field menyebut 1–7 atau `"setiap_hari"`.                                                          |
| `cara_masak_prioritas` | `CaraMasakPrioritasInput[]` | Opsional  |           `[]`           | Tiap item berbentuk `{"cara": string, "maks_per_minggu": integer \| string}`.                                                                                                               |
| `pantangan_bahan`      | `string[]`                  | Opsional  |           `[]`           | Nama bahan yang dilarang.                                                                                                                                                                   |
| `bumbu_dihindari`      | `string[]`                  | Opsional  |           `[]`           | Bumbu yang tidak boleh digunakan.                                                                                                                                                           |
| `cara_masak_dihindari` | `string[]`                  | Opsional  |           `[]`           | Metode masak yang tidak boleh digunakan.                                                                                                                                                    |
| `batas_gula`           | `BatasGulaGaramInput`       | Opsional  | `{"mode":"sesuai_usia"}` | `mode`: `"sesuai_usia"`, `"dibatasi_khusus"`, `"sesuai usia"`, atau `"dibatasi khusus"`; `maks_g_per_hari` opsional numeric.                                                                |
| `batas_garam`          | `BatasGulaGaramInput`       | Opsional  | `{"mode":"sesuai_usia"}` | Sama seperti `batas_gula`.                                                                                                                                                                  |
| `jadwal_evaluasi`      | `date` \| `null`            | Opsional  |          `null`          | Bila diberikan, format ISO `YYYY-MM-DD`.                                                                                                                                                    |
| `target_evaluasi`      | `string` \| `null`          | Opsional  |          `null`          | Narasi target klinis. Field tambahan lain juga diizinkan di objek ini (`extra="allow"`).                                                                                                    |

#### Sub-Objek: `TargetHarianInput`

| Field         | Tipe                        |  Status   | Keterangan                                                                                        |
| :------------ | :-------------------------- | :-------: | :------------------------------------------------------------------------------------------------ |
| `energi_kkal` | `float` \| `string` ("AKG") | **Wajib** | Total kebutuhan energi per hari dalam kkalori, atau `"AKG"` untuk menggunakan acuan standar usia. |
| `protein_g`   | `float` \| `string` ("AKG") | **Wajib** | Total kebutuhan protein per hari dalam gram, atau `"AKG"`.                                        |
| `lemak_g`     | `float` \| `string` ("AKG") | **Wajib** | Total kebutuhan lemak per hari dalam gram, atau `"AKG"`.                                          |
| `karbo_g`     | `float` \| `string` ("AKG") | **Wajib** | Total kebutuhan karbohidrat per hari dalam gram, atau `"AKG"`.                                    |

---

### 3.4. Contoh Payload Lengkap

```json
{
    "tanggal_mulai": "2026-10-16",
    "anak": [
        {
            "id": "CH001",
            "sex": "boys",
            "usia_bulan": 8,
            "berat_kg": 8.4,
            "panjang_cm": 70.5,
            "preferensi_harga": "seimbang",
            "alergi": ["SOY"]
        },
        {
            "id": "CH002",
            "sex": "girls",
            "usia_bulan": 36,
            "berat_kg": 10.0,
            "panjang_cm": 88.0,
            "preferensi_harga": "seimbang",
            "alergi": [],
            "lingkar_kepala_cm": 47.0,
            "riwayat_berat": [
                [33, 10.2],
                [34, 10.0],
                [35, 9.8],
                [36, 10.0]
            ]
        }
    ],
    "catatan_dokter": {
        "CH002": {
            "nama_dokter": "Dr. Siti Nurhaliza, Sp.A",
            "nomor_str": "9876543210",
            "durasi": { "mulai": "2026-10-01", "selesai": "2026-12-31" },
            "target_harian": {
                "energi_kkal": 1500,
                "protein_g": 30,
                "lemak_g": 54,
                "karbo_g": 224
            },
            "tekstur": "sesuai_umur",
            "bahan_prioritas": [{ "bahan": "telur", "maks_per_minggu": 3 }],
            "cara_masak_prioritas": [{ "cara": "kukus", "maks_per_minggu": "setiap_hari" }],
            "pantangan_bahan": [],
            "bumbu_dihindari": [],
            "cara_masak_dihindari": [],
            "batas_gula": { "mode": "sesuai_usia" },
            "batas_garam": { "mode": "sesuai_usia" },
            "tujuan": "kejar_tumbuh",
            "jadwal_evaluasi": null,
            "target_evaluasi": "Kejar tumbuh (catch-up growth). Berikan porsi kecil tapi sering. Maksimal 30 menit per sesi."
        }
    }
}
```

### 3.5. Contoh Error Response `422` (Validasi Pydantic Gagal)

Terjadi jika field wajib tidak ada, tipe data salah, atau field terlarang disisipkan ke dalam `anak`:

```json
{
    "detail": [
        {
            "type": "missing",
            "loc": ["body", "anak", 0, "id"],
            "msg": "Field required",
            "input": { "sex": "boys" },
            "url": "https://errors.pydantic.dev/2.x/v/missing"
        },
        {
            "type": "enum",
            "loc": ["body", "anak", 1, "sex"],
            "msg": "Input should be 'boys' or 'girls'",
            "input": "male",
            "ctx": { "expected": "'boys' or 'girls'" }
        }
    ]
}
```

---

## 4. Desain Skema Response

Struktur response mengembalikan array 7 hari menu dengan format yang seragam:

```json
{
  "meta": {
    "total_hari": 7,
    "jumlah_anak": 2,
    "tanggal_mulai": "2026-10-16"
  },
  "hari": [
    {
      "meta": {
        "hari_ke": 1,
        "hari_label": "Jumat",
        "tanggal": "2026-10-16",
        "jumlah_sesi": 5,
        "sumber_bahan": "otomatis"
      },
      "anak": [
        {
          "id": "CH001",
          "pertumbuhan": {
            "id": "CH001",
            "usia_bulan": 8,
            "berat_kg": 8.4,
            "panjang_cm": 70.5,
            "z_scores": { "lhfa": -0.05, "wfl": -0.2, "wfa": -0.23 },
            "status": { "lhfa": "normal", "wfl": "normal", "wfa": "normal" },
            "label": { "lhfa": "Normal", "wfl": "Gizi baik", "wfa": "Berat badan normal" },
            "action": "plan",
            "pesan": []
          },
          "kebutuhan": {
            "sumber": "AKG - ASI",
            "energi": 240.0,
            "protein": 8.0,
            "lemak": 10.5,
            "karbo": 31.5,
            "per_sesi": { "energi": 80.0, "protein": 2.6, "lemak": 3.5, "karbo": 10.5 },
            "pesan": []
          },
          "kecukupan": {
            "energi": { "kebutuhan": 240.0, "dari_sesi_utama": 210.0, "dari_selingan": 35.0, "total": 245.0, "persen": 102.1 },
            "protein": { "kebutuhan": 8.0, "dari_sesi_utama": 6.5, "dari_selingan": 1.5, "total": 8.0, "persen": 100.0 },
            "status": "cukup",
            "pesan": null
          },
          "catatan_dokter": null,
          "menu": {
            "sesi": {
              "sarapan": { "bahan": [ ... ], "panduan_masak": { ... }, "makro": { ... }, "pesan": [ ... ] },
              "siang": { ... },
              "malam": { ... }
            },
            "selingan": {
              "selingan_1": { ... },
              "selingan_2": { ... }
            },
            "protein_hari": {
              "per_sesi": { "sarapan": "...", "siang": "...", "malam": "..." },
              "pendamping_hati": null,
              "catatan": []
            }
          }
        },
        {
          "id": "CH002",
          "pertumbuhan": { "action": "plan_with_note", ... },
          "kebutuhan": { "sumber": "catatan dokter", ... },
          "kecukupan": {
            "energi": { ... },
            "protein": { ... },
            "status": "kurang",
            "pesan": "Menu hari ini hanya memenuhi 76% kebutuhan energi..."
          },
          "catatan_dokter": { ... 17 fields resep dokter ... },
          "menu": { ... }
        }
      ],
      "catatan": {
        "peringatan_kecukupan": [ ... ],
        "peringatan": [ ... ],
        "anak_perlu_catatan_dokter": [],
        "anak_dirujuk": []
      }
    }
  ]
}
```

Identitas anak memakai `id` pada profil, `pertumbuhan.id`, dan awalan `catatan.peringatan_kecukupan`. Nama anak tidak dikembalikan. Respons sukses hanya berisi `meta` dan `hari`, tanpa tambahan `error: null`.

Struktur selingan mengikuti `beri_id_selingan()` di `buat_menu.py`:

| Objek                    | Field identitas                    | Contoh                                                   |
| :----------------------- | :--------------------------------- | :------------------------------------------------------- |
| Selingan                 | `id`                               | `s1`, `s2`                                               |
| Bahan selingan           | `slot` (tanpa field `id` tambahan) | `s1a-0`, `s1b-0`, `s2a-0`                                |
| Pengganti bahan selingan | `id`                               | `s1a-1`, `s1a-2`, `s1b-1`                                |
| Bahan sesi utama         | `slot`                             | `karbo`, `protein`, `protein_tambahan`, `sayur`, `lemak` |

Identitas selingan berlaku dalam satu anak dan satu hari. Aturan pertumbuhan mengikuti perubahan di `service.py`:

| Status awal dan catatan dokter                              | Output                                                                                                                 |
| :---------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------- |
| `need_catatan_dokter`, tanpa catatan yang dipakai           | Anak tidak mendapat menu; ID masuk `catatan.anak_perlu_catatan_dokter`                                                 |
| `refer_urgent`, tanpa catatan yang dipakai                  | Anak tidak mendapat menu; objek ID dan pesan masuk `catatan.anak_dirujuk`                                              |
| `need_catatan_dokter` / `refer_urgent`, catatan aktif       | Menu dokter; `action` menjadi `plan_with_note`, pesan menjelaskan penanganan dokter; hasil antropometri tetap terlihat |
| `need_catatan_dokter` / `refer_urgent`, hari di luar durasi | Anak tidak mendapat menu; dicatat sesuai status awalnya                                                                |

ID wajib diisi; tidak ada pengganti dari nama. Kedua daftar bernilai `[]` bila kosong. **Jumlah anak pada `hari[].anak` dapat berbeda antarhari dan caller tidak boleh mengasumsikan jumlah atau daftar ID-nya selalu sama.** Anak dengan catatan dokter yang aktif hanya pada sebagian durasi dapat muncul pada hari aktif dan tidak muncul pada hari di luar durasi; pada hari tersebut ID dicatat sesuai status awalnya. `anak: []` diperbolehkan bila semua anak yang lolos gerbang awal mensyaratkan dokter tetapi catatannya tidak aktif pada tanggal itu. Anak yang terblokir permanen sejak gerbang awal tidak muncul pada hari 1 sampai 7.

Jika seluruh anak terhalang pada gerbang awal, API tetap mengembalikan **200** tanpa `hari` karena ini outcome klinis, bukan kegagalan sistem. Respons root memakai `meta` (`total_hari`, `jumlah_anak`, `tanggal_mulai`), `anak: []`, dan `catatan` dengan daftar `anak_perlu_catatan_dokter`/`anak_dirujuk`; `pertumbuhan` tetap menggunakan `id` anak sebagai kunci.

### 4.1. Contoh Respons All Blocked (Semua Anak Terhalang)

Struktur serupa dengan respons normal, tetapi tanpa `hari` dan dengan `anak: []`:

```json
{
    "meta": {
        "total_hari": 7,
        "jumlah_anak": 2,
        "tanggal_mulai": "2026-10-16"
    },
    "anak": [],
    "catatan": {
        "anak_perlu_catatan_dokter": ["CH002"],
        "anak_dirujuk": [
            {
                "id": "CH001",
                "pesan": ["Rujuk CH001 ke dokter/fasilitas kesehatan."]
            }
        ]
    },
    "pertumbuhan": {
        "CH001": {
            "id": "CH001",
            "action": "refer_urgent",
            "status": { "wfl": "severe_wasting" },
            "pesan": ["Rujuk CH001 ke dokter/fasilitas kesehatan."]
        },
        "CH002": {
            "id": "CH002",
            "action": "need_catatan_dokter",
            "status": { "wfa": "underweight" },
            "pesan": ["CH002 memerlukan catatan dokter sebelum menu dibuat."]
        }
    }
}
```

---

## 5. Rencana Modifikasi Kode (Step-by-Step)

### File 1: [schemas.py](file:///f:/Project/ProjectLomba/nusagizi_ai/schemas.py)

1. **Sesuaikan `AnakInput`**: `id` wajib dan tidak kosong; `nama` dari payload lama diabaikan. `resep_dokter` dan `kondisi` tetap ditolak.
2. **Definisikan `CatatanDokterInput`**:
    - `nama_dokter: str`
    - `nomor_str: str`
    - `durasi: DurasiInput` (`mulai: date`, `selesai: date`)
    - `target_harian: TargetHarianInput` (`energi_kkal: float`, `protein_g: float`, `lemak_g: float`, `karbo_g: float`)
    - `tekstur: str` (default: `"sesuai_umur"`)
    - `tujuan: str` (default: `"kejar_tumbuh"`)
    - `target_evaluasi: Optional[str] = None`
3. **Definisikan `GenerateMenuRequest`**:
    ```python
    class GenerateMenuRequest(BaseModel):
        tanggal_mulai: Optional[date] = None
        anak: list[AnakInput] = Field(..., min_length=1)
        catatan_dokter: dict[str, CatatanDokterInput] = Field(default_factory=dict)
    ```
4. **Definisikan `GenerateMenuResponse`** untuk mencakup respons normal, partial, dan all_blocked:

    ```python
    class GenerateMenuResponse(BaseModel):
        meta: MetaResponse
        hari: Optional[list[HariResponse]] = None
        anak: Optional[list[AnakResponse]] = None
        catatan: Optional[CatatanResponse] = None
        pertumbuhan: Optional[dict[str, PertumbuhanResponse]] = None
    ```

    - Respons normal: `meta` + `hari`
    - Respons all_blocked: `meta` + `anak: []` + `catatan` + `pertumbuhan` (tanpa `hari`)

### File 2: [service.py](file:///f:/Project/ProjectLomba/nusagizi_ai/service.py)

Tambahkan fungsi adaptor _in-memory_ yang tidak membaca/menulis disk:

```python
def generate_menu_in_memory(
    raw_anak: list[dict],
    raw_catatan_dokter: dict[str, dict] | None = None,
    tanggal_mulai: date | None = None,
) -> dict:
    """
    Eksekusi penyusunan menu mingguan (7 hari) secara in-memory.
    Menggunakan cache data statis (_STATIC_TABEL, _STATIC_WHO, dll)
    dan mengembalikan dict hasil setara meals_1 s.d meals_7.
    """
```

Logika yang dijalankan di dalamnya:

1. Validasi `raw_anak` via `validasi_anak()`.
2. Validasi `raw_catatan_dokter` via `CD.validasi_catatan_dokter()` dengan kunci `id` anak. Objek `Anak` memakai ID sebagai kunci internal mesin.
3. Hitung pertumbuhan WHO (`hitung_pertumbuhan()`).
4. Terapkan gerbang per anak: keluarkan anak yang perlu catatan atau rujukan tanpa catatan yang dipakai; catat ID pada daftar sesuai alasannya. Jika tidak ada anak yang lolos gerbang awal, kembalikan struktur `meta` root (`total_hari`, `jumlah_anak`, `tanggal_mulai`), `anak: []`, `catatan` dengan `anak_perlu_catatan_dokter`/`anak_dirujuk`, dan `pertumbuhan` (tanpa `status` dan `blocked_reason`).
5. Hitung target kebutuhan gizi (`hitung_kebutuhan()`).
6. Loop 7 hari:
    - Anak dengan status awal `need_catatan_dokter` / `refer_urgent` dan catatan dokter memakai aksi output `plan_with_note`; menu hanya dibuat pada tanggal catatan aktif. Hari lain dicatat sesuai status awalnya.
    - Susun menu per anak (sarapan, siang, malam, selingan 1, selingan 2); periksa konflik bahan kelompok memakai riwayat protein, pemakaian mingguan, dan riwayat sayur pribadi seperti CLI.
    - Validasi keamanan ganda (restriksi dokter & batas alergen).
    - Panggil `beri_id_selingan()`; bentuk list objek anak tanpa nama dan tambahkan catatan peringatan berkunci ID.
7. Return payload hasil penuh.

### File 3: [main.py](file:///f:/Project/ProjectLomba/nusagizi_ai/main.py)

Perbarui handler endpoint:

```python
@app.post("/api/v1/menu/generate", response_model=GenerateMenuResponse, response_model_exclude_unset=True)
def generate_menu(payload: GenerateMenuRequest):
    anak_raw = [a.to_raw_dict() for a in payload.anak]
    catatan_raw = {k: v.to_raw_dict() for k, v in payload.catatan_dokter.items()} if payload.catatan_dokter else {}

    hasil = generate_menu_in_memory(
        raw_anak=anak_raw,
        raw_catatan_dokter=catatan_raw,
        tanggal_mulai=payload.tanggal_mulai or date.today(),
    )

    if "error" in hasil and "hari" not in hasil:
        galat_input_atau_pertumbuhan = "pertumbuhan" in hasil or "peringatan" in hasil
        return JSONResponse(
            content=hasil,
            status_code=422 if galat_input_atau_pertumbuhan else 500,
        )

    return hasil
```

---

## 6. Verifikasi & Pengujian

1. **Uji Validasi Schema (Pydantic)**:
    - Profil tanpa nama diterima; ID hilang, kosong, atau dobel menghasilkan 422. Nama dari payload lama diabaikan. Catatan dokter harus berkunci ID.
    - Kirim request tanpa `catatan_dokter` $\rightarrow$ harus sukses 200 OK (menu disusun berbasis AKG normal).
    - Kirim request dengan `catatan_dokter` untuk anak yang terdaftar $\rightarrow$ harus sukses 200 OK (menu disusun berbasis resep dokter).
    - Coba selundupkan field `resep_dokter` di dalam `anak[0]` $\rightarrow$ Pydantic/Validator menolak atau mengabaikannya.
2. **Uji Kasus Nyata (Budi & Rina)**:
    - Jalankan request dengan data Budi (normal) dan Rina (kejar tumbuh).
    - Bandingkan ketujuh hari API dengan keluaran CLI memakai input, tanggal, dan seed acak yang sama; periksa ID pertumbuhan, slot bahan selingan, serta ID penggantinya.
3. **Uji Kasus Blocker Klinis**:
    - Gabungkan anak sehat, anak `need_catatan_dokter`, dan anak `refer_urgent` tanpa catatan: hanya anak sehat mendapat menu (200); dua daftar memuat ID anak terhalang sesuai alasannya.
    - Catatan yang aktif sebagian hari hanya membuka menu pada tanggal tercakup untuk anak yang mensyaratkan dokter; aksi output menjadi `plan_with_note`.
    - Semua anak terhalang pada gerbang awal menghasilkan **200** tanpa `hari`, dengan struktur: `meta` root (`total_hari`, `jumlah_anak`, `tanggal_mulai`), `anak: []`, `catatan` berisi `anak_perlu_catatan_dokter`/`anak_dirujuk` (array, mirip respons harian), dan `pertumbuhan`; galat input domain tetap 422; kegagalan pemeriksaan akhir alergi/pantangan menghasilkan 500.

---

## 7. Endpoint Kedua: Recalculate Recipes (Batch Pratinjau Resep)

### 7.1. Latar Belakang & Tujuan

Setelah menu 7 hari di-generate, output memuat daftar `pengganti` (hingga 3 per bahan) untuk setiap slot. Namun, `resep_nama`/`jenis_masakan`/`langkah` di dalam `panduan_masak` dibangun dari bahan yang dipilih sistem, bukan dari penggantinya. Menghitung semua kombinasi bahan × pengganti di muka tidak praktis.

App **DILARANG** mensimulasikan pengganti lewat substitusi placeholder `$Karbo`/`$Protein`/dst. secara ad-hoc di client, karena potongan teks di sekitar placeholder (marinasi, pra-olah, catatan) ditulis khusus untuk bahan yang sedang berlaku.

> [!IMPORTANT]
> Begitu orang tua memilih satu atau beberapa pengganti, app mengirim seluruh pilihan tersebut dalam **satu request batch**. Maksimal ada **5 resep per batch** dan satu batch diproses per pemanggilan endpoint. Setiap hasil harus tetap dipasangkan dengan ID item/konteks asalnya.

Fungsi domain per item: [`hitung_ulang_panduan_masak()`](file:///f:/Project/ProjectLomba/nusagizi_ai/buat_menu.py#L1651). Fungsi ini memanggil `build_panduan_masak()` seperti saat menu pertama dibuat dan melakukan validasi ganda (kode valid, kategori cocok untuk slot, alergen ditolak ulang). Endpoint batch membungkus fungsi tersebut dan **tidak mengubah logika domain**.

### 7.2. Identitas Endpoint & Batas Batch

| Atribut                   | Nilai                                                                                                                                                                                   |
| :------------------------ | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **HTTP Method**           | `POST`                                                                                                                                                                                  |
| **Full Path**             | `/api/v1/menu/recalculate-recipe`                                                                                                                                                       |
| **Content-Type**          | `application/json`                                                                                                                                                                      |
| **Execution Mode**        | Synchronous (`def`), dieksekusi di threadpool Starlette                                                                                                                                 |
| **Ukuran batch**          | 1–5 item `resep` per request; lebih dari 5 ditolak validasi (`422`)                                                                                                                     |
| **Pemrosesan**            | Berurutan, satu item pada satu waktu; bukan paralel tanpa batas                                                                                                                         |
| **Jumlah batch per call** | Tepat satu array batch dalam satu request                                                                                                                                               |
| **Resource**              | Kerja CPU kira-kira bertambah linear terhadap jumlah item; data statis tetap menggunakan cache. Latency aktual harus diukur; estimasi satu item tidak boleh dianggap sebagai SLA batch. |

Batas 5 mengendalikan biaya satu request, tetapi tidak membatasi jumlah request serentak dari banyak client. Terapkan rate/concurrency limit di service atau gateway bila pola trafik memerlukannya.

### 7.3. HTTP Status Code & Aturan Error

|         HTTP Status         | Kondisi                                                   | Keterangan                                                                                     |
| :-------------------------: | :-------------------------------------------------------- | :--------------------------------------------------------------------------------------------- |
|          `200 OK`           | Batch valid diproses, termasuk bila ada item gagal domain | Body memiliki satu result untuk setiap item input. Sukses dan galat domain dapat berdampingan. |
| `422 Unprocessable Entity`  | Bentuk payload salah, batch kosong, atau jumlah item > 5  | Detail validasi Pydantic. Tidak ada item yang diproses.                                        |
| `500 Internal Server Error` | Kegagalan internal tak terduga saat memproses batch       | Pesan generik; catat detail internal di log.                                                   |

Galat domain pada satu item **tidak menggagalkan item lain**. Item tersebut mengembalikan `error`, item lain tetap diproses. Kegagalan internal tak terduga menghentikan request dan menghasilkan `500` (tidak mengembalikan batch sukses parsial yang ambigu).

### 7.4. Desain Request Body (`RecalculateRecipesRequest`)

Setiap item membawa sesi, profil anak pemilik sesi, pilihan pengganti, dan identitas item dari client. Profil anak tetap murni; `catatan_dokter` berada di luar objek anak. Satu item mewakili **satu penggantian pada satu sesi**.

```json
{
  "resep": [
    {
      "request_id": "preview-sarapan-karbo",
      "sesi": {
        "bahan": [
          { "slot": "karbo", "kode": "AR005", "nama": "Beras jagung kuning", "gram_mentah": 8.4, "gram_matang": 25.2 },
          { "slot": "protein", "kode": "HR002", "gram_mentah": 3.6, "gram_matang": 4.3 },
          { "slot": "lemak", "kode": "KR014", "gram_mentah": 3.0, "gram_matang": 3.0 },
          { "slot": "sayur", "kode": "DR038", "gram_mentah": 6.7, "gram_matang": 4.0 }
        ],
        "makro": { "energi": { "target": 80.0, "dapat": 67.9, "persen": 84.9 } }
      },
      "anak": { "id": "CH001", "sex": "boys", "usia_bulan": 8, "berat_kg": 8.4, "panjang_cm": 70.5, "alergi": ["SOY"] },
      "catatan_dokter": null,
      "tanggal_sesi": "2026-10-19",
      "slot": "karbo",
      "kode_pengganti": "AR001",
      "gram_mentah_pengganti": 8.4,
      "gram_matang_pengganti": 25.2
    },
    {
      "request_id": "preview-siang-sayur",
      "sesi": { "bahan": [ ... ], "makro": { "energi": { "target": 80.0 } } },
      "anak": { "id": "CH001", "sex": "boys", "usia_bulan": 8, "berat_kg": 8.4, "panjang_cm": 70.5, "alergi": ["SOY"] },
      "catatan_dokter": null,
      "tanggal_sesi": "2026-10-19",
      "slot": "sayur",
      "kode_pengganti": "DR001",
      "gram_mentah_pengganti": 6.0,
      "gram_matang_pengganti": 4.0
    }
  ]
}
```

`resep` wajib berisi 1–5 item. Maksimum lima dihitung sebagai banyaknya item, bukan banyaknya bahan dalam sesi. Untuk menjaga response deterministik, `request_id` wajib unik dalam satu batch dan dikembalikan apa adanya.

| Field                   | Tipe                         |  Status  | Keterangan                                                                                                           |
| :---------------------- | :--------------------------- | :------: | :------------------------------------------------------------------------------------------------------------------- |
| `resep`                 | `RecalculateRecipeItem[]`    |  Wajib   | Array dengan `min_length=1`, `max_length=5`.                                                                         |
| `request_id`            | `string`                     |  Wajib   | ID korelasi client, unik dalam batch; digunakan untuk memasangkan hasil dengan permintaan.                           |
| `sesi`                  | `SesiInput`                  |  Wajib   | Sesi dari output menu; minimum `bahan[]` dan `makro.energi.target`. Field tambahan output boleh diteruskan.          |
| `anak`                  | `AnakInput`                  |  Wajib   | Profil anak pemilik sesi, sama seperti saat menu dibuat.                                                             |
| `catatan_dokter`        | `CatatanDokterInput \| null` | Opsional | Diterapkan hanya bila aktif pada tanggal sesi.                                                                       |
| `tanggal_sesi`          | `date` (`YYYY-MM-DD`)        | Opsional | Tanggal `hari[N].meta.tanggal`; dipakai untuk validasi masa berlaku catatan dokter, default tanggal server hari ini. |
| `slot`                  | enum                         |  Wajib   | `karbo`, `protein`, `protein_tambahan`, `sayur`, atau `lemak`.                                                       |
| `kode_pengganti`        | `string`                     |  Wajib   | Kode bahan dari entri pengganti terpilih.                                                                            |
| `gram_mentah_pengganti` | `float > 0`                  |  Wajib   | Gram mentah dari pengganti terpilih, digunakan langsung.                                                             |
| `gram_matang_pengganti` | `float > 0`                  |  Wajib   | Gram matang dari pengganti terpilih, digunakan langsung.                                                             |

### 7.5. Desain Response

Response berisi array `hasil` dengan urutan yang sama seperti input. Gunakan `request_id` untuk korelasi; jangan mengandalkan urutan saja.

**Sukses penuh atau parsial (`200`)**:

```json
{
    "hasil": [
        {
            "request_id": "preview-sarapan-karbo",
            "panduan_masak": {
                "usia_label": "puree",
                "tekstur": "puree (halus)",
                "jenis_masakan": "Bubur",
                "resep_nama": "Bubur, Hati Ayam (rebus/kukus)",
                "waktu_masak": "55 menit",
                "cara_masak": { "karbo": "Rebus", "protein": "Rebus", "protein_tambahan": "Kukus", "sayur": "Kukus" },
                "catatan": "Marinasi: ...",
                "bumbu": [{ "nama": "Bawang putih", "satuan": "0.17 g" }],
                "langkah": ["1. PRA-OLAH & MARINASI $ProteinTambahan: ...", "2. Rebus $Karbo ..."]
            }
        },
        {
            "request_id": "preview-siang-sayur",
            "error": "Kode bahan 'TIDAK_ADA' tidak ditemukan di database."
        }
    ]
}
```

Setiap item menghasilkan tepat salah satu dari `panduan_masak` atau `error`. Galat domain yang mungkin: kode bahan tidak ada, kategori tidak cocok, alergen anak, slot tidak ada pada sesi, atau bahan asli sesi tidak valid. App tetap mengganti placeholder `$Karbo`/`$Protein`/`$ProteinTambahan`/`$Sayur`/`$Lemak` memakai bahan dari item sesi yang sama; gram/takaran pada langkah tetap teks literal.

### 7.6. Rencana Modifikasi Kode (Batch)

> Status pada bagian ini adalah **rencana perubahan**, bukan klaim bahwa implementasi kode batch telah selesai.

**File 1: [schemas.py](file:///f:/Project/ProjectLomba/nusagizi_ai/schemas.py)**

- Pertahankan model input sesi yang sudah ada.
- Definisikan `RecalculateRecipeItem` berisi `request_id` dan seluruh field satu item.
- Definisikan `RecalculateRecipesRequest` dengan `resep: list[RecalculateRecipeItem]`, validasi 1–5 item dan `request_id` unik dalam batch.
- Pertahankan validasi field, tanggal, dan angka positif pada setiap item.

**File 2: [service.py](file:///f:/Project/ProjectLomba/nusagizi_ai/service.py)**

- Pertahankan fungsi satu item bila telah tersedia sebagai unit kerja internal.
- Tambahkan `recalculate_recipes_in_memory(items)` yang mengambil referensi cache statis sekali per batch, lalu memproses item **berurutan**.
- Validasi catatan dokter dan bentuk konteks `Anak` untuk setiap item sesuai aturan yang ada.
- Panggil `BM.hitung_ulang_panduan_masak(...)` per item; galat domain menjadi `error` untuk item itu saja, lalu lanjutkan ke item berikutnya.
- Kembalikan `{"hasil": [{"request_id": ..., "panduan_masak": ...} | {"request_id": ..., "error": ...}]}`.
- Jangan mengubah atau membagikan state mutable antar-item; data cache harus diperlakukan read-only.

**File 3: [main.py](file:///f:/Project/ProjectLomba/nusagizi_ai/main.py)**

- Handler `POST /api/v1/menu/recalculate-recipe` menerima `RecalculateRecipesRequest`.
- Serialisasi tiap item dan panggil service batch dalam satu request.
- Kembalikan hasil batch `200`; biarkan validasi schema menghasilkan `422`; kegagalan tak terduga menghasilkan `500` generik dan dicatat di log.

### 7.7. Verifikasi & Pengujian

1. Batch satu item: hasil memiliki satu `request_id` dan satu `panduan_masak`.
2. Batch lima item valid: mengembalikan tepat lima panduan masak, masing-masing cocok dengan item input.
3. Campuran sukses dan galat domain: item gagal memiliki `error`; item lain tetap mengembalikan panduan.
4. Batch kosong dan batch enam item: `422`, service tidak memproses item.
5. `request_id` duplikat: `422`.
6. Uji alergen, kategori, slot tidak ada, dan kode bahan tidak dikenal secara terisolasi per item.
7. Uji catatan dokter aktif dan kedaluwarsa pada tanggal sesi yang berbeda.
8. Uji beban batch 1 dan 5 secara serial serta beberapa request bersamaan; catat p50/p95 latency, CPU, dan memori. Jangan menyatakan SLA `<100 ms` untuk batch tanpa benchmark.
9. Jalankan test domain yang sudah ada dan tambahkan test schema/service/endpoint untuk batch.
