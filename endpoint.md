# NusaGizi — Dokumentasi Endpoint API (v6)

Dokumen ini adalah revisi komprehensif dari dokumentasi API NusaGizi berdasarkan review langsung per endpoint dan sinkronisasi kontrak terkini (termasuk validasi tanggal kalender, streak harian lokal, dan penyesuaian skema). Riwayat revisi:

1. **v3 & v4**: Standarisasi skema request/response, penutupan celah CRUD (endpoint 47–67), konvensi R2 object key, dan pemisahan role.
2. **v5**: Perhitungan on-the-fly untuk status evaluasi grafik pertumbuhan (Z-score) dan milestone.
3. **v6**: Sinkronisasi kontrak tanggal kalender client-driven (`measured_at`, `photo_date`, `start_date`), grouping foto harian zona WIB (`Asia/Jakarta`), evaluasi streak dinamis dashboard, dan penyelarasan route table per `main.go`.

Nomor endpoint asli dipertahankan agar mudah dibandingkan; endpoint yang disesuaikan ditandai **[FIX]** / **[FIX v6]**, endpoint baru ditandai **[BARU]**.

---

## 0. Konvensi Umum

- **Auth**: ditangani provider eksternal (Auth0). Setiap request terautentikasi membawa `user_id` dari token. Role (mother/caregiver) ditentukan dari ada-tidaknya row terkait di `mother_profiles`/`caregiver_profiles` untuk `user_id` tsb.
- **Di luar cakupan dokumen ini**: login, register, refresh token, logout (semua ditangani Auth0). Pembuatan row `users` diasumsikan terjadi otomatis (mis. via Auth0 Action/webhook) saat signup pertama kali — dokumen ini mulai dari endpoint pertama yang dipanggil aplikasi **setelah** row `users` ada, yaitu pemilihan role (lihat endpoint 4/48 di bawah).
- **Format ID**: semua ID adalah UUID (string), termasuk di request body — bukan integer.
- **Format tanggal** (`date`, contoh kolom `birth_date`, `measured_at`, `valid_until`): `DD-MM-YYYY` (contoh: `25-07-2026`).
- **Format timestamp** (`datetime`, contoh kolom `created_at`, `updated_at`): ISO 8601 UTC (contoh: `2026-07-25T09:30:00Z`).
- **Penamaan field**: English snake_case, mengikuti nama kolom database (contoh: `full_name`, `birth_date`).
- **Soft delete**: hanya untuk tabel yang punya kolom `deleted_at` (`users`, `children`, `caregiver_engagements`) — endpoint DELETE terkait melakukan `UPDATE ... SET deleted_at = now()`. Tabel lain (`child_growth_reports`, `child_development_reports`, `child_photos`, `medical_notes`, `contacts`, `notifications`, `ingredient_shopping_items`, dst) **tidak** punya `deleted_at`, sehingga endpoint DELETE-nya melakukan hard delete (baris benar-benar dihapus).
- **Response POST**: kecuali dinyatakan lain, endpoint POST yang membuat resource baru mengembalikan minimal `{ "id": "<uuid>" }` (status `201 Created`), supaya client tidak perlu re-fetch.
- **Response PATCH/DELETE tanpa body**: status `200 OK` dengan body kosong (`-`), kecuali dinyatakan lain.
- **Tidak ada pagination**: endpoint list/riwayat difilter per periode (`month` + `year`) atau age-range, bukan `page`/`limit`. Jika suatu saat volume data jadi masalah, pagination bisa ditambahkan sebagai perubahan terpisah.
- **Base path**: contoh path di dokumen ini pakai konvensi resource-oriented (`/children/{child_id}/...`), sesuaikan dengan prefix API Anda (mis. `/api/v1/...`).
- **HTTP Header**: Seluruh _response_ API secara default sudah disisipkan header `Content-Type: application/json; charset=utf-8` (ditangani secara otomatis oleh framework Gin pada setiap pemanggilan `c.JSON()`).
- **[BARU] Field foto/gambar (`photo_url` / `image_url`) — konvensi R2**: Kecuali dinyatakan lain di Modul 6 (`child_photos`, yang punya mekanisme sendiri), setiap field `photo_url`/`image_url` yang dikirim di **request** POST/PATCH sekarang diisi dengan `object_key` hasil `POST /images/presign-upload` (bukan URL lengkap) — lihat `r2object_connect.md` untuk alur upload 2 tahap (presign → PUT langsung ke R2). Di sisi **response** GET, backend meng-generate URL secara on-the-fly sebelum dikembalikan: presigned GET URL untuk data privat (`users.photo_url`, `children.photo_url`), atau `baseURL + object_key` untuk data publik (`ingredients.image_url`, `cooking_steps.image_url`, `assessment_kpsp_questions.image_url`). Contoh nilai `"https://docs.google.com/"` di beberapa endpoint di bawah adalah placeholder lama — abaikan formatnya, ikuti konvensi ini.

### Format Error Standar

Semua endpoint yang gagal mengembalikan body dengan bentuk yang sama:

```json
{
    "error": {
        "code": "NOT_FOUND",
        "message": "Resource dengan id tsb tidak ditemukan"
    }
}
```

Status code yang dipakai di seluruh dokumen (di tiap endpoint hanya subset yang relevan yang dicantumkan):

| Status | `code`                 | Kapan terjadi                                                                           |
| ------ | ---------------------- | --------------------------------------------------------------------------------------- |
| 400    | `BAD_REQUEST`          | Body/query param tidak valid (format salah, tipe salah, field wajib kosong)             |
| 401    | `UNAUTHORIZED`         | Token tidak ada/tidak valid                                                             |
| 403    | `FORBIDDEN`            | Resource yang diminta bukan milik `user_id` yang login                                  |
| 404    | `NOT_FOUND`            | Resource dengan id di path tidak ditemukan (atau sudah di-soft-delete)                  |
| 409    | `CONFLICT`             | Duplikasi data (mis. `mother_profiles` sudah ada untuk user ini, `email` sudah dipakai) |
| 422    | `UNPROCESSABLE_ENTITY` | Validasi bisnis gagal (mis. `visibility=only` tapi `list_visibility` kosong)            |

---

## 1. Modul: Auth & User Profile

> Alur singkat: user signup/login via Auth0 → row `users` tersedia (di luar cakupan) → aplikasi tanya "Anda ibu atau caregiver?" → panggil endpoint 4 atau 48 untuk membuat profile sesuai role.

### 0. Konfirmasi Email (OTP) **[BARU]**

- **Method & Path**: `POST /confirm-email`
- **Authorization**: Tanpa token (public endpoint)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: Wajib menyertakan `id_token` dari Auth0

```json
{
    "id_token": "eyJhbGciOiJ..."
}
```

| Field    | Type   | Wajib | Keterangan                                |
| -------- | ------ | ----- | ----------------------------------------- |
| id_token | string | Ya    | ID Token dari flow Passwordless OTP Auth0 |

- **Response Body (200)**:

```json
{
    "status": "verified"
}
```

- **Response Error**:

| Status | Kasus                                                |
| ------ | ---------------------------------------------------- |
| 400    | `id_token` wajib diisi atau klaim email tidak ada    |
| 401    | `id_token` tidak valid atau email belum diverifikasi |
| 404    | akun database untuk email ini tidak ditemukan        |
| 500    | gagal memperbarui status verifikasi email            |

### 1. Update profil user

- **Method & Path**: `PATCH /user`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: semua field opsional, kirim hanya yang ingin diubah

```json
{
    "full_name": "ibor alwan",
    "email": "robialwan8@gmail.com",
    "phone_number": "081234567899",
    "gender": "male",
    "photo_url": "profile/8e3b.../a1c2-uuid.webp"
}
```

| Field        | Type   | Wajib | Keterangan                                                                                                                                                             |
| ------------ | ------ | ----- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| full_name    | string | Tidak | Maks 150 karakter                                                                                                                                                      |
| email        | string | Tidak | Harus unik di tabel `users`                                                                                                                                            |
| phone_number | string | Tidak | Maks 20 karakter                                                                                                                                                       |
| gender       | enum   | Tidak | `male` / `female`                                                                                                                                                      |
| photo_url    | string | Tidak | **[BARU]** Diisi `object_key` hasil `POST /images/presign-upload` (kategori `profile`), bukan URL langsung — lihat konvensi R2 di §0. Kirim `""` untuk menghapus foto. |

- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                     |
| ------ | ----------------------------------------- |
| 400    | `email` bukan format email valid          |
| 403    | Tidak relevan (sudah otomatis dari token) |
| 404    | `user_id` tidak ditemukan                 |
| 409    | `email` sudah dipakai user lain           |

### 2. Hapus user (soft delete)

- **Method & Path**: `DELETE /user`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                     |
| ------ | ----------------------------------------- |
| 403    | Tidak relevan (sudah otomatis dari token) |
| 404    | `user_id` tidak ditemukan / sudah dihapus |

- **Catatan**: soft delete — set `users.deleted_at = now()`. Perlu didiskusikan terpisah (di luar scope dokumen ini) apakah `children`/data terkait ikut di-cascade-soft-delete atau tetap ada.

### 3. [BARU] Get profil user sendiri

- **Method & Path**: `GET /user`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:

```json
{
    "id": "8e3b...",
    "full_name": "ibor alwan",
    "gender": "male",
    "email": "robialwan8@gmail.com",
    "phone_number": "081234567899",
    "photo_url": "https://...",
    "has_mother_profile": true,
    "has_caregiver_profile": false
}
```

| Field                 | Type           | Keterangan                                                                                                                                         |
| --------------------- | -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| id                    | UUID           | `users.id`                                                                                                                                         |
| full_name             | string         |                                                                                                                                                    |
| gender                | enum \| null   | `male` / `female`                                                                                                                                  |
| email                 | string         |                                                                                                                                                    |
| phone_number          | string \| null |                                                                                                                                                    |
| photo_url             | string \| null |                                                                                                                                                    |
| has_mother_profile    | boolean        | **[FIX ikutan]** true jika ada row di `mother_profiles` untuk user ini — dipakai FE untuk tahu perlu redirect ke role-selection (47/48) atau tidak |
| has_caregiver_profile | boolean        | idem, untuk `caregiver_profiles`                                                                                                                   |

- **Response Error**:

| Status | Kasus                                     |
| ------ | ----------------------------------------- |
| 403    | Tidak relevan (sudah otomatis dari token) |
| 404    | `user_id` tidak ditemukan                 |

- **Catatan**: ditambahkan agar form edit di endpoint 1 punya data awal untuk di-load. Field `has_mother_profile`/`has_caregiver_profile` ditambahkan di v3 supaya app tahu kapan harus mengarahkan user ke endpoint 4/48.

### 4. [BARU] Daftar sebagai mother (pilih role)

- **Method & Path**: `POST /mother-profiles`
- **Authorization**: `user_id` diambil dari token (bukan dari body)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada — cukup token)
- **Response Body (201)**:

```json
{ "id": "<mother_profile_id>" }
```

- **Response Error**:

| Status | Kasus                                                                    |
| ------ | ------------------------------------------------------------------------ |
| 409    | `mother_profiles` untuk `user_id` ini sudah ada (kolom `user_id` UNIQUE) |

- **Catatan [ASUMSI]**: skema `mother_profiles`/`caregiver_profiles` secara teknis tidak saling eksklusif (satu `user_id` bisa punya baris di keduanya sekaligus). Jika bisnis mewajibkan 1 user = 1 role saja, validasi itu perlu ditambahkan di application layer (bukan dari DB constraint).

### 5. [BARU] Daftar sebagai caregiver (pilih role)

- **Method & Path**: `POST /caregiver-profiles`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada — cukup token)
- **Response Body (201)**:

```json
{ "id": "<caregiver_profile_id>" }
```

- **Response Error**:

| Status | Kasus                                              |
| ------ | -------------------------------------------------- |
| 409    | `caregiver_profiles` untuk `user_id` ini sudah ada |

### 6. [BARU] Get profil mother sendiri

- **Method & Path**: `GET /mother-profiles`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:

```json
{
    "id": "<mother_profile_id>",
    "user_id": "<user_id>",
    "full_name": "...",
    "email": "...",
    "phone_number": "...",
    "photo_url": "...",
    "friend_code": "A3B9K"
}
```

| Field                                     | Type           | Keterangan                                                                                               |
| ----------------------------------------- | -------------- | -------------------------------------------------------------------------------------------------------- |
| id                                        | UUID           | `mother_profiles.id`                                                                                     |
| user_id                                   | UUID           |                                                                                                          |
| full_name, email, phone_number, photo_url | string         | join ke `users`                                                                                          |
| friend_code                               | string \| null | 5 karakter unik kode pertemanan milik mother ini (digunakan pihak lain untuk add friend via Endpoint 49) |

- **Response Error**:

| Status | Kasus           |
| ------ | --------------- |
| 403    | bukan pemilik   |
| 404    | tidak ditemukan |

- **Catatan**: paralel dengan endpoint 56 (`GET /caregiver-profiles/{id}`) yang sebelumnya sudah ada tapi belum ada versi mother-nya — celah ini ditutup di v3. endpoint 56 juga di-[FIX] responsnya (lihat Modul 7) supaya konsisten (ikut join ke `users`).

---

## 2. Modul: Child Profile

### 7. Tambah profil anak [FIX v6]

- **Method & Path**: `POST /children`
- **Authorization**: `mother_profile_id` diambil dari `user_id` yang login (bukan dari body)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "full_name": "ibor",
    "birth_date": "22-07-2026",
    "gender": "male",
    "photo_url": "child-profile/3f9a7c2e-.../a1c2-uuid.webp",
    "height_cm": 89,
    "weight_kg": 12.4,
    "head_circumference_cm": 47,
    "measured_at": "22-07-2026",
    "allergies": {
        "food": ["Kacang", "Telur"],
        "medicine": ["Penisilin"],
        "animal": ["Kucing"],
        "others": ["Debu"]
    },
    "chronic_diseases": ["Diabetes", "PJB"],
    "diets": ["TETP"],
    "favorite_foods": ["Ayam", "Telur", "Naspad"],
    "favorite_textures": ["Finger food", "Makanan keluarga"],
    "notes": "Saya mau menu yang murah"
}
```

| Field                                          | Type            | Wajib | Keterangan                                                                                                                       |
| ---------------------------------------------- | --------------- | ----- | -------------------------------------------------------------------------------------------------------------------------------- |
| full_name                                      | string          | Ya    | Maks 150 karakter                                                                                                                |
| birth_date                                     | date            | Ya    | `DD-MM-YYYY`                                                                                                                     |
| gender                                         | enum            | Ya    | `male` / `female`                                                                                                                |
| photo_url                                      | string          | Tidak | Diisi `object_key` hasil `POST /images/presign-upload` (kategori `child-profile`), bukan URL langsung — lihat konvensi R2 di §0. |
| height_cm                                      | number          | Ya    | > 0 (data pertumbuhan awal, disimpan otomatis ke `child_growth_reports`)                                                         |
| weight_kg                                      | number          | Ya    | > 0 (data pertumbuhan awal, disimpan otomatis ke `child_growth_reports`)                                                         |
| head_circumference_cm                          | number          | Ya    | > 0 (data pertumbuhan awal, disimpan otomatis ke `child_growth_reports`)                                                         |
| measured_at                                    | date            | Ya    | `DD-MM-YYYY` (tanggal kalender pengukuran awal dari lokal HP pengguna)                                                           |
| allergies.food / .medicine / .animal / .others | array\<string\> | Tidak | tiap item -> row `child_allergy_profiles` dengan `category` sesuai key                                                           |
| chronic_diseases                               | array\<string\> | Tidak | -> row `child_chronic_disease_profiles.disease_name`                                                                             |
| diets                                          | array\<string\> | Tidak | -> row `child_diet_profiles.diet_name`                                                                                           |
| favorite_foods                                 | array\<string\> | Tidak | -> row `favorite_food_profiles.food_name`                                                                                        |
| favorite_textures                              | array\<string\> | Tidak | -> row `favorite_texture_profiles.texture_name`                                                                                  |
| notes                                          | string          | Tidak | -> `child.notes_profile`                                                                                                         |

- **Response Body (201)**: `{ "id": "<child_id>" }`
- **Response Error**:

| Status | Kasus                                                                                                                              |
| ------ | ---------------------------------------------------------------------------------------------------------------------------------- |
| 400    | `birth_date` atau `measured_at` bukan tanggal valid (`DD-MM-YYYY`), `gender` bukan enum valid                                      |
| 422    | `full_name`/`birth_date`/`gender`/`measured_at` kosong, atau `height_cm`/`weight_kg`/`head_circumference_cm` tidak diisi atau <= 0 |

- **Catatan [FIX v6]**:
    - Field input menggunakan konvensi English snake_case (`full_name`, `birth_date`, dst).
    - Initial growth report (`height_cm`, `weight_kg`, `head_circumference_cm`) dibuat secara atomik dalam transaksi database yang sama dengan `child`. Kolom `measured_at` **wajib** diisi tanggal kalender dari input `measured_at` client (tanpa fallback jam server).
    - Validasi: `height_cm`, `weight_kg`, `head_circumference_cm` wajib diisi angka riil > 0, serta `measured_at` wajib ada (HTTP 422 `UNPROCESSABLE_ENTITY`). Format `birth_date` dan `measured_at` harus valid `DD-MM-YYYY` (HTTP 400 `BAD_REQUEST`).
    - Setelah profil anak berhasil dibuat, backend secara otomatis men-generate menu 7 hari pertama untuk keluarga secara silent di background/asynchronous (tanpa mem-block response HTTP client dan tanpa mengirimkan notifikasi ke caregiver maupun inbox notifikasi).
- **[BARU] Catatan foto saat create**: karena `child_id` belum ada saat Flutter memanggil `POST /images/presign-upload` (endpoint ini dipanggil sebelum `POST /children`), `owner_id` pada request presign untuk kategori `child-profile` boleh dikosongkan — backend cukup generate `object_key` unik (mis. pakai UUID acak sebagai pengganti folder), tidak wajib folder-nya sama persis dengan `child_id` final.

### 8. Update profil anak

- **Method & Path**: `PATCH /children/{child_id}`
- **Auth [FIX]**: divalidasi lewat `child_id` — pastikan `children.mother_profile_id` terhubung ke `mother_profiles.user_id` yang login. (Dokumentasi lama menyebut "berdasarkan user_id", tapi tabel `children` tidak punya kolom `user_id` sama sekali.)
- **Path Params**:

| Field    | Type | Keterangan |
| -------- | ---- | ---------- |
| child_id | UUID |            |

- **Query Params**: `-` (tidak ada)
- **Request Body**: sama seperti endpoint 7, semua field opsional (hanya kirim yang mau diubah)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                      |
| ------ | ------------------------------------------ |
| 403    | `child_id` bukan milik mother yang login   |
| 404    | `child_id` tidak ditemukan / sudah dihapus |

- **Catatan**: untuk field turunan (`allergies`, `chronic_diseases`, `diets`, `favorite_foods`, `favorite_textures`), strategi update disarankan replace-all (hapus semua row lama untuk child tsb, insert ulang dari array baru) supaya tidak perlu diff per-item.
- **[BARU] Catatan foto saat update**: berbeda dari endpoint 7, di sini `child_id` sudah ada — jadi `owner_id` pada request `POST /images/presign-upload` **wajib** diisi `child_id` yang sebenarnya (bukan dikosongkan). `photo_url` di body mengikuti konvensi R2 yang sama seperti endpoint 7 (isi `object_key`, bukan URL langsung).

### 9. [BARU] Hapus profil anak (soft delete)

- **Method & Path**: `DELETE /children/{child_id}`
- **Authorization**: pastikan `child.mother_profile_id` milik `user_id` yang login
- **Path Params**:

| Field    | Type | Keterangan |
| -------- | ---- | ---------- |
| child_id | UUID |            |

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                           |
| ------ | ------------------------------- |
| 403    | bukan milik mother yang login   |
| 404    | tidak ditemukan / sudah dihapus |

- **Catatan**: soft delete — set `child.deleted_at = now()`.

### 10. [BARU] Get detail profil anak

- **Method & Path**: `GET /children/{child_id}/profile`
- **Authorization**: pastikan `child.mother_profile_id` milik `user_id` yang login (mother) atau ada `caregiver_engagements` aktif untuk `child_id` ini (caregiver)
- **Path Params**:

| Field    | Type | Keterangan |
| -------- | ---- | ---------- |
| child_id | UUID |            |

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: bentuk sama persis dengan request body endpoint 7, plus `id` — supaya bisa langsung dipakai sebagai initial state form edit (endpoint 8):

```json
{
    "id": "<child_id>",
    "full_name": "ibor",
    "birth_date": "22-07-2026",
    "gender": "male",
    "photo_url": "https://docs.google.com/",
    "streak_days": 12,
    "allergies": {
        "food": ["Kacang", "Telur"],
        "medicine": ["Penisilin"],
        "animal": ["Kucing"],
        "others": ["Debu"]
    },
    "chronic_diseases": ["Diabetes", "PJB"],
    "diets": ["TETP"],
    "favorite_foods": ["Ayam", "Telur", "Naspad"],
    "favorite_textures": ["Finger food", "Makanan keluarga"],
    "notes": "Saya mau menu yang murah"
}
```

| Field        | Type    | Keterangan                          |
| ------------ | ------- | ----------------------------------- |
| streak_days  | integer | `child.streak_days`                 |
| (field lain) | —       | sama seperti tabel field endpoint 7 |

- **Response Error**:

| Status | Kasus                                                              |
| ------ | ------------------------------------------------------------------ |
| 403    | bukan mother pemilik / caregiver yang tidak punya engagement aktif |
| 404    | tidak ditemukan / sudah dihapus                                    |

- **Catatan**: celah dari v2 — sebelumnya tidak ada endpoint untuk mengambil profil anak secara lengkap (yang ada hanya ringkasan dashboard di endpoint 65, yang fieldnya jauh lebih sedikit).

### 11. [BARU] GetListChild (berdasarkan user login (mother/caregiver))

- **Method & Path**: `GET /children`
- **Authorization**: Mengambil data anak milik mother profile atau yang sedang diasuh oleh caregiver profile dari `user_id` yang login
- **Path Params**: `-` (tidak ada)

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX] (200)**: (Dijamin selalu mengembalikan `[]` bukan `null` jika data kosong)

```json
[
    {
        "id": "...",
        "full_name": "ibor",
        "birth_date": "2024-08-15",
        "age": "2 tahun 3 bulan",
        "gender": "male",
        "photo_url": "..."
    }
]
```

| Field       | Type           | Keterangan                |
| ----------- | -------------- | ------------------------- |
| id          | UUID           |                           |
| full_name   | string         |                           |
| birth_date  | date           | format: `YYYY-MM-DD`      |
| age         | string         | format: "X tahun Y bulan" |
| gender      | enum           |                           |
| photo_url   | string \| null |                           |
| mother_name | string         |                           |

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |

- **Catatan**: versi ringan dari endpoint 65 (dashboard) — dipakai untuk kebutuhan seperti dropdown/switcher pilih anak, tanpa perlu join ke growth/nutrition/KPSP yang lebih berat. Bentuk response-nya sengaja disamakan dengan endpoint 57 (list anak versi caregiver) untuk konsistensi antar-role.

### 12. [BARU] GetChild (ringan)

- **Method & Path**: `GET /children/{child_id}`
- **Authorization**: Bebas (selama token valid) — tidak ada cek ownership / engagement (agar caregiver bisa melihat profil anak saat validasi QR checkin)
- **Path Params**:

| Field    | Type | Keterangan |
| -------- | ---- | ---------- |
| child_id | UUID |            |

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:

```json
{
    "id": "<child_id>",
    "full_name": "ibor",
    "birth_date": "22-07-2026",
    "gender": "male",
    "photo_url": "https://docs.google.com/",
    "streak_days": 12,
    "mother_name": "Siti Rahayu"
}
```

- **Response Error**:

| Status | Kasus                                                              |
| ------ | ------------------------------------------------------------------ |
| 403    | bukan mother pemilik / caregiver yang tidak punya engagement aktif |
| 404    | tidak ditemukan / sudah dihapus                                    |

---

## 3. Modul: Child Growth

### 📖 Algoritma Perhitungan Status Pertumbuhan Anak (WHO LMS)

#### Ringkasan Algoritma LMS

Sistem menggunakan metode LMS (Lambda, Median, Coefficient of Variation) dari dataset WHO untuk menghitung Z-Score pertumbuhan anak.

**Rumus Z-Score:**

- Jika L ≠ 0: `Z = (((X / M)^L) - 1) / (L × S)`
- Jika L = 0: `Z = ln(X / M) / S`
  _(X = hasil pengukuran anak)_

> **Catatan (v4):** Z-Score kini **dihitung secara on-the-fly di server (service layer)** saat data diminta, bukan lagi disimpan di database. Tabel `child_growth_analyses` telah dihapus. Ini memastikan data grafik selalu valid tanpa perlu update row tersendiri setiap kali ada perbaikan data historis.

**Klasifikasi Status:**

- **Normal**: -2 ≤ Z ≤ +2
- **Berisiko**: -3 ≤ Z < -2 atau +2 < Z ≤ +3
- **Sangat Buruk**: Z < -3 atau Z > +3

---

### Indikator & Dataset WHO

| Indikator | Input Parameter      | Nilai X (Pengukuran) | Dataset                       | Parameter Pencarian  |
| --------- | -------------------- | -------------------- | ----------------------------- | -------------------- |
| **BB/U**  | Usia, BB             | Berat Badan          | WFA                           | Usia                 |
| **BB/TB** | Usia, BB, TB/PB      | Berat Badan          | WFL (<24 bln) / WFH (≥24 bln) | Tinggi/Panjang Badan |
| **TB/U**  | Usia, TB/PB          | Tinggi/Panjang Badan | LHFA                          | Usia                 |
| **LK/U**  | Usia, Lingkar Kepala | Lingkar Kepala       | HCFA                          | Usia                 |
| **IMT/U** | Usia, BB, TB         | BMI (BB / TB²)       | BFA                           | Usia                 |

_(Semua indikator juga membutuhkan parameter Jenis Kelamin untuk memilih tabel)_

**Alur:** Input → Tentukan Dataset → Cari Baris (berdasarkan Usia/Tinggi) → Ambil L, M, S → Hitung Z-Score → Klasifikasi Status

**Referensi:** WHO Child Growth Standards (2006)

### 13. Get child_growth_reports terbaru

- **Method & Path**: `GET /children/{child_id}/growth-reports/latest`
- **Authorization**: `child_growth_reports` sesuai `child_id`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:

```json
{
    "id": "...",
    "measured_at": "04-05-2026",
    "weight_kg": 12.4,
    "height_cm": 89,
    "head_circumference_cm": 47,
    "status": "Berisiko",
    "description": "Pertumbuhan anak berada di rentang berisiko pada salah satu atau lebih aspek pengukuran. Konsultasikan dengan dokter atau ahli gizi untuk evaluasi lebih lanjut."
}
```

| Field                 | Type   | Keterangan                                                                        |
| --------------------- | ------ | --------------------------------------------------------------------------------- |
| id                    | UUID   |                                                                                   |
| measured_at           | date   |                                                                                   |
| weight_kg             | number |                                                                                   |
| height_cm             | number |                                                                                   |
| head_circumference_cm | number |                                                                                   |
| status                | string | Hasil agregat terburuk dari 5 indikator WHO: `Normal`, `Berisiko`, `Sangat Buruk` |

- **Catatan [FIX v5]**: Field `status` dihitung on-the-fly menggunakan Z-Score WHO LMS dari 5 indikator sekaligus. Status yang dikembalikan adalah yang terburuk (_worst-case_) di antara semua indikator:
    - **`Sangat Buruk`**: Jika terdapat _minimal satu_ indikator dengan Z-Score < -3 atau > +3.
    - **`Berisiko`**: Jika terdapat _minimal satu_ indikator dengan Z-Score berada di rentang [-3, -2) atau (2, 3].
    - **`Normal`**: Jika _semua_ indikator memiliki Z-Score di dalam rentang aman [-2, +2].

    Indikator yang dievaluasi:
    1. Weight-for-Age (BB/U)
    2. Height-for-Age (PB/U atau TB/U)
    3. Weight-for-Height (BB/PB atau BB/TB)
    4. BMI-for-Age (IMT/U)
    5. Head-Circumference-for-Age (LK/U)

- **Response Error**:

| Status | Kasus                                                                       |
| ------ | --------------------------------------------------------------------------- |
| 403    | `child_id` bukan milik user yang login                                      |
| 404    | `child_id` tidak ditemukan, atau belum ada record growth report sama sekali |

### 14. Get child_growth_analyses (filter age-range & analysis_type) [FIX]

- **Method & Path**: `GET /children/{child_id}/growth-analyses`
- **Authorization**: `child_growth_analyses` yang `child_growth_report_id`-nya milik `child_id` ybs
- **Path Params**: `child_id` (UUID)
- **Query Params [FIX v4: dijadikan wajib]**:

| Field         | Type | Wajib | Keterangan                                                                                                                                                                                      |
| ------------- | ---- | ----- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| analysis_type | enum | Ya    | salah satu dari `weight_for_age`, `height_for_age`, `weight_for_height`, `bmi_for_age`, `head_circumference_for_age`                                                                            |
| age_range     | enum | Ya    | `0-24` atau `24-60` (satuan **bulan usia anak**, dihitung dari `child.birth_date` ke `child_growth_reports.measured_at`; usia 24 bulan termasuk pada `0-24` dan `24-60` agar grafik tersambung) |

- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**:

```json
{
    "data_points": [
        { "x": 2, "y": 5.5 },
        { "x": 3, "y": 6.2 },
        { "x": 4, "y": 7.1 }
    ],
    "message": {
        "title": "Normal",
        "description": "Kondisi anak berada dalam rentang normal. Pertahankan pola asuh dan nutrisi yang baik."
    }
}
```

| Field               | Type            | Keterangan                                                                                 |
| ------------------- | --------------- | ------------------------------------------------------------------------------------------ |
| data_points         | array of object | Berisi koordinat grafik pertumbuhan                                                        |
| data_points[].x     | number          | Sumbu X: biasanya usia (bulan), kecuali `weight_for_height` (menggunakan tinggi badan, cm) |
| data_points[].y     | number          | Sumbu Y: hasil pengukuran (kg atau cm) sesuai `analysis_type`                              |
| message             | object \| null  | Kesimpulan status pertumbuhan dari titik terakhir (latest measurement)                     |
| message.title       | string          | Klasifikasi status (contoh: "Normal", "Berisiko")                                          |
| message.description | string          | Deskripsi atau saran singkat terkait status pertumbuhan saat ini                           |

- **Response Error**:

| Status | Kasus                                                                        |
| ------ | ---------------------------------------------------------------------------- |
| 400    | `analysis_type`/`age_range` tidak dikirim, atau bukan salah satu nilai valid |
| 403    | `child_id` bukan milik user yang login                                       |
| 404    | `child_id` tidak ditemukan                                                   |

- **Catatan [FIX v4]**: Z-Score sekarang dihitung secara on-the-fly dan menghasilkan respons berbentuk JSON object (`data_points` dan `message`). Sumbu X pada `data_points` menyesuaikan indikator: untuk indikator BB/TB, sumbu X adalah panjang/tinggi badan (`height_cm`), sedangkan indikator lain menggunakan usia dalam bulan (`age_months`). Pesan (`message`) didapatkan dengan menghitung Z-Score dari titik pengukuran paling terakhir.

### 15. Get riwayat child_growth_reports

- **Method & Path**: `GET /children/{child_id}/growth-reports`
- **Authorization**: sesuai `child_id`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada — dikembalikan semua, diurutkan `measured_at` terbaru dulu)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:

```json
[
    {
        "id": "...",
        "measured_at": "04-05-2026",
        "weight_kg": 12.4,
        "height_cm": 89,
        "head_circumference_cm": 47,
        "status": "Normal",
        "description": "Pertumbuhan anak berada dalam rentang normal di semua aspek. Pertahankan pola makan seimbang dan pemantauan rutin."
    }
]
```

- **Catatan [FIX v5]**: Setiap item dalam array kini menyertakan `status` dan `description` yang dihitung on-the-fly (aturan sama seperti endpoint 13). Tidak ada pagination — semua riwayat dikembalikan sekaligus.

- **Response Error**:

| Status | Kasus                                  |
| ------ | -------------------------------------- |
| 403    | `child_id` bukan milik user yang login |
| 404    | `child_id` tidak ditemukan             |

### 16. Tambah child_growth_reports

- **Method & Path**: `POST /children/{child_id}/growth-reports`
- **Authorization**: hanya menyimpan `child_id` yang sesuai
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body [FIX]**:

```json
{
    "measured_at": "04-05-2026",
    "height_cm": 89,
    "weight_kg": 12.4,
    "head_circumference_cm": 47
}
```

| Field                 | Type   | Wajib | Keterangan     |
| --------------------- | ------ | ----- | -------------- |
| measured_at           | date   | Ya    | `DD-MM-YYYY`   |
| height_cm             | number | Tidak | > 0 jika diisi |
| weight_kg             | number | Tidak | > 0 jika diisi |
| head_circumference_cm | number | Tidak | > 0 jika diisi |

- **Response Body (201)**: `{ "id": "<growth_report_id>" }`
- **Response Error**:

| Status | Kasus                                                                            |
| ------ | -------------------------------------------------------------------------------- |
| 400    | `measured_at` bukan tanggal valid                                                |
| 422    | salah satu dari `height_cm`/`weight_kg`/`head_circumference_cm` diisi angka <= 0 |
| 403    | `child_id` bukan milik user yang login                                           |

### 17. [BARU] Edit child_growth_reports

- **Method & Path**: `PATCH /growth-reports/{child_growth_report_id}`
- **Authorization**: `child_growth_report_id` -> `child_id` -> `mother_profile_id` harus milik user yang login
- **Path Params**:

| Field                  | Type | Keterangan |
| ---------------------- | ---- | ---------- |
| child_growth_report_id | UUID |            |

- **Query Params**: `-` (tidak ada)
- **Request Body**: sama seperti endpoint 16, semua field opsional
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |
| 422    | nilai <= 0                  |

- **Catatan**: dipakai untuk koreksi salah input (mis. salah ketik berat badan). Pembaruan data pengukuran akan otomatis tercermin pada status yang dihitung ulang saat data berikutnya diminta.

### 18. [BARU] Hapus child_growth_reports

- **Method & Path**: `DELETE /growth-reports/{child_growth_report_id}`
- **Authorization**: sama seperti endpoint 17
- **Path Params**:

| Field                  | Type | Keterangan |
| ---------------------- | ---- | ---------- |
| child_growth_report_id | UUID |            |

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan**: hard delete (`child_growth_reports` tidak punya `deleted_at`).

---

## 4. Modul: Child Development (KPSP)

**Algoritma bersama untuk endpoint 19(GET), 23(CREATE), 24(UPDATE)**.

```
KPSP_PERIODS = [3, 6, 9, 12, 15, 18, 21, 24, 30, 36, 42, 48, 54, 60]  // bulan
age_months   = umur anak sekarang, dihitung dari birth_date

month_target = periode TERBESAR di KPSP_PERIODS yang <= age_months
               jika age_months < 3 -> month_target = 3

kpsp_score   = jumlah jawaban "true" dari 10 pertanyaan (skala 0-10)

status =
    jika kpsp_score 9-10 -> "Sesuai Usia"
    jika kpsp_score 7-8  -> "Perkembangan meragukan"
    jika kpsp_score <= 6 -> "Kemungkinan penyimpangan"

next_period  = periode TERKECIL di KPSP_PERIODS yang > age_months
next_check_date =
    jika next_period ada  -> birth_date + next_period bulan   (format DD-MM-YYYY)
    jika tidak ada (age_months >= 60, periode terakhir sudah dikerjakan)
                          -> literal string "done"
```

Contoh: usia 7 bulan -> `month_target=6`, `next_check_date` = usia 9 bulan (2 bulan lagi). Usia 2 bulan -> `month_target=3`, `next_check_date` = usia 3 bulan (bulan depan).

### 19. Get child_development_reports terbaru + 4 domain

- **Method & Path**: `GET /children/{child_id}/development-reports/latest`
- **Authorization**: sesuai `child_id`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:
  _Jika data ditemukan:_

```json
{
    "id": "...",
    "kpsp_score": 8,
    "next_check_date": "25-08-2026",
    "status": "Sesuai Usia",
    "created_at": "...",
    "kpsp_answers_count": 10,
    "domains": [
        {
            "developmental_domain": "gross_motor_skills",
            "total_question": 3,
            "true_answer": 2
        },
        {
            "developmental_domain": "fine_motor_skills",
            "total_question": 3,
            "true_answer": 2
        },
        {
            "developmental_domain": "speech_and_language",
            "total_question": 3,
            "true_answer": 2
        },
        {
            "developmental_domain": "socialization",
            "total_question": 3,
            "true_answer": 2
        }
    ]
}
```

_Jika belum ada laporan perkembangan sama sekali:_

```json
null
```

| Field                          | Type           | Keterangan                                                                                 |
| ------------------------------ | -------------- | ------------------------------------------------------------------------------------------ |
| id                             | UUID           |                                                                                            |
| kpsp_score                     | integer        | 0-10                                                                                       |
| next_check_date                | date \| "done" |                                                                                            |
| status                         | string         | "Sesuai Usia", "Perkembangan meragukan", atau "Kemungkinan penyimpangan"                   |
| created_at                     | datetime       |                                                                                            |
| domains[].developmental_domain | enum           | 4 aspek: `gross_motor_skills`, `fine_motor_skills`, `speech_and_language`, `socialization` |
| domains[].total_question       | integer        | jumlah pertanyaan di domain ini untuk `month_target` ybs                                   |
| domains[].true_answer          | integer        | jumlah jawaban `true` di domain ini                                                        |

- **Response Error**:

| Status | Kasus                                  |
| ------ | -------------------------------------- |
| 403    | `child_id` bukan milik user yang login |

- **Catatan [FIX v4]**: v3 mengembalikan raw list jawaban per domain lalu FE yang menghitung `total_question`/`true_answer`. Diubah jadi agregasi di query (`GROUP BY developmental_domain`, `COUNT(*)` untuk `total_question`, `COUNT(*) FILTER (WHERE answer = true)` untuk `true_answer`) — lebih baik dari sisi performa karena payload jauh lebih kecil dan logic agregasi cukup ditulis sekali di backend, tidak diulang di tiap platform client (mobile/web). Data akan mengembalikan `null` (200) apabila anak belum memiliki laporan.

### 20. Get riwayat asesmen KPSP

- **Method & Path**: `GET /children/{child_id}/development-reports`
- **Authorization**: sesuai `child_id`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**: Array dari riwayat hasil asesmen (list `child_development_reports`)

```json
[
    {
        "id": "...",
        "kpsp_score": 8,
        "month_target": 24,
        "status": "Sesuai Usia",
        "created_at": "..."
    }
]
```

| Field        | Type     | Keterangan                                                               |
| ------------ | -------- | ------------------------------------------------------------------------ |
| id           | UUID     |                                                                          |
| kpsp_score   | integer  |                                                                          |
| month_target | integer  |                                                                          |
| status       | string   | "Sesuai Usia", "Perkembangan meragukan", atau "Kemungkinan penyimpangan" |
| created_at   | datetime |                                                                          |

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | `child_id` tidak ditemukan  |

### 21. Get detail hasil asesmen KPSP

- **Method & Path**: `GET /development-reports/{child_development_report_id}`
- **Authorization**: `child_development_reports` sesuai `child_id` milik mother/caregiver yang login
- **Path Params**: `child_development_report_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**:

```json
{
    "id": "...",
    "kpsp_score": 8,
    "month_target": 24,
    "status": "Sesuai Usia",
    "kpsp_answers_count": 10,
    "recommended_actions": [{ "recommended_action_id": "...", "assessment_kpsp_question_id": "...", "title": "...", "action_text": "..." }],
    "domains": [
        {
            "developmental_domain": "gross_motor_skills",
            "total_question": 3,
            "true_answer": 2
        },
        {
            "developmental_domain": "fine_motor_skills",
            "total_question": 3,
            "true_answer": 2
        },
        {
            "developmental_domain": "speech_and_language",
            "total_question": 3,
            "true_answer": 2
        },
        {
            "developmental_domain": "socialization",
            "total_question": 3,
            "true_answer": 2
        }
    ]
}
```

| Field                                                     | Type                 | Keterangan                                                                                    |
| --------------------------------------------------------- | -------------------- | --------------------------------------------------------------------------------------------- |
| id                                                        | UUID                 |                                                                                               |
| kpsp_score                                                | integer              |                                                                                               |
| month_target                                              | integer              | **[FIX v4]** menggantikan `next_check_date` (dihapus — tidak relevan di halaman detail hasil) |
| status                                                    | string               | "Sesuai Usia", "Perkembangan meragukan", atau "Kemungkinan penyimpangan"                      |
| recommended_actions[].id/title/action_text                | UUID/string/string   |                                                                                               |
| domains[].developmental_domain/total_question/true_answer | enum/integer/integer | **[FIX v4]** disamakan dengan format agregat endpoint 19                                      |

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan [FIX v4]**: `recommended_actions` yang tampil **hanya rekomendasi aksi untuk domain (`developmental_domain`) yang memiliki performa terburuk** (yaitu domain dengan rasio `true_answer / total_question` paling kecil). Jika sebelumnya mengambil semua rekomendasi, kini difilter secara spesifik untuk domain yang paling butuh stimulasi.

### 22. Get pertanyaan assessment_kpsp_questions

- **Method & Path**: `GET /assessment-kpsp-questions`
- **Path Params**: `-` (tidak ada)
- **Query Params [FIX]**:

| Field        | Type    | Wajib | Keterangan                                                                                                                                   |
| ------------ | ------- | ----- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| month_target | integer | Ya    | salah satu dari `3,6,9,12,15,18,21,24,30,36,42,48,54,60` — sebelumnya tidak ada filter di dokumentasi lama, padahal soal berbeda per periode |

- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**: Array dari `assessment_kpsp_questions` — field `month_target` ditambahkan ke tiap item response

```json
[
    {
        "id": "...",
        "month_target": 3,
        "developmental_domain": "gross_motor_skills",
        "question_text": "...",
        "image_url": "https://pub-f0...r2.dev/questions/draw-line.png"
    }
]
```

- **Response Error**:

| Status | Kasus                                       |
| ------ | ------------------------------------------- |
| 400    | `month_target` bukan salah satu nilai valid |

### 23. Simpan hasil asesmen KPSP (create)

- **Method & Path**: `POST /children/{child_id}/development-reports`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body [FIX v4: `assessment_kpsp_answer` -> `answer`; `month_target` dikirim kembali oleh client]**:

```json
{
    "month_target": 24,
    "list_answer": [
        {
            "assessment_kpsp_question_id": "021f1136-d24a-4e32-aaa8-cca24b9e608d",
            "answer": true
        },
        {
            "assessment_kpsp_question_id": "03b996b5-1377-4a91-a0ba-5632526e1c09",
            "answer": false
        }
    ]
}
```

| Field                                     | Type            | Wajib | Keterangan                                             |
| ----------------------------------------- | --------------- | ----- | ------------------------------------------------------ |
| month_target                              | integer         | Ya    | salah satu dari 3,6,9,12,15,18,21,24,30,36,42,48,54,60 |
| list_answer                               | array\<object\> | Ya    | wajib 10 item (10 pertanyaan)                          |
| list_answer[].assessment_kpsp_question_id | UUID            | Ya    |                                                        |
| list_answer[].answer                      | boolean         | Ya    |                                                        |

- **Response Body (201)**: `{ "id": "<child_development_report_id yang baru dibuat>" }`
- **Response Error**:

| Status | Kasus                                                                                                                     |
| ------ | ------------------------------------------------------------------------------------------------------------------------- |
| 422    | `list_answer` bukan 10 item, atau ada `assessment_kpsp_question_id` yang tidak match periode `month_target` anak saat ini |
| 403    | `child_id` bukan milik user yang login                                                                                    |

- **Catatan [FIX v4]**: `month_target` dikirim oleh client di body request, lalu divalidasi terhadap `child.birth_date` memakai algoritma di atas modul ini; `kpsp_score` & `next_check_date` tetap dihitung 100% di server. Alur pembuatan ID: server men-generate UUID baru untuk `child_development_report_id` **sebelum** proses insert, lalu UUID yang sama itu dipakai sebagai foreign key `child_development_report_id` di setiap row `assessment_kpsp_answers` yang diinsert dalam satu transaksi — jadi client tidak perlu (dan tidak boleh) generate/kirim ID ini. Setelah semua 10 soal dijawab, sistem juga insert ke `development_report_recommendations` untuk tiap pertanyaan yang dijawab `false`.

### 24. Update hasil asesmen KPSP terbaru

- **Method & Path**: `PATCH /children/{child_id}/development-reports/{child_development_report_id}`
- **Path Params**: `child_id` (UUID), `child_development_report_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "list_answer": [
        {
            "assessment_kpsp_question_id": "021f1136-d24a-4e32-aaa8-cca24b9e608d",
            "answer": true
        }
    ]
}
```

| Field       | Type            | Wajib | Keterangan                                 |
| ----------- | --------------- | ----- | ------------------------------------------ |
| list_answer | array\<object\> | Ya    | boleh partial (hanya jawaban yang berubah) |

- **Response Body (200)**: `{ "id": "<child_development_report_id yang (baru) di update>" }`
- **Response Error**:

| Status | Kasus                                         |
| ------ | --------------------------------------------- |
| 403    | bukan milik user yang login                   |
| 404    | `child_development_report_id` tidak ditemukan |

- **Catatan**: `kpsp_score`, `next_check_date`, dan `development_report_recommendations` dihitung ulang. Dipanggil saat mother mengulangi asesmen.

### 25. Get checklist_milestone_tasks

- **Method & Path**: `GET /checklist-milestone-tasks`
- **Path Params**: `-` (tidak ada)
- **Query Params**:

| Field        | Type    | Wajib                     | Keterangan                           |
| ------------ | ------- | ------------------------- | ------------------------------------ |
| month_target | integer | Ya                        | salah satu dari 14 nilai valid       |
| child_id     | UUID    | Ya **[FIX: ditambahkan]** | dipakai untuk left join `is_checked` |

- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array dari `assessment_kpsp_questions`

```json
[
    {
        "id": "...",
        "developmental_domain": "gross_motor_skills",
        "question_text": "...",
        "is_checked": false
    }
]
```

- **Response Error**:

| Status | Kasus                                  |
| ------ | -------------------------------------- |
| 400    | `month_target` invalid                 |
| 403    | `child_id` bukan milik user yang login |

- **Catatan**: `is_checked` didapat dari left join ke `checklist_milestone_progress` dengan `child_id` yang dikirim, supaya FE tahu item mana yang sudah dicentang tanpa request terpisah. Sumber data sekarang dari `assessment_kpsp_questions` (bukan `checklist_milestone_tasks` yang sudah dihapus).

### 26. Get rekomendasi aksi KPSP berdasarkan hasil asesmen

- **Method & Path**: `GET /children/{child_id}/development-reports/{report_id}/recommendations`
- **Authorization**: sesuai `child_id`
- **Path Params**:

| Field     | Type | Keterangan                    |
| --------- | ---- | ----------------------------- |
| child_id  | UUID | ID anak                       |
| report_id | UUID | `child_development_report_id` |

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX] (200)**: (Dijamin selalu mengembalikan `[]` bukan `null` jika data kosong)

```json
[
    {
        "developmental_domain": "gross_motor_skills",
        "action_text": "Perlu latihan lebih sering untuk menyusun 3-4 balok mainan."
    },
    {
        "developmental_domain": "speech_and_language",
        "action_text": "Perlu latihan lebih sering untuk mencoret kertas menggunakan krayon/pensil."
    }
]
```

| Field                | Type   | Keterangan                                                          |
| -------------------- | ------ | ------------------------------------------------------------------- |
| developmental_domain | string | Aspek perkembangan: `gross_motor_skills`, `fine_motor_skills`, dll. |
| action_text          | string | Teks rekomendasi latihan yang harus dilakukan orang tua             |

- **Response Error**:

| Status | Kasus                                  |
| ------ | -------------------------------------- |
| 403    | `child_id` bukan milik user yang login |
| 404    | `report_id` tidak ditemukan            |

- **Catatan**: Data diambil dari junction table `development_report_recommendations`, di-join ke `recommended_actions` dan `assessment_kpsp_questions` (alias `akq`) untuk mendapatkan `developmental_domain` dan `action_text`. Hanya pertanyaan yang dijawab `false` yang menghasilkan rekomendasi.

### 27. Tandai checklist milestone (Sync / UPSERT)

- **Method & Path**: `PATCH /children/{child_id}/checklist-milestone-progress`

- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body [FIX v4: semantik jadi Sync/UPSERT, mencakup fungsi endpoint 55 lama]**:

```json
{
    "assessment_kpsp_question_ids": ["b6f1e2d0-...-uuid-1", "8a2c3f10-...-uuid-2"]
}
```

| Field                        | Type          | Wajib | Keterangan                                                                                                                              |
| ---------------------------- | ------------- | ----- | --------------------------------------------------------------------------------------------------------------------------------------- |
| assessment_kpsp_question_ids | array\<UUID\> | Ya    | daftar **lengkap** task yang tercentang saat ini untuk `child_id` ini (bukan hanya yang baru dicentang). Kirim `[]` untuk uncheck semua |

- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                                  |
| ------ | ------------------------------------------------------ |
| 403    | `child_id` bukan milik user yang login                 |
| 404    | ada `assessment_kpsp_question_id` yang tidak ditemukan |

- **Catatan [FIX v4]**: Menggunakan semantik **Sync / UPSERT** (penyempurnaan dari pendekatan _replace-all_ mentah) — client selalu mengirim seluruh state checklist yang tercentang untuk `child_id` ini di tiap panggilan; server secara cerdas menghapus baris `checklist_milestone_progress` yang dilepas centangnya (uncheck) menggunakan logika selisih/diff, dan melakukan _Insert_ bersyarat (`ON CONFLICT DO NOTHING`) untuk baris baru. Hal ini merupakan standar _Best Practice_ karena menghemat beban _Write I/O_ pada database serta mempertahankan riwayat waktu asli pencapaian tugas (`created_at`) milik sang anak. Dengan ini endpoint terpisah untuk _uncheck_ tidak diperlukan lagi. Field request diubah dari `checklist_milestone_task_ids` menjadi `assessment_kpsp_question_ids` karena tabel `checklist_milestone_tasks` sudah dihapus.

### 28. [BARU] Hapus development-report (salah input)

- **Method & Path**: `DELETE /development-reports/{child_development_report_id}`
- **Authorization**: sesuai `child_id` milik user yang login
- **Path Params**: `child_development_report_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan**: hard delete (`child_development_reports` tidak punya `deleted_at`). `assessment_kpsp_answers` & `development_report_recommendations` terkait ikut terhapus lewat `ON DELETE CASCADE`. Berbeda dari endpoint 24 (edit jawaban) — ini untuk kasus asesmen dibuat keliru sama sekali (mis. salah pilih anak).

---

## 5. Modul: Child Nutrition

> Catatan umum: Laporan dan menu gizi anak ditentukan secara eksplisit per tanggal (`report_date` dan `menu_date` format `YYYY-MM-DD`). Relasi menu harian dan status blocker diakses via LEFT JOIN antara `child_menu_statuses` dan `child_nutrition_reports`.

### 29. Get status + laporan gizi + menu + shopping list per tanggal

- **Method & Path**: `GET /children/{child_id}/nutrition/today`
- **Authorization**: JWT wajib. `child_id` harus dapat diakses oleh user yang login.
- **Path Params**: `child_id` (UUID)
- **Query Params**: `date` (**wajib**, format `YYYY-MM-DD`)
- **Request Body**: `-` (tidak ada)

> **Kontrak untuk client:** Endpoint ini adalah sumber status menu untuk **satu anak pada satu tanggal**. Client wajib memanggil endpoint ini ketika membuka detail/menu anak, termasuk saat tidak ada menu. Jangan menyimpulkan alasan dari `menu: null`: gunakan `menu_status` dan `message`.
>
> Backend mencari status persisten lebih dulu dari `child_menu_statuses`, lalu mengambil laporan/menu bila `menu_status = "menu_created"`. Karena itu, anak yang terblokir tetap memperoleh `200 OK`, meskipun tidak ada row pada `child_nutrition_reports` dan `menu` bernilai `null`.
>
> Jika tidak ada status persisten untuk tanggal tersebut, backend menghitung usia anak pada nilai query `date`. Anak yang berusia di luar 6–60 bulan memperoleh status API virtual `outside_menu_age_range`. Status ini **tidak** disimpan pada `child_menu_statuses` dan tidak dikirim ke AI Engine.

#### Kasus 1: Menu tersedia (`menu_status = "menu_created"`)

- **Response Body (200)**:

```json
{
    "id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
    "report_date": "2026-08-14",
    "age_months": 18,
    "menu_status": "menu_created",
    "message": null,
    "can_regenerate": true,
    "calories": 0,
    "target_calories": 1350,
    "protein": 0,
    "target_protein": 20,
    "fat": 0,
    "target_fat": 45,
    "carbohydrate": 0,
    "target_carbohydrate": 215,
    "status": "Normal",
    "menu": {
        "id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
        "created_at": "2026-08-14T07:00:00Z",
        "recipes": [
            {
                "id": "0454ed87-b1ca-4a91-afda-a876015dba7b",
                "name": "Bubur Ayam Kampung",
                "meal_time": "breakfast",
                "meal_texture": "bubur halus",
                "calories": 250,
                "protein": 12,
                "portions_consumed": 0,
                "image_url": "https://pub-f0...r2.dev/recipes/bubur-ayam.png"
            }
        ]
    },
    "shopping_list": [
        {
            "name": "Dada ayam",
            "ingredient_id": "DA003",
            "unit": "300g"
        }
    ]
}
```

#### Kasus 2: Terblokir — membutuhkan catatan dokter (`menu_status = "need_catatan_dokter"`)

- **Response Body (200)**:

```json
{
    "id": null,
    "report_date": "2026-08-14",
    "age_months": 18,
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

#### Kasus 3: Terblokir — perlu rujukan medis (`menu_status = "refer_urgent"`)

- **Response Body (200)**:

```json
{
    "id": null,
    "report_date": "2026-08-14",
    "age_months": 18,
    "menu_status": "refer_urgent",
    "message": "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan.",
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

#### Kasus 4: Di luar rentang usia menu (`menu_status = "outside_menu_age_range"`)

Status ini hanya dikembalikan ketika **tidak ada** status menu persisten untuk tanggal tersebut dan usia anak pada `date` kurang dari 6 bulan atau lebih dari 60 bulan.

- **Response Body (200)**:

```json
{
    "id": null,
    "report_date": "2026-08-14",
    "age_months": 4,
    "menu_status": "outside_menu_age_range",
    "message": "Menu hanya tersedia untuk anak berusia 6 sampai 60 bulan.",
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

#### Aturan tampilan client

| `menu_status`            | Arti dan tindakan UI                                                                                                      |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------- |
| `menu_created`           | Tampilkan `menu`, ringkasan gizi, serta `shopping_list`.                                                                  |
| `need_catatan_dokter`    | Jangan tampilkan state "menu belum dibuat" generik. Tampilkan `message` dan CTA untuk melihat/menambahkan catatan dokter. |
| `refer_urgent`           | Jangan tampilkan state "menu belum dibuat" generik. Tampilkan `message` dan CTA/informasi rujukan medis.                  |
| `outside_menu_age_range` | Tampilkan `message` sebagai informasi kelayakan usia. Jangan tampilkan CTA catatan dokter/rujukan atau state error menu.  |

| Field                                                                       | Type          | Keterangan                                                                                                                    |
| --------------------------------------------------------------------------- | ------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| `id`                                                                        | UUID / null   | ID `child_nutrition_reports`; `null` untuk status tanpa laporan/menu.                                                         |
| `report_date`                                                               | string        | Tanggal status/menu yang diminta (`YYYY-MM-DD`).                                                                              |
| `age_months`                                                                | integer       | Usia anak dalam bulan penuh pada `report_date`; dikirim untuk semua `menu_status` dan tidak disimpan sebagai status database. |
| `menu_status`                                                               | string        | `menu_created`, `need_catatan_dokter`, `refer_urgent`, atau `outside_menu_age_range`. Ini penentu utama UI.                   |
| `message`                                                                   | string / null | Pesan siap tampil untuk status non-menu; `null` ketika menu tersedia.                                                         |
| `can_regenerate`                                                            | boolean       | `false` ketika menu terblokir, anak tidak eligible usia, atau resep merupakan hasil reuse.                                    |
| `calories` / `protein` / `fat` / `carbohydrate`                             | number        | Konsumsi nutrisi aktual; bernilai `0` ketika tidak ada laporan.                                                               |
| `target_calories` / `target_protein` / `target_fat` / `target_carbohydrate` | number        | Target nutrisi; bernilai `0` ketika laporan tidak dibuat.                                                                     |
| `status`                                                                    | string / null | Evaluasi pencapaian nutrisi; `null` ketika laporan tidak dibuat.                                                              |
| `menu`                                                                      | object / null | Objek menu; `null` ketika tidak ada menu.                                                                                     |
| `shopping_list`                                                             | array         | Daftar bahan belanja; `[]` ketika tidak ada menu.                                                                             |

- **Response Error**:

| Status | Kasus                                                                             |
| ------ | --------------------------------------------------------------------------------- |
| 400    | Parameter `date` tidak dikirim/formatnya salah, atau `child_id` bukan UUID valid. |
| 403    | `child_id` bukan anak yang dapat diakses user login.                              |
| 404    | Tidak ada status generate maupun menu untuk anak dan tanggal tersebut.            |

### 30. Reuse Recipe (Tukar Menu dengan Hari Lalu)

- **Method & Path**: `POST /children/{child_id}/nutrition/reuse-recipe`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "source_recipe_id": "uuid-dari-resep-yang-ingin-dipakai",
    "report_date": "2026-08-14"
}
```

- **Mekanisme**:
    - `report_date` adalah tanggal laporan tujuan dan harus memiliki laporan gizi untuk `child_id` tersebut.
    - Resep sumber harus terhubung ke laporan anak yang sama dan berasal dari tanggal sebelum `report_date`.
    - Backend membuat snapshot resep baru (ID baru) untuk laporan tujuan; resep dan relasi sumber tidak diubah.
    - Data bahan, langkah memasak, serta bumbu disalin ke snapshot. `is_bookmarked` pada snapshot baru selalu `false`.
    - Resep tujuan pada `meal_time` yang sama diganti. Setiap laporan diharapkan memiliki tepat satu resep per `meal_time`; jika invariant ini tidak terpenuhi, operasi dibatalkan.
    - Perubahan dilakukan atomik. Resep lama pada target hanya dihapus jika tidak lagi direferensikan laporan lain.
    - `portions_consumed` pada relasi snapshot baru diinisialisasi `0`.

- **Response Body (200)**:

```json
{
    "message": "Recipe reused successfully"
}
```

- **Response Error**:

| Status | Kasus                                                                                                                                                                 |
| ------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 400    | Format body salah / `child_id` tidak valid / format `report_date` salah / resep sumber bukan milik anak yang sama / tanggal resep sumber bukan sebelum tanggal target |
| 403    | Pengguna tidak memiliki akses ke anak                                                                                                                                 |
| 404    | Laporan gizi tujuan tidak ditemukan / resep sumber tidak ditemukan                                                                                                    |
| 500    | Data slot `meal_time` pada laporan tujuan tidak konsisten / kegagalan internal transaksi atau kalkulasi nutrisi                                                       |

### 31. Update status selesai recipe

- **Method & Path**: `PATCH /recipes/{recipe_id}/complete`
- **Path Params**: `recipe_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "portions_consumed": 0.33,
    "report_date": "2026-08-14"
}
```

| Field             | Type   | Wajib | Keterangan                          |
| ----------------- | ------ | ----- | ----------------------------------- |
| portions_consumed | float  | Ya    | Porsi makan (0, 0.33, 0.66, 1)      |
| report_date       | string | Ya    | Tanggal laporan format "YYYY-MM-DD" |

- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                             |
| ------ | ------------------------------------------------- |
| 403    | `recipe_id` bukan milik anak dari user yang login |
| 404    | `recipe_id` tidak ditemukan                       |

### 32. [BARU] Update bookmark recipe

- **Method & Path**: `PATCH /recipes/{recipe_id}/bookmark`
- **Path Params**: `recipe_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{ "is_bookmarked": true }
```

| Field         | Type    | Wajib | Keterangan |
| ------------- | ------- | ----- | ---------- |
| is_bookmarked | boolean | Ya    |            |

- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                             |
| ------ | ------------------------------------------------- |
| 403    | `recipe_id` bukan milik anak dari user yang login |
| 404    | `recipe_id` tidak ditemukan                       |

- **Catatan**: v3 menggabungkan status selesai & bookmark di satu endpoint (17) — dipisah karena dua aksi ini independen di UI (mis. tombol "selesai masak" vs ikon bookmark, dipicu di momen yang berbeda).

### 33. Get detail recipe

- **Method & Path**: `GET /recipes/{recipe_id}`
- **Path Params**: `recipe_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**:

```json
{
    "id": "0454ed87-b1ca-4a91-afda-a876015dba7b",
    "name": "Bubur Kentang Telur ayam ras",
    "meal_time": "breakfast",
    "meal_texture": "potongan kecil",
    "cooking_time": "20 menit",
    "description": "Bubur lembut berbahan dasar kentang dan telur ayam, cocok untuk bayi 6-12 bulan.",
    "calories": 269,
    "protein": 6,
    "fat": 12,
    "carbohydrate": 35,
    "is_bookmarked": true,
    "main_ingredients": [
        {
            "id": "3fa85f64-5717-4562-b3fc-2c963f66afa6",
            "recipe_id": "0454ed87-b1ca-4a91-afda-a876015dba7b",
            "ingredient": {
                "ingredient_id": "AR001",
                "name": "Beras giling, mentah",
                "image_url": "https://unsplash.com/photos/a-single-carrot-on-a-white-background-eJJ2316gOak",
                "category": "Serealia",
                "price": "murah"
            },
            "unit": "1.4 batang (14.0g)",
            "priority": 1,
            "slot": "karbohidrat"
        }
    ],
    "recipe_spices": [
        {
            "id": "b9ee2955-a41c-4776-ac3d-6b6e92842918",
            "name": "Kunyit",
            "unit": "2 ruas (10.0g)"
        }
    ],
    "cooking_steps": [
        {
            "id": "14225ac9-25a3-4db7-95d2-229b40d1af23",
            "recipe_id": "0454ed87-b1ca-4a91-afda-a876015dba7b",
            "step_number": 1,
            "instruction": "Cuci bersih semua bahan.",
            "image_url": "https://placehold.co/600x400?text=Langkah+1",
            "created_at": "0001-01-01T00:00:00Z",
            "updated_at": "0001-01-01T00:00:00Z"
        },
        {
            "id": "1e06c453-7d0a-4e6f-8357-77e8addd8856",
            "recipe_id": "0454ed87-b1ca-4a91-afda-a876015dba7b",
            "step_number": 2,
            "instruction": "Haluskan/potong sesuai tekstur anak.",
            "image_url": "https://placehold.co/600x400?text=Langkah+2",
            "created_at": "0001-01-01T00:00:00Z",
            "updated_at": "0001-01-01T00:00:00Z"
        }
    ]
}
```

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan [FIX v4]**: v3 mengembalikan semua `main_ingredients` diurutkan `priority` (termasuk opsi substitusi priority 2, 3, dst). Diubah jadi hanya kembalikan `priority = 1` — opsi substitusi lain hanya relevan saat user memanggil endpoint 33 (tukar prioritas), tidak perlu ditampilkan di halaman detail resep.

### 34. Tukar prioritas main_ingredients

Endpoint ini memperluas operasi tukar prioritas: setelah opsi bahan dipilih, backend meminta AI Engine menyusun ulang panduan memasak lalu menyimpan perubahan bahan dan panduan secara permanen. Ini bukan preview dan bukan regenerate seluruh menu harian.

- **Method & Path**: `PATCH /recipes/main-ingredients/priority`
- **Path Params**: `-`
- **Query Params**: `-`
- **Autentikasi**: JWT wajib. User harus memiliki akses ke anak pemilik laporan.
- **Granularitas**: satu request menunjuk tepat satu laporan melalui `report_id`; `selections` dapat berisi satu atau beberapa pilihan resep/slot dalam laporan tersebut. Seluruh request atomic.
- **Target jadwal**: `report_id` menentukan satu anak dan tanggal. Setiap `recipe_id` harus terhubung ke report tersebut; jika tidak, request ditolak. Jika recipe juga dipakai report lain, backend mengisolasi perubahan dengan recipe copy-on-write dan mengganti junction hanya pada report target.

#### Request Body

```json
{
    "report_id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
    "selections": [
        {
            "recipe_id": "da1828c5-e979-4877-ac60-93c771ce160c",
            "slot": "protein",
            "priority": 2
        },
        {
            "recipe_id": "9f3c2e11-c1f0-4665-b1a8-c0b05b6b3e6c",
            "slot": "sayur",
            "priority": 3
        }
    ]
}
```

| Field                    | Type    | Wajib | Keterangan                                                                                           |
| ------------------------ | ------- | ----- | ---------------------------------------------------------------------------------------------------- |
| `report_id`              | UUID    | Ya    | ID laporan menu yang sedang diubah. Semua pilihan dalam request ini hanya berlaku untuk laporan ini. |
| `selections`             | array   | Ya    | Daftar bahan yang ingin diganti. Minimal berisi satu pilihan.                                        |
| `selections[].recipe_id` | UUID    | Ya    | ID resep yang ada di laporan tersebut.                                                               |
| `selections[].slot`      | string  | Ya    | Kelompok bahan di dalam resep, misalnya `protein` atau `sayur`.                                      |
| `selections[].priority`  | integer | Ya    | Nomor urut alternatif yang dipilih. Harus lebih dari `1` dan tersedia pada slot resep tersebut.      |

`report_id` memberi tahu backend laporan mana yang sedang diedit. Backend hanya mengubah resep di laporan itu. Jika resep yang sama juga dipakai di laporan lain, perubahan dibuat pada salinan resep agar laporan lain tetap sama.

#### Makna “memilih priority” dan perilaku prioritas

Angka `priority` adalah nomor alternatif pada slot resep. Contohnya, `priority: 2` berarti memilih alternatif kedua—bukan memilih resep nomor dua. Setelah berhasil, bahan pilihan menjadi bahan utama (`priority: 1`); bahan sebelumnya dan alternatif lain mengikuti urutan setelahnya. Jika pilihan bahan tidak bisa diproses, tidak ada perubahan yang disimpan.

#### Alur lengkap pemrosesan

1. **Autentikasi** — Handler mengambil pengguna dari JWT context. Jika pengguna tidak ada atau token tidak valid, kembalikan `401`.
2. **Validasi body** — Body harus berupa object berisi `report_id` yang valid dan `selections` berupa array tidak kosong. Setiap item wajib memiliki UUID `recipe_id`, `slot` yang tidak kosong, dan `priority > 1`. Jika satu item tidak valid atau kombinasi `recipe_id + slot` dikirim lebih dari sekali, tolak seluruh request.
3. **Otorisasi laporan** — Backend memastikan pengguna memiliki akses ke anak pemilik `report_id`. `report_id` menjadi penentu jadwal yang diedit; jangan mengandalkan `recipe_id` saja sebagai bukti akses.
4. **Pastikan resep ada di laporan** — Untuk setiap pilihan, backend memastikan `recipe_id` terhubung ke `report_id` tersebut. Jika resep juga dipakai laporan lain, perubahan hanya berlaku pada laporan yang dikirim.
5. **Validasi alternatif** — Backend memastikan alternatif yang dipilih memang tersedia untuk slot pada resep tersebut, lalu menggunakan data bahan yang tersimpan untuk membuat panduan baru.
6. **Cegah perubahan pada makanan yang sudah dikonsumsi** — Jika `portions_consumed > 0`, resep tidak boleh diubah. Untuk request dengan beberapa pilihan, satu resep yang sudah dikonsumsi membatalkan seluruh request.
7. **Siapkan data untuk AI** — Backend mengambil sesi resep, data alternatif, profil dan alergi anak, serta catatan dokter aktif dari database. Client tidak mengirim sesi atau takaran sebagai sumber kebenaran; backend menentukan tanggal dari laporan.
8. **Minta panduan baru ke AI Engine** — Backend mengirim pilihan sebagai item `resep[]` ke `POST /api/v1/menu/recalculate-recipe`, maksimal lima item per panggilan. Jika lebih dari lima, kirim batch serial dan korelasikan setiap `hasil[]` memakai `request_id`. Jika satu item/batch gagal atau panduan tidak lengkap, seluruh perubahan tidak disimpan.
9. **Simpan semua perubahan dalam satu transaksi** — Backend mengunci dan memeriksa ulang laporan, resep, pilihan, serta status konsumsi. Bahan pilihan menjadi `priority: 1`, lalu panduan memasak disimpan. Jika satu pilihan gagal, seluruh perubahan dibatalkan.
10. **Lindungi resep yang dipakai bersama** — Jika resep juga terhubung ke laporan lain, backend membuat salinan resep beserta bahan, langkah, dan bumbunya. Hanya hubungan ke laporan yang diminta yang diarahkan ke salinan; laporan lain tetap menggunakan resep semula.
11. **Respons** — Setelah seluruh perubahan berhasil disimpan, kembalikan `200 OK` dengan body kosong. Jika request gagal, seluruh perubahan dibatalkan dan UI mengembalikan pilihan ke keadaan sebelumnya. UI dapat memuat ulang detail resep untuk melihat panduan terbaru.

#### Kontrak AI Engine dan kegagalan upstream

- **Go route yang dipanggil UI** tetap `PATCH /recipes/main-ingredients/priority`.
- Backend memanggil **AI Engine internal** `POST /api/v1/menu/recalculate-recipe`; ini dependency internal, bukan route UI.
- Backend mengirim satu item per selection dalam `resep[]`, maksimal 5 item per panggilan. Jika selection lebih dari 5, backend mengirim batch serial berurutan. Setiap item memiliki `request_id`; hasil `hasil[]` dikorelasikan memakai ID tersebut, bukan hanya urutan.
- Profil `anak` dalam item AI memakai `id` wajib dan tidak mengirim `nama`; backend mengambil nama tampilan dari profil database bila diperlukan, bukan dari AI. ID dan kepemilikan report harus diverifikasi; tidak ada fallback nama ke UUID.
- `catatan_dokter` satu item recalculate adalah objek atau `null` di luar profil anak. Ini berbeda dari root request generate, yang memakai map dokter berkunci ID anak persis seperti `anak[].id`.
- Selingan generate memiliki `id=s1/s2`, slot komponen seperti `s1a-0`, dan ID alternatif seperti `s1a-1`, scoped satu anak-hari/resep. Enum recalculate saat review tetap hanya `karbo`, `protein`, `protein_tambahan`, `sayur`, `lemak`; jangan menyatakan slot selingan otomatis dapat dimutasi melalui alur AI ini. Dukungan tersebut perlu kontrak AI yang sesuai, tanpa mengubah identitas komponen menjadi slot utama secara buatan.
- AI dapat mengembalikan campuran hasil sukses (`panduan_masak`) dan galat domain (`error`) dalam HTTP 200. Karena Endpoint 34 atomic, satu hasil error, ID hilang/asing/duplikat, respons malformed, atau guide tidak valid menggagalkan seluruh request Go; repository tidak dipanggil dan tidak ada perubahan tersimpan. Kegagalan AI dipetakan ke `502` tanpa membocorkan detail internal.
- `panduan_masak` adalah instruksi memasak, bukan hasil kalkulasi makro baru. Endpoint ini tidak mengubah makro resep/laporan berdasarkan asumsi.

#### Data `panduan_masak` yang disimpan

Endpoint menyimpan field guide berikut ke schema yang sudah ada:

| Field AI         | Penyimpanan                                                  |
| ---------------- | ------------------------------------------------------------ |
| `tekstur`        | `recipes.meal_texture`                                       |
| `resep_nama`     | `recipes.name`                                               |
| `waktu_masak`    | `recipes.cooking_time`                                       |
| `bumbu[].nama`   | `recipe_spices.name`                                         |
| `bumbu[].satuan` | `recipe_spices.unit`                                         |
| `langkah[]`      | `cooking_steps.instruction`, berurutan menurut `step_number` |

`usia_label`, `jenis_masakan`, `cara_masak`, `catatan`, dan `bumbu[].gram` tidak disimpan. `guide.Catatan` tidak ditulis ke `recipes.description`; kolom description tidak diubah oleh Endpoint 34. Mapping ini memakai kolom yang sudah tersedia dan tidak memerlukan migration.

Bahan pengganti dipersistensikan sebagai priority `1` pada `main_ingredients`. Body request tidak memuat gram; backend mengambil kode bahan, unit, dan gram alternatif dari data database yang terhubung ke `report_id + recipe_id`. Jika kuantitas yang dibutuhkan AI tidak tersedia di DB, operasi ditolak dan backend tidak mengarang nilainya.

#### Respons

- **Sukses (`200 OK`)**: body kosong, sesuai kontrak UI.
- **Tidak ada partial success**: seluruh pilihan dalam request merupakan satu unit atomic; semuanya berhasil atau semuanya dibatalkan.

#### Error

| Status | Kasus                                                                                                                     |
| ------ | ------------------------------------------------------------------------------------------------------------------------- |
| `400`  | Body malformed, UUID tidak valid, selections kosong/duplikat, slot kosong, `priority <= 1`, atau alternatif tidak sesuai. |
| `401`  | User tidak terautentikasi.                                                                                                |
| `403`  | User tidak memiliki akses ke anak pemilik `report_id`.                                                                    |
| `404`  | Report, recipe pada report, atau alternatif priority tidak ditemukan.                                                     |
| `409`  | Sesi telah dikonsumsi atau perubahan target tidak dapat diisolasi dengan aman.                                            |
| `502`  | AI Engine tidak tersedia, item AI menghasilkan domain error, atau respons/guide tidak valid.                              |
| `500`  | Kegagalan DB atau internal yang tidak termasuk kategori di atas.                                                          |

> **Status implementasi:** Kontrak request dan route UI adalah `{report_id, selections}` dan `PATCH /recipes/main-ingredients/priority`. Integrasi AI batch, identitas profil tanpa nama, serta persistensi atomic yang dijelaskan di atas adalah target yang harus diverifikasi/diterapkan di handler/service/repository. Mapping guide tidak memerlukan migration, tetapi ketersediaan gram/nutrisi per bahan untuk merakit sesi AI belum otomatis terpenuhi. Setiap selection harus berada dalam report yang sama dan resep yang telah dikonsumsi tidak boleh dimutasi. Pembaruan 28 Oktober 2026 ini hanya dokumentasi.

### 35. Get bookmark menu

- **Method & Path**: `GET /children/{child_id}/recipes/bookmarked`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array dari `recipes` dengan `is_bookmarked = true`, di-join dari `child_nutrition_reports` -> `child_nutrition_recipes` -> `recipes` untuk memastikan milik `child_id` ybs

```json
[
    {
        "id": "...",
        "name": "...",
        "meal_time": "breakfast",
        "meal_texture": "...",
        "calories": 0,
        "protein": 0
    }
]
```

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |

### 36. [BARU] Get riwayat nutrition report per bulan [FIX v6]

- **Method & Path**: `GET /children/{child_id}/nutrition-reports`
- **Authorization**: sesuai `child_id`
- **Path Params**: `child_id` (UUID)
- **Query Params**:

| Field | Type    | Wajib | Keterangan |
| ----- | ------- | ----- | ---------- |
| month | integer | Ya    | 1-12       |
| year  | integer | Ya    | `YYYY`     |

- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v6] (200)**: list `child_nutrition_reports` dalam bulan & tahun tsb, diurutkan berdasarkan `report_date` naik:

```json
[
    {
        "id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
        "report_date": "2026-08-14",
        "created_at": "2026-08-14T07:00:00Z",
        "calories": 800,
        "protein": 20,
        "fat": 15,
        "carbohydrate": 100,
        "status": "Normal",
        "meal_times": ["breakfast", "lunch"]
    }
]
```

| Field                             | Type          | Keterangan                                                                                                                                          |
| --------------------------------- | ------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| id                                | UUID          | `child_nutrition_reports.id`                                                                                                                        |
| report_date                       | date          | Tanggal kalender berlakunya laporan gizi (`YYYY-MM-DD`)                                                                                             |
| created_at                        | datetime      | Timestamp UTC saat laporan pertama kali dibuat                                                                                                      |
| calories/protein/fat/carbohydrate | integer       | aktual konsumsi gizi — field `target_*` di-exclude dari response JSON (`json:"-"`)                                                                  |
| status                            | string        | Ditentukan dari pencapaian >= 90% target makronutrisi harian (format: Normal, Kurang Optimal, Berisiko, Sangat Buruk). Sama dengan endpoint 29.     |
| meal_times                        | array\<enum\> | `recipes.meal_time` dari resep yang `portions_consumed > 0` pada hari itu, join `child_nutrition_reports` -> `child_nutrition_recipes` -> `recipes` |

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 400    | `month` bukan 1-12          |
| 403    | bukan milik user yang login |

- **Catatan [FIX v6]**: Query menyaring database menggunakan kolom tanggal kalender `report_date` (`EXTRACT(MONTH FROM r.report_date) = $2 AND EXTRACT(YEAR FROM r.report_date) = $3`) dan diurutkan `ORDER BY r.report_date ASC`. Menjamin urutan data dan agregasi bulanan konsisten terhadap tanggal menu, bukan jam teknis UTC pembuatan database.

### 37. [BARU] Get list ingredient untuk daily shop (POV Mother & Caregiver)

- **Method & Path**: `GET /menu/daily-shop`
- **Authorization**: `user_id` diambil dari token (bisa mother atau caregiver)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `date` (Wajib, format `YYYY-MM-DD`)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array kelompok laporan nutrisi (`child_nutrition_reports`) yang dapat diakses user. Setiap kelompok memuat `report_id`, nama anak, dan bahan utama (`priority = 1`) beserta penggantinya (`priority >= 2`) yang dikelompokkan per resep dan slot.
  _(Jika tidak ada menu pada tanggal tersebut, akan return array kosong `[]`.)_

```json
[
    {
        "report_id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
        "child_name": "yasa",
        "shopping_list": [
            {
                "name": "Oat instan",
                "unit": "500g",
                "priority": 1,
                "slot": "karbohidrat",
                "recipe_id": "da1828c5-e979-4877-ac60-93c771ce160c",
                "substitutes": [
                    {
                        "name": "havermout",
                        "unit": "500g",
                        "priority": 2
                    },
                    {
                        "name": "gandum",
                        "unit": "300g",
                        "priority": 3
                    }
                ]
            }
        ]
    }
]
```

- **Response Error**:

| Status | Kasus                                                              |
| ------ | ------------------------------------------------------------------ |
| 401    | Token tidak ada/tidak valid                                        |
| 403    | User bukan mother ataupun caregiver                                |
| 500    | Internal server error atau data bahan melanggar invariant priority |

- **Catatan**:
    - Satu kelompok mewakili satu `child_nutrition_report`; `child_name` berada pada tingkat kelompok agar tidak berulang pada setiap bahan.
    - Gunakan `report_id` dari kelompok yang sama saat memanggil Endpoint 34 (`PATCH /recipes/main-ingredients/priority`). Jangan menggabungkan `selections` dari report berbeda dalam satu request.
    - Query melakukan JOIN dari `children` sampai `ingredients`; layer Go mengelompokkan hasil menjadi `report_id → recipe_id + slot → substitutes`.
    - Slot yang tidak memiliki satu bahan `priority = 1` dianggap pelanggaran invariant dan menghasilkan error internal, bukan respons parsial.

### 38. [BARU] Get status + menu hari ini + shopping list (POV caregiver)

- **Method & Path**: `GET /children/{child_id}/nutrition-reports/today/shopping`
- **Authorization**: JWT wajib; user harus memiliki akses ke `child_id` sebagai mother atau caregiver aktif.
- **Path Params**: `child_id` (UUID)
- **Query Params**: `date` (**wajib**, format `YYYY-MM-DD`)
- **Request Body**: `-` (tidak ada)

> **Kontrak untuk client:** Endpoint ini adalah sumber status menu caregiver per anak dan tanggal. Client wajib menggunakan `menu_status` dan `message`, bukan menyimpulkan alasan hanya dari `menu: null`. `age_months` selalu dikirim dan dihitung berdasarkan tanggal query `date`.
>
> Status `outside_menu_age_range` adalah status API virtual. Status tersebut tidak disimpan di `child_menu_statuses` dan dikembalikan ketika tidak ada status persisten serta usia anak di luar 6–60 bulan.

#### Kasus 1: Menu Berhasil Dibuat (`menu_status = "menu_created"`)

- **Response Body (200)**:

```json
{
    "age_months": 18,
    "menu_status": "menu_created",
    "message": null,
    "menu": {
        "id": "0c361903-32ad-4c04-bd1e-9f9b875e532c",
        "created_at": "2026-08-14T07:00:00Z",
        "recipes": [
            {
                "id": "0454ed87-b1ca-4a91-afda-a876015dba7b",
                "name": "Bubur Ayam Kampung",
                "meal_time": "breakfast",
                "meal_texture": "bubur halus",
                "calories": 250,
                "protein": 12,
                "portions_consumed": 0,
                "image_url": "https://pub-f0...r2.dev/recipes/bubur-ayam.png"
            }
        ]
    },
    "shopping_list": [
        {
            "name": "Oat instan",
            "ingredient_id": "OA005",
            "unit": "3.2 sdm (32g)"
        }
    ]
}
```

#### Kasus 2: Menu Terblokir Klinis (`menu_status = "need_catatan_dokter"` atau `"refer_urgent"`)

- **Response Body (200)**:

```json
{
    "age_months": 18,
    "menu_status": "refer_urgent",
    "message": "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan.",
    "menu": null,
    "shopping_list": []
}
```

> **Catatan:** Jika `menu_status = "need_catatan_dokter"`, `message` berisi: _"Menu belum dibuat karena anak memerlukan catatan dokter."_.

#### Kasus 3: Di luar rentang usia menu (`menu_status = "outside_menu_age_range"`)

Dikembalikan ketika tidak ada status persisten untuk tanggal tersebut dan usia anak pada `date` kurang dari 6 bulan atau lebih dari 60 bulan.

```json
{
    "age_months": 4,
    "menu_status": "outside_menu_age_range",
    "message": "Menu hanya tersedia untuk anak berusia 6 sampai 60 bulan.",
    "menu": null,
    "shopping_list": []
}
```

#### Kasus 4: Belum ada data menu untuk tanggal ini

- **Response Body (200)**:

```json
{
    "age_months": 18,
    "menu_status": null,
    "message": null,
    "menu": null,
    "shopping_list": []
}
```

| Field           | Type          | Keterangan                                                                                                                                            |
| --------------- | ------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `age_months`    | integer       | Usia anak dalam bulan penuh pada `date`; selalu dikirim.                                                                                              |
| `menu_status`   | string / null | `menu_created`, `need_catatan_dokter`, `refer_urgent`, `outside_menu_age_range`, atau `null` jika belum ada status dan anak masih dalam rentang usia. |
| `message`       | string / null | Pesan penjelasan siap tampil bagi caregiver untuk status non-menu.                                                                                    |
| `menu`          | object / null | Objek menu dan resep; `null` jika terblokir, di luar usia, atau belum dibuat.                                                                         |
| `shopping_list` | array         | Daftar belanja bahan utama; `[]` jika tidak ada menu.                                                                                                 |

- **Response Error**:

| Status | Kasus                                        |
| ------ | -------------------------------------------- |
| 400    | Format UUID invalid / parameter date invalid |
| 401    | Token tidak ada/tidak valid                  |
| 403    | User tidak punya akses ke anak ini           |
| 500    | Internal server error                        |

### 39. [BARU] Generate menu dari AI (Food Engine) [FIX v6]

- **Method & Path**: `POST /menu/generate/from-child`.
- **Authorization**: JWT wajib; `user_id` berasal dari token. Profil anak diambil hanya dari keluarga pengguna (ibu).
- **Path/Query Params**: `-` (tidak ada)
- **Request Body** (Opsional):

```json
{
    "start_date": "08-11-2026"
}
```

| Field        | Type | Wajib | Keterangan                                                                                                                                                                                                                |
| :----------- | :--- | :---: | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `start_date` | date | Tidak | `DD-MM-YYYY` atau `YYYY-MM-DD`. Menentukan tanggal mulai hari ke-1 menu sesuai waktu lokal perangkat ibu (H+0 hingga H+6). Jika tidak dikirim atau parsing gagal, default tanggal hari ini zona WIB (`utils.TodayWIB()`). |

- **Mekanisme**:
    1. Backend menyusun envelope request ke Food Engine AI (`POST /api/v1/menu/generate`) berisi profil fisik seluruh anak aktif milik ibu (hanya UUID tanpa field `nama`) dan `catatan_dokter` yang diindeks berdasarkan UUID anak. Rentang 7 hari menu dimulai dari `start_date` (`H+0` s.d. `H+6`).
    2. Hasil AI divalidasi dan disimpan secara atomik:
        - Menu yang berhasil disimpan ke `child_nutrition_reports` (dengan kolom `report_date` berurutan mulai dari `start_date`, dan target nutrisi harian yang di-resolve via Prioritas 1: Catatan Dokter `target_harian`, atau Prioritas 2: Standar AKG 2019) dan `child_nutrition_recipes`, lalu di-upsert status `'menu_created'` di `child_menu_statuses` (dengan `menu_date = report_date`).
        - Anak yang terblokir disimpan statusnya (`'need_catatan_dokter'` atau `'refer_urgent'`) ke `child_menu_statuses` untuk seluruh rentang tanggal menu 7 hari tersebut.
        - Kolom `mother_profiles.last_menu_generate_date` diperbarui menjadi `start_date` untuk acuan pembatasan cron generator harian.
    3. Notifikasi asinkron dikirimkan ke Ibu (`nutrition_page`) dan Pengasuh aktif terkait (`home_caregiver_page`) jika ada anak yang terblokir. Notifikasi menu mingguan baru dikirim ke pengasuh jika ada anak yang berhasil dibuatkan menu (`success_count > 0`). _Catatan: saat alur create child profile baru (endpoint 7), regenerasi menu berjalan secara silent tanpa mengirimkan notifikasi._

#### A. Full Success (`201 Created`)

Dihasilkan ketika **seluruh anak** berhasil dibuatkan menu lengkap 7 hari.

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

#### B. Partial Success (`200 OK`)

Dihasilkan ketika **sebagian anak** berhasil dibuatkan menu, namun sebagian lainnya terblokir secara klinis.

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

#### C. All-Blocked (`200 OK`)

Dihasilkan ketika **seluruh anak** terblokir secara klinis (`need_catatan_dokter` atau `refer_urgent`). HTTP `200 OK` dikembalikan karena klasifikasi klinis AI Engine berjalan sukses dan status blocker berhasil disimpan secara atomik ke database.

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

| Field                  | Type    | Keterangan                                                                 |
| ---------------------- | ------- | -------------------------------------------------------------------------- |
| status                 | string  | Status hasil generate: `created`, `partial_success`, atau `all_blocked`    |
| message                | string  | Pesan ringkasan hasil generate                                             |
| summary.total_children | integer | Total anak aktif dalam keluarga                                            |
| summary.success_count  | integer | Jumlah anak yang berhasil memperoleh menu                                  |
| summary.blocked_count  | integer | Jumlah anak yang terblokir secara klinis                                   |
| details.menu_created[] | array   | Daftar anak yang berhasil memperoleh menu (`child_id`, `child_name`)       |
| details.blocked[]      | array   | Daftar anak yang terblokir (`child_id`, `child_name`, `status`, `message`) |

- **Response Error**:

| Status | Kasus                                                                              |
| ------ | ---------------------------------------------------------------------------------- |
| 401    | User tidak terautentikasi                                                          |
| 404    | Profil ibu tidak ditemukan                                                         |
| 422    | Input domain/validasi fisik anak tidak valid pada AI Engine                        |
| 500    | Gagal menyimpan ke database / error internal server                                |
| 502    | AI Engine tidak dapat dihubungi atau mengembalikan respons tidak terduga/malformed |

### 40. [BARU] Get report menu by ID

- **Method & Path**: `GET /children/{child_id}/nutrition-reports/{report_id}`
- **Authorization**: `user_id` dari token (Mother/Caregiver) yang memiliki akses ke anak
- **Path Params**:
    - `child_id` (UUID)
    - `report_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: (Sama persis dengan Endpoint 30)

```json
{
    "id": "...",
    "created_at": "...",
    "can_skip_day": true,
    "recipes": [
        {
            "id": "...",
            "name": "Nasi Tim Ikan Mas Wortel",
            "meal_time": "lunch",
            "meal_texture": "potongan kecil",
            "calories": 320,
            "protein": 18,
            "portions_consumed": 1
        }
    ]
}
```

`can_skip_day` sejajar dengan `recipes` dan dihitung berdasarkan `report_date` milik `report_id`. Nilainya `false` jika minimal satu resep dari salah satu anak aktif dengan `mother_profile_id` yang sama memiliki `portions_consumed > 0`; jika tidak ada, nilainya `true`. Endpoint ini hanya mengembalikan indikator dan tidak menghapus atau menggeser menu.

- **Response Error**:

| Status | Kasus                              |
| ------ | ---------------------------------- |
| 400    | Format UUID invalid                |
| 401    | Token tidak ada/tidak valid        |
| 403    | User tidak punya akses ke anak ini |
| 404    | `report_id` tidak ditemukan        |
| 500    | Internal server error              |

---

### 41. Skip Menu Hari Ini dan Shift Menu Berikutnya

- **Method & Path**: `POST /menu/skip-today`
- **Authorization**: JWT wajib (Mother atau Caregiver dengan akses)
- **Request Body**:

```json
{
    "target_date": "2026-11-10"
}
```

- **Validasi**:
    - `target_date` wajib, format `YYYY-MM-DD`
    - Operasi dilakukan untuk **seluruh anak aktif** milik ibu tersebut

- **Logika**:

Untuk setiap anak aktif milik ibu, sistem melakukan operasi transaksional:

1. **Hapus menu `target_date`**:
    - `child_nutrition_reports` dengan `report_date = target_date`
    - `child_nutrition_recipes` (cascade delete dari reports)
    - `child_menu_statuses` dengan `menu_date = target_date`
    - `recipes` yang menjadi orphan (tidak digunakan laporan lain) beserta `main_ingredients` dan `recipe_spices` (cascade delete)

2. **Shift menu ke depan** (mundur 1 hari):
    - Semua `child_nutrition_reports` dengan `report_date > target_date` diupdate: `report_date = report_date - 1 day`
    - Semua `child_menu_statuses` dengan `menu_date > target_date` diupdate: `menu_date = menu_date - 1 day`

**Catatan Penting**:

- Endpoint ini **tidak memvalidasi** `portions_consumed`. UI bertanggung jawab hanya memanggil endpoint ini jika `can_skip_day = true` (tidak ada porsi yang dikonsumsi).
- Status blocked (`need_catatan_dokter`/`refer_urgent`) juga akan dihapus.
- Operasi bersifat **atomic**: semua anak berhasil atau tidak sama sekali.

- **Response Body (200 OK)**:

```json
{
    "status": "success",
    "message": "Menu hari ini berhasil dihapus dan menu berikutnya dimajukan",
    "affected_children": 2,
    "target_date": "2026-11-10"
}
```

- **Response Error**:

| Status | Kasus                                                         |
| ------ | ------------------------------------------------------------- |
| 400    | `target_date` tidak valid atau format salah                   |
| 401    | Token tidak ada/tidak valid                                   |
| 404    | Mother tidak memiliki anak aktif                              |
| 500    | Internal server error (termasuk kegagalan transaksi database) |

---

## 6. Modul: Photos & Contacts

### 42. Get list teman (contacts)

- **Method & Path**: `GET /mother-profiles/contacts`
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX] (200)**: list contacts, di-join ke `mother_profiles` -> `users` untuk menampilkan nama/foto (Dijamin selalu mengembalikan `[]` bukan `null` jika data kosong):

```json
[
    {
        "contact_id": "...",
        "related_mother_profile_id": "...",
        "full_name": "...",
        "photo_url": "https://pub-f0a5b9ad0ac748b999bd2def474e2b70.r2.dev/social/..."
    }
]
```

- **Response Error**:

| Status | Kasus                                           |
| ------ | ----------------------------------------------- |
| 403    | `mother_profile_id` bukan milik user yang login |

### 43. Hapus teman

- **Method & Path**: `DELETE /contacts/{contact_id}`
- **Path Params**: `contact_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                    |
| ------ | ---------------------------------------- |
| 403    | `contact_id` bukan milik user yang login |
| 404    | tidak ditemukan                          |

- **Catatan**: hard delete (tabel `contacts` tidak punya `deleted_at`). Jika implementasi endpoint 49 membuat baris dua arah (lihat catatan di 62), pertimbangkan apakah delete ini perlu ikut menghapus baris pasangannya juga (baris di sisi teman) — perlu didiskusikan terpisah.

### 44. Get foto anak milik mother [FIX v6]

- **Method & Path**: `GET /mother-profiles/child-photos`
- **Path Params**: `-` (tidak ada)
- **Query Params**:
    - `child_id` (opsional, UUID): jika dikirim, endpoint me-return daftar foto khusus untuk anak dengan ID ini. Sistem menyortir dan **hanya mereturn 1 foto terakhir (terbaru) per hari kalendernya** (format list foto timeline kalender memori).
    - `latest_per_child` (opsional, boolean): contoh `?latest_per_child=true`. Jika dikirim (tanpa `child_id`), sistem me-return tepat 1 buah foto absolut yang **paling baru** dari masing-masing anak. Cocok untuk _Carousel Home Screen_.
    - Jika kosong (tidak mengirim `child_id` maupun `latest_per_child`), _semua_ foto dari seluruh anak milik akun (mother) ini akan di-return seperti biasa (`ORDER BY p.created_at DESC`).
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array dari `child_photos`

```json
[
    {
        "id": "...",
        "child_id": "...",
        "photo_url": "https://pub-f0a5b9ad0ac748b999bd2def474e2b70.r2.dev/social/...",
        "is_review_required": false,
        "created_at": "2024-01-01T10:00:00Z",
        "updated_at": "2024-01-01T10:00:00Z"
    }
]
```

- **Response Error**:

| Status | Kasus                                           |
| ------ | ----------------------------------------------- |
| 403    | `mother_profile_id` bukan milik user yang login |

### 45. Get foto anak dari suatu contact

- **Method & Path**: `GET /contacts/{contact_id}/child-photos`
- **Path Params**: `contact_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array dari `child_photos` via `photo_shares`

```json
[
    {
        "id": "...",
        "child_id": "...",
        "photo_url": "https://pub-f0a5b9ad0ac748b999bd2def474e2b70.r2.dev/social/...",
        "is_review_required": false,
        "created_at": "2024-01-01T10:00:00Z"
    }
]
```

- **Response Error**:

| Status | Kasus                                    |
| ------ | ---------------------------------------- |
| 403    | `contact_id` bukan milik user yang login |

### 46. Get semua foto (gabungan 39+40)

- **Method & Path**: `GET /mother-profiles/child-photos/all`
- **Path Params**: `-` (tidak ada)
- **Query Params [FIX v4: dihapus]**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**: Array dari `child_photos` — hanya yang `is_review_required = false` (foto caregiver yang masih pending review tidak ikut tampil di gabungan ini)

```json
[
    {
        "id": "...",
        "child_id": "...",
        "photo_url": "https://pub-f0a5b9ad0ac748b999bd2def474e2b70.r2.dev/social/...",
        "is_review_required": false,
        "created_at": "2024-01-01T10:00:00Z"
    }
]
```

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |

### 47. Get detail foto

- **Method & Path**: `GET /child-photos/{child_photo_id}`
- **Path Params**: `child_photo_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**: Detail `child_photos` — field `visibility` dihapus dari response (tidak dibutuhkan di halaman detail foto)

```json
{
    "id": "...",
    "child_id": "...",
    "photo_url": "https://pub-f0a5b9ad0ac748b999bd2def474e2b70.r2.dev/social/...",
    "caption": "...",
    "is_review_required": false,
    "created_at": "2024-01-01T10:00:00Z"
}
```

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

### 48. Tambah foto (POV mother) [FIX v6]

- **Method & Path**: `POST /children/{child_id}/photos/mother`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body [FIX v6]**:

```json
{
    "url": "social/<mother_profile_id>/child-1.1.jpg",
    "caption": "razky breakfast telur pagi ini",
    "visibility": "selected_only",
    "list_visibility": ["<contact_id_1>", "<contact_id_2>", "<contact_id_3>"],
    "is_review_required": false,
    "photo_date": "08-11-2026"
}
```

| Field              | Type          | Wajib                                   | Keterangan                                                                           |
| ------------------ | ------------- | --------------------------------------- | ------------------------------------------------------------------------------------ |
| url                | string        | Ya                                      | Harus berupa relative R2 object key (cth: `social/...`) -> `child_photos.photo_url`  |
| caption            | string        | Ya **[FIX v4]**                         |                                                                                      |
| visibility         | enum          | Ya                                      | `all` / `private` / `selected_only`                                                  |
| list_visibility    | array\<UUID\> | Wajib jika `visibility="selected_only"` | tiap item `contact_id` -> insert row `photo_shares`                                  |
| is_review_required | boolean       | Tidak (default `false`)                 |                                                                                      |
| photo_date         | date          | Tidak                                   | `DD-MM-YYYY` (tanggal kalender lokal perangkat HP pengguna saat upload/foto diambil) |

- **Response Body (201)**: `{ "id": "<child_photo_id>" }`
- **Response Error**:

| Status | Kasus                                                                                     |
| ------ | ----------------------------------------------------------------------------------------- |
| 400    | `photo_date` bukan format tanggal valid (`DD-MM-YYYY`), atau `child_id` bukan format UUID |
| 422    | `caption` kosong, atau `visibility="selected_only"` tapi `list_visibility` kosong         |
| 403    | `child_id` bukan milik user yang login                                                    |

- **Catatan [FIX v6]**:
    - `visibility` diisi enum (`all`/`private`/`selected_only`). `list_visibility` (array `contact_id`) hanya dipakai & wajib diisi ketika `visibility = "selected_only"` — masing-masing di-insert sebagai row di `photo_shares`.
    - **Mekanisme Perhitungan Streak Harian**:
        - Backend mengambil tanggal dari `photo_date` (format `DD-MM-YYYY`). Jika field ini tidak dikirim oleh client, backend menggunakan fallback tanggal hari ini zona WIB (`utils.TodayWIB()`).
        - Backend membandingkan tanggal tersebut dengan `children.last_streak_date`:
            - Jika `last_streak_date` bernilai `NULL` (pertama kali), streak dimulai dari `1`.
            - Jika selisih hari kalender (`diff`) tepat `1` hari (berturut-turut hari kemarin), nilai `streak_count` bertambah `+1`.
            - Jika selisih hari kalender > `1` hari (streak terputus), nilai `streak_count` direset kembali menjadi `1`.
            - Jika selisih hari kalender == `0` hari (sudah mengunggah foto sebelumnya pada hari kalender yang sama), nilai `streak_count` tetap (tidak bertambah).
            - Kolom `children.last_streak_date` di-update ke tanggal kalender tersebut.

### 49. Tambah foto (POV caregiver) [FIX v6]

- **Method & Path**: `POST /children/{child_id}/photos/caregiver`
- **Path Params**: `child_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body [FIX v6]**:

```json
{
    "url": "social/<mother_profile_id>/child-1.1.jpg",
    "is_review_required": true,
    "photo_date": "08-11-2026"
}
```

| Field              | Type    | Wajib            | Keterangan                                                                      |
| ------------------ | ------- | ---------------- | ------------------------------------------------------------------------------- |
| url                | string  | Ya               | Harus berupa relative R2 object key (cth: `social/...`)                         |
| is_review_required | boolean | Ya, harus `true` | validasi server: request dari caregiver wajib `true`                            |
| photo_date         | date    | Tidak            | `DD-MM-YYYY` (tanggal kalender lokal perangkat HP caregiver saat foto diunggah) |

- **Response Body (201)**: `{ "id": "<child_photo_id>" }`
- **Response Error**:

| Status | Kasus                                                                                     |
| ------ | ----------------------------------------------------------------------------------------- |
| 400    | `photo_date` bukan format tanggal valid (`DD-MM-YYYY`), atau `child_id` bukan format UUID |
| 403    | `child_id` bukan target `caregiver_engagements` aktif dari caregiver yang login           |
| 422    | `is_review_required` dikirim `false`                                                      |

- **Catatan [FIX v6]**:
    - `is_review_required` wajib `true` untuk upload dari caregiver; `visibility` otomatis memakai default kolom (`private`).
    - Mengikuti aturan perhitungan streak harian yang identik dengan Endpoint 47 menggunakan tanggal kalender `photo_date` (atau fallback `utils.TodayWIB()`).

### 50. [BARU] Tambah contact/teman

- **Method & Path**: `POST /mother-profiles/contacts`
- **Authorization**: `mother_profile_id` didapat dari token
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{ "friend_code": "A3B9K" }
```

| Field       | Type   | Wajib | Keterangan                                                                                                                                                  |
| ----------- | ------ | ----- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| friend_code | string | Ya    | Friend Code 5 karakter unik milik mother yang ingin ditambahkan (A-Z, 2-9, tidak memuat O, I, L). Tidak sensitif terhadap case (di-normalize ke uppercase). |

- **Response Body (201)**: `{ "id": "<contact_id>" }`
- **Response Error**:

| Status | Kasus                                                                                                                                      |
| ------ | ------------------------------------------------------------------------------------------------------------------------------------------ |
| 400    | format `friend_code` tidak valid (bukan 5 karakter atau memuat karakter terlarang) **ATAU** `friend_code` milik sendiri (self-add dicegah) |
| 403    | requester belum memiliki mother profile                                                                                                    |
| 404    | `friend_code` tidak ditemukan di database                                                                                                  |
| 409    | contact sudah ada sebelumnya untuk pasangan ini                                                                                            |

- **Catatan**:
    - Ini adalah **satu-satunya cara** untuk menambahkan contact/teman di sistem. Endpoint add contact langsung menggunakan `mother_profile_id` (UUID) ditiadakan.
    - Relasi pertemanan bersifat **mutual/dua arah** — satu panggilan endpoint ini akan me-resolve `friend_code` ke UUID pemiliknya lalu otomatis insert **dua baris** (`(mother_profile_id, related_mother_profile_id)` dan sebaliknya `(related_mother_profile_id, mother_profile_id)`) supaya kedua mother langsung saling melihat satu sama lain di list contacts masing-masing (endpoint 41). Hubungan pertemanan tidak memerlukan approval (instant mutual).

### 51. Edit foto

- **Method & Path**: `PATCH /children/{child_id}/photos/{child_photo_id}`
- **Authorization**: mother pemilik anak di foto tsb, ATAU (khusus field `is_review_required`) mother yang sedang me-review foto dari caregiver
- **Path Params**:
    - `child_id` (UUID)
    - `child_photo_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: semua field opsional

```json
{
    "caption": "razky breakfast telur pagi ini",
    "visibility": "selected_only",
    "list_visibility": ["<contact_id_1>"],
    "is_review_required": false
}
```

| Field              | Type          | Wajib                                           | Keterangan                                                           |
| ------------------ | ------------- | ----------------------------------------------- | -------------------------------------------------------------------- |
| caption            | string        | Tidak                                           |                                                                      |
| visibility         | enum          | Tidak                                           | `all`/`private`/`selected_only`                                      |
| list_visibility    | array\<UUID\> | Wajib jika `visibility="selected_only"` dikirim | replace-all `photo_shares` untuk foto ini                            |
| is_review_required | boolean       | Tidak                                           | dipakai mother untuk set `false` setelah approve foto dari caregiver |

- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                                                      |
| ------ | ---------------------------------------------------------- |
| 403    | bukan milik user yang login                                |
| 404    | tidak ditemukan                                            |
| 422    | `visibility="selected_only"` tapi `list_visibility` kosong |

- **Catatan**: celah dari v2 — tidak ada cara mengubah caption/visibility setelah upload, atau menandai foto dari caregiver sudah di-review.

### 52. [BARU] Hapus foto

- **Method & Path**: `DELETE /child-photos/{child_photo_id}`
- **Authorization**: mother pemilik anak di foto tsb
- **Path Params**: `child_photo_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan**: hard delete (`child_photos` tidak punya `deleted_at`); `photo_shares` terkait ikut terhapus lewat `ON DELETE CASCADE`.

---

## 7. Modul: Caregiver

### 53. Get list akses caregiver (POV mother)

- **Method & Path**: `GET /mother-profiles/caregiver-engagements`
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX v4] (200)**:

```json
[
    {
        "caregiver_engagement_id": "...",
        "child_id": "...",
        "child_name": "...",
        "caregiver_profile_id": "...",
        "caregiver_name": "...",
        "phone_number": "081234567899"
    }
]
```

| Field                   | Type           | Keterangan                                                                             |
| ----------------------- | -------------- | -------------------------------------------------------------------------------------- |
| caregiver_engagement_id | UUID           | `caregiver_engagements.id`                                                             |
| child_id, child_name    | UUID, string   | `child.id`, `child.full_name`                                                          |
| caregiver_profile_id    | UUID           | `caregiver_profiles.id`                                                                |
| caregiver_name          | string         | `users.full_name` (lewat `caregiver_profiles.user_id`)                                 |
| phone_number            | string \| null | **[FIX v4]** dari `users.phone_number` — nomor yang bisa dihubungi untuk caregiver ybs |

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |

- **Contoh query [FIX v4 — tambah `phone_number`]**:

```sql
SELECT
  c.id            AS child_id,
  c.full_name     AS child_name,
  ce.id           AS caregiver_engagement_id,
  ce.caregiver_profile_id,
  u.full_name     AS caregiver_name,
  u.phone_number  AS phone_number
FROM child c
JOIN caregiver_engagements ce ON ce.child_id = c.id
JOIN caregiver_profiles cp    ON cp.id = ce.caregiver_profile_id
JOIN users u                  ON u.id = cp.user_id
WHERE c.mother_profile_id = ?
  AND ce.deleted_at IS NULL;
```

### 54. [BARU] Get riwayat akses caregiver yang sudah dicabut (POV mother)

- **Method & Path**: `GET /mother-profiles/caregiver-engagements/revoked`
- **Authorization**: sama seperti endpoint 52
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: sama seperti endpoint 52 (termasuk `phone_number`), tapi filter `ce.deleted_at IS NOT NULL`
- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |

- **Contoh query**: sama seperti endpoint 52, ganti baris terakhir jadi `AND ce.deleted_at IS NOT NULL;`
- **Catatan**: celah dari v3 — endpoint 52 hanya menampilkan akses yang masih aktif, tidak ada cara melihat riwayat caregiver yang aksesnya sudah dicabut.

### 55. Hapus akses caregiver

- **Method & Path**: `DELETE /caregiver-engagements/{caregiver_engagement_id}`
- **Path Params**: `caregiver_engagement_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)
- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan**: soft delete — set `caregiver_engagements.deleted_at = now()`.

### 56. Get profil caregiver [FIX]

- **Method & Path**: `GET /caregiver-profiles`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body [FIX] (200)**: satu record `caregiver_profiles`, di-join ke `users` (konsisten dengan endpoint 6 versi mother):

```json
{
    "id": "...",
    "user_id": "...",
    "full_name": "...",
    "email": "...",
    "phone_number": "...",
    "photo_url": "..."
}
```

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan [FIX v3]**: sebelumnya hanya "satu record `caregiver_profiles`" (yang tabelnya cuma punya `id`/`user_id`/timestamp, tidak berguna untuk UI profil). Sekarang eksplisit di-join ke `users`, konsisten dengan endpoint 6. Relasi `caregiver_profiles`<->`users` bersifat 1:1, jadi tidak ada makna "terbaru" — cukup 1 record per user.

## 8. Modul: Medical

### 57. Get list medical_notes (aktif atau riwayat)

- **Method & Path**: `GET /medical-notes`
- **Auth**: wajib login; data dibatasi ke anak milik mother profile pengguna.
- **Path Params**: `-` (tidak ada)
- **Query Params**:

| Field        | Type    | Wajib | Keterangan                                                                                                      |
| :----------- | :------ | :---: | :-------------------------------------------------------------------------------------------------------------- |
| `status`     | enum    |  Ya   | `active` (`end_date >= CURRENT_DATE`) atau `history` (`end_date < CURRENT_DATE`). Tidak ada default di handler. |
| `child_name` | string  | Tidak | Filter exact match pada nama anak. Jika tidak dikirim, semua anak milik pengguna.                               |
| `month`      | integer | Tidak | Rentang 1–12; filter `EXTRACT(MONTH FROM start_date)` (berdasarkan tanggal awal intervensi catatan medis).      |

- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array ringkasan medical notes; array kosong `[]` bila tidak ada hasil.

```json
[
    {
        "id": "uuid-string",
        "child_name": "Budi Santoso",
        "start_date": "01-01-2026",
        "end_date": "22-07-2026",
        "evaluation_target": "Meningkatkan berat badan 2kg dalam 3 bulan",
        "created_at": "2025-01-15T10:30:00Z",
        "restrictions": {
            "prohibition_count": 3,
            "spice_count": 2,
            "cooking_method_count": 1
        }
    }
]
```

- **Response Error**:

| Status | Kasus                                                                                          |
| :----: | :--------------------------------------------------------------------------------------------- |
|  400   | `status` tidak dikirim atau bukan `active`/`history`; `month` di luar 1–12 atau bukan integer. |
|  401   | Pengguna tidak terautentikasi / user tidak ada di context.                                     |
|  403   | Pengguna tidak memiliki mother profile.                                                        |
|  500   | Kegagalan internal saat mengambil data.                                                        |

- **Catatan [FIX v6]**: Filter `status` menggunakan `end_date`. Filter `month` mencocokkan `start_date` (`DATE`) bukan `created_at`. Sorting: data diurutkan berdasarkan `created_at DESC` (terbaru dulu).

### 58. Get riwayat medical_notes

Endpoint yang sama dengan endpoint 56; gunakan `status=history`.

- **Method & Path**: `GET /medical-notes`
- **Auth**: wajib login; data dibatasi ke anak milik mother profile pengguna.
- **Path Params**: `-` (tidak ada)
- **Query Params**: sama dengan endpoint 56, dengan `status=history`.
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array format yang sama dengan endpoint 56, hanya berisi notes dengan `end_date < CURRENT_DATE`; diurutkan `created_at DESC`.

- **Response Error**: sama dengan endpoint 56.

### 59. Get rincian medical_notes [FIX v6]

- **Method & Path**: `GET /medical-notes/{medical_note_id}`
- **Auth**: divalidasi lewat `medical_note_id` -> pastikan `child_id` pemilik note tsb dimiliki oleh mother/caregiver yang login.
- **Path Params**: `medical_note_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Detail `medical_notes` beserta `medical_restrictions`, `mandatory_ingredients`, `daily_nutrition_targets`, dan `child_name`

```json
{
    "id": "uuid-string",
    "child_name": "Budi Santoso",
    "doctor_name": "Dr. Siti Rahayu",
    "str_number": "STR-123456789",
    "start_date": "01-01-2026",
    "end_date": "22-07-2026",
    "textures": ["Lembut", "Halus"],
    "max_sugar": "50g",
    "max_sodium": "1500mg",
    "max_liquid": 2000,
    "primary_intervention_goal": "Meningkatkan berat badan 2kg dalam 3 bulan",
    "evaluation_date": "15-04-2026",
    "evaluation_target": "Berat badan mencapai 12kg",
    "created_at": "2025-01-15T10:30:00Z",
    "restrictions": {
        "prohibitions": ["Makanan Keras", "Serat Tinggi"],
        "spices": ["Cabai", "Merica"],
        "cooking_methods": ["Digoreng"]
    },
    "priority_ingredients": [
        {
            "item_name": "Omega-3",
            "quantity": 500
        }
    ],
    "priority_cooking_methods": [
        {
            "item_name": "Kukus",
            "quantity": 1
        }
    ],
    "daily_nutrition_targets": [
        {
            "nutrient": "calorie",
            "quantity": 1500.0
        }
    ]
}
```

- **Response Error**:

| Status | Kasus                                                      |
| :----: | :--------------------------------------------------------- |
|  400   | Format `medical_note_id` bukan UUID yang valid.            |
|  401   | Pengguna tidak terautentikasi / user tidak ada di context. |
|  403   | Pengguna tidak memiliki akses ke medical note ini.         |
|  404   | `medical_note_id` tidak ditemukan.                         |
|  500   | Kegagalan internal saat mengambil detail.                  |

- **Catatan**: Field tanggal pada response diformat `DD-MM-YYYY`. `max_sugar`, `max_sodium`, dan `max_liquid` nullable. Array `textures`, `restrictions` dan seluruh priority/target arrays dikembalikan sebagai array kosong bila tidak ada data. Response menggunakan `priority_ingredients` dan `priority_cooking_methods`; tidak ada field `mandatory_ingredients` pada model response aktif.

### 60. Tambah catatan dokter [FIX v6]

- **Method & Path**: `POST /medical-notes`
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "child_id": "2c8c5e18-0eca-4bf8-9ef0-831dbc3358cb",
    "doctor_name": "Dr. Siti Rahayu",
    "str_number": "STR-123456789",
    "start_date": "01-01-2026",
    "end_date": "22-07-2026",
    "textures": ["Lembut", "Halus"],
    "max_sugar": "50g",
    "max_sodium": "1500mg",
    "max_liquid": 2000,
    "primary_intervention_goal": "Meningkatkan berat badan 2kg dalam 3 bulan",
    "evaluation_date": "15-04-2026",
    "evaluation_target": "Berat badan mencapai 12kg",
    "daily_nutrition_targets": [
        { "nutrient": "calorie", "quantity": 1500.0 },
        { "nutrient": "protein", "quantity": 80.0 },
        { "nutrient": "fat", "quantity": 50.0 },
        { "nutrient": "carbohydrate", "quantity": 200.0 }
    ],
    "priority_ingredients": [{ "item_name": "Omega-3", "quantity": 500 }],
    "priority_cooking_methods": [{ "item_name": "Kukus", "quantity": 1 }],
    "restrictions": {
        "prohibitions": ["Makanan Keras"],
        "spices": ["Cabai"],
        "cooking_methods": ["Digoreng"]
    }
}
```

| Field                     | Type            | Wajib | Keterangan                                                                                                                                            |
| ------------------------- | --------------- | ----- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| child_id                  | UUID            | Ya    | Anak yang dituju catatan ini                                                                                                                          |
| doctor_name               | string          | Ya    | Maks 150 karakter (NOT NULL)                                                                                                                          |
| str_number                | string          | Ya    | Maks 100 karakter (NOT NULL)                                                                                                                          |
| start_date                | date            | Ya    | Format: `DD-MM-YYYY` (NOT NULL)                                                                                                                       |
| end_date                  | date            | Ya    | Format: `DD-MM-YYYY` (NOT NULL)                                                                                                                       |
| textures                  | array\<string\> | Ya    | Array string, minimal 1 item (NOT NULL)                                                                                                               |
| max_sugar                 | string          | Tidak | Nullable - format bebas (contoh: "50g")                                                                                                               |
| max_sodium                | string          | Tidak | Nullable - format bebas (contoh: "1500mg")                                                                                                            |
| max_liquid                | integer         | Tidak | Nullable - dalam ml                                                                                                                                   |
| primary_intervention_goal | string          | Ya    | Text (NOT NULL)                                                                                                                                       |
| evaluation_date           | date            | Ya    | Format: `DD-MM-YYYY` (NOT NULL)                                                                                                                       |
| evaluation_target         | string          | Ya    | Text (NOT NULL)                                                                                                                                       |
| daily_nutrition_targets   | array           | Ya    | Array objek dengan `nutrient` (enum) dan `quantity` (float). **WAJIB 4 nutrient lengkap** (calorie, protein, fat, carbohydrate), tidak boleh duplikat |
| priority_ingredients      | array           | Tidak | Array objek dengan `item_name` (string) dan `quantity` (integer)                                                                                      |
| priority_cooking_methods  | array           | Tidak | Array objek dengan `item_name` (string) dan `quantity` (integer)                                                                                      |
| restrictions              | object          | Tidak | Objek dengan `prohibitions`, `spices`, `cooking_methods` (semua array string)                                                                         |

**Nutrient enum**: `calorie`, `protein`, `fat`, `carbohydrate`

- **Response Body (201)**: `{ "id": "<medical_note_id>" }`

- **Response Error**:

| Status | Kasus                                                         |
| :----: | :------------------------------------------------------------ |
|  400   | Format tanggal salah atau JSON tidak dapat di-bind.           |
|  401   | Pengguna tidak terautentikasi / user tidak ada di context.    |
|  403   | `child_id` bukan milik pengguna.                              |
|  404   | `child_id` tidak ditemukan.                                   |
|  422   | Field wajib kosong atau validasi jumlah/jenis nutrient gagal. |
|  500   | Kegagalan internal saat menyimpan.                            |

- **Catatan**: Tanggal request harus `DD-MM-YYYY` (format `models.DateLayout`). Field wajib mencakup `child_id`, `doctor_name`, `str_number`, `start_date`, `end_date`, `textures` minimal satu nilai, `primary_intervention_goal`, `evaluation_date`, `evaluation_target`, serta tepat empat target nutrisi unik (`calorie`, `protein`, `fat`, `carbohydrate`). `max_sugar`, `max_sodium`, `max_liquid`, priority items, dan restriction arrays opsional. Batas panjang nama dokter/STR tidak divalidasi oleh handler yang ditinjau.

### 61. Edit catatan dokter [FIX v6]

- **Method & Path**: `PATCH /medical-notes/{medical_note_id}`
- **Authorization**: sama seperti endpoint 58 (validasi ownership)
- **Path Params**: `medical_note_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: Semua field opsional, kirim hanya yang mau diubah

```json
{
    "doctor_name": "Dr. Siti Rahayu",
    "str_number": "STR-987654321",
    "start_date": "01-02-2026",
    "end_date": "30-08-2026",
    "textures": ["Agak Padat", "Lembut"],
    "max_sugar": "60g",
    "max_sodium": "1800mg",
    "max_liquid": 2500,
    "primary_intervention_goal": "Update goal",
    "evaluation_date": "20-05-2026",
    "evaluation_target": "Update target",
    "daily_nutrition_targets": [
        { "nutrient": "calorie", "quantity": 1600.0 },
        { "nutrient": "protein", "quantity": 85.0 },
        { "nutrient": "fat", "quantity": 55.0 },
        { "nutrient": "carbohydrate", "quantity": 210.0 }
    ],
    "priority_ingredients": [{ "item_name": "Vitamin D", "quantity": 200 }],
    "priority_cooking_methods": [{ "item_name": "Rebus", "quantity": 1 }],
    "restrictions": {
        "prohibitions": ["Makanan Keras"],
        "spices": ["Cabai"],
        "cooking_methods": ["Dikukus"]
    }
}
```

| Field                     | Type            | Wajib | Keterangan                                                                                                                              |
| ------------------------- | --------------- | ----- | --------------------------------------------------------------------------------------------------------------------------------------- |
| doctor_name               | string          | Tidak | Maks 150 karakter                                                                                                                       |
| str_number                | string          | Tidak | Maks 100 karakter                                                                                                                       |
| start_date                | date            | Tidak | Format: `DD-MM-YYYY`                                                                                                                    |
| end_date                  | date            | Tidak | Format: `DD-MM-YYYY`                                                                                                                    |
| textures                  | array\<string\> | Tidak | Replace all - array string, minimal 1 item                                                                                              |
| max_sugar                 | string          | Tidak | Nullable - format bebas (contoh: "60g")                                                                                                 |
| max_sodium                | string          | Tidak | Nullable - format bebas (contoh: "1800mg")                                                                                              |
| max_liquid                | integer         | Tidak | Nullable - dalam ml                                                                                                                     |
| primary_intervention_goal | string          | Tidak | Text                                                                                                                                    |
| evaluation_date           | date            | Tidak | Format: `DD-MM-YYYY`                                                                                                                    |
| evaluation_target         | string          | Tidak | Text                                                                                                                                    |
| daily_nutrition_targets   | array           | Ya    | Replace all - array objek nutrient & quantity. **WAJIB 4 nutrient lengkap** (calorie, protein, fat, carbohydrate), tidak boleh duplikat |
| priority_ingredients      | array           | Tidak | Replace all - array objek item_name & quantity (integer)                                                                                |
| priority_cooking_methods  | array           | Tidak | Replace all - array objek item_name & quantity (integer)                                                                                |
| restrictions              | object          | Tidak | Replace all - objek dengan `prohibitions`, `spices`, `cooking_methods` (semua array string)                                             |

- **Request Body**: semua field selain `medical_note_id` opsional; field yang dikirim akan diubah. Untuk array/restrictions yang didukung, pengiriman mengganti seluruh isi array/kategori terkait.

- **Response Body (200)**: body kosong.

- **Response Error**:

| Status | Kasus                                                                                             |
| :----: | :------------------------------------------------------------------------------------------------ |
|  400   | Format `medical_note_id` tidak valid, JSON gagal di-bind, atau format tanggal salah.              |
|  401   | Pengguna tidak terautentikasi / user tidak ada di context.                                        |
|  403   | Pengguna tidak memiliki akses ke medical note ini.                                                |
|  404   | `medical_note_id` tidak ditemukan.                                                                |
|  422   | Field string yang dikirim kosong, atau `textures` / `daily_nutrition_targets` kosong/tidak valid. |
|  500   | Kegagalan internal saat update.                                                                   |

- **Catatan**: Tanggal yang dikirim harus `DD-MM-YYYY`. PATCH hanya mengubah field yang diberikan; namun pointer scalar yang dikirim `null` tidak dapat dibedakan dari tidak dikirim dan tidak menghapus nilai nullable. `daily_nutrition_targets`, `priority_ingredients`, `priority_cooking_methods`, `textures`, dan kategori `restrictions` menggunakan replace-all bila properti tersebut diberikan. `daily_nutrition_targets` tetap harus berisi tepat empat nutrient unik yang valid.

### 62. Hapus catatan dokter

- **Method & Path**: `DELETE /medical-notes/{medical_note_id}`
- **Authorization**: sama seperti endpoint 58 (validasi ownership)
- **Path Params**: `medical_note_id` (UUID)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: `-` (body kosong)

- **Response Error**:

| Status | Kasus                       |
| ------ | --------------------------- |
| 403    | bukan milik user yang login |
| 404    | tidak ditemukan             |

- **Catatan**: Hard delete (`medical_notes` tidak punya `deleted_at`). `medical_restrictions`, `mandatory_ingredients`, dan `daily_nutrition_targets` terkait ikut terhapus lewat `ON DELETE CASCADE`.

---

## 9. Modul: Notification

### 63. Get seluruh notifikasi [FIX]

- **Method & Path [FIX]**: `GET /notifications`
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)

- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Array dari `notifications`

```json
[
    {
        "id": "...",
        "title": "...",
        "message": "...",
        "notification_type": "meal_reminder",
        "created_at": "..."
    }
]
```

### 64. Get notifikasi terbaru

- **Method & Path**: `GET /notifications/latest`
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: Objek `notifications` tunggal terbaru

```json
{
    "id": "...",
    "title": "...",
    "message": "...",
    "notification_type": "meal_reminder",
    "created_at": "..."
}
```

- **Response Error**:

| Status | Kasus                               |
| ------ | ----------------------------------- |
| 404    | Tidak ada notifikasi yang ditemukan |

- **Catatan [FIX v3]**: **Keterbatasan skema** — tabel `notifications` tidak punya kolom `is_read`, sehingga fitur "tandai sudah dibaca"/badge unread **tidak bisa diimplementasikan** dengan skema saat ini. Kalau dibutuhkan, perlu penambahan kolom `is_read BOOLEAN NOT NULL DEFAULT false` di migration terpisah (di luar cakupan dokumen ini).

## 10. Modul: Dashboard (gabungan)

### 65. Get seluruh anak + tinggi, berat, skor KPSP, protein

- **Method & Path**: `GET /dashboard/children`
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**: list, tiap item:

```json
[
    {
        "id": "c1388147-3a13-43f9-ba8d-a417e29cb040",
        "full_name": "Alya Santoso",
        "photo_url": "https://pub-f0a5b9ad0ac748b999bd2def474e2b70.r2.dev/child-profile/...",
        "age": "2 tahun 3 bulan",
        "gender": "female",
        "height_cm": 89,
        "weight_kg": 12.4,
        "kpsp_score": 8,
        "kpsp_answers_count": 10,
        "protein": 30,
        "target_protein": 35,
        "streak": 5,
        "status_growth": "Normal",
        "status_development": "Sesuai",
        "status_nutrition": "Normal",
        "status": "Tumbuh Optimal"
    }
]
```

| Field                   | Type            | Keterangan                                                                                           |
| ----------------------- | --------------- | ---------------------------------------------------------------------------------------------------- |
| id, full_name           | UUID, string    | Data profil anak dari tabel `children`                                                               |
| photo_url               | string \| null  | Presigned GET URL foto anak                                                                          |
| age                     | string          | Format teks usia anak (dihitung on-the-fly dari `birth_date` ke hari ini, contoh: "2 tahun 3 bulan") |
| gender                  | enum            | `male` / `female`                                                                                    |
| height_cm, weight_kg    | number \| null  | dari `child_growth_reports` **terbaru** per `child_id`                                               |
| kpsp_score              | integer \| null | Skor KPSP dari `child_development_reports` **terbaru** per `child_id`                                |
| kpsp_answers_count      | integer \| null | Jumlah soal KPSP yang telah dijawab                                                                  |
| protein, target_protein | number \| null  | Konsumsi & target protein harian dari `child_nutrition_reports` **terbaru** per `child_id`           |
| streak                  | integer         | Jumlah hari berturut-turut upload foto. Divalidasi terhadap hari ini zona WIB (lihat Catatan).       |
| status_growth           | string          | Status pertumbuhan antropometri (Normal, Berisiko, dll)                                              |
| status_development      | string          | Status skrining KPSP (Sesuai, Meragukan, Penyimpangan)                                               |
| status_nutrition        | string          | Status evaluasi gizi (Normal, Kurang Optimal, Berisiko, Sangat Buruk)                                |
| status                  | string          | Status Gabungan. Lihat aturan penentuan di bawah.                                                    |

**Aturan Penentuan Status Gabungan (Tumbuh, Kembang, Nutrisi):**
Berdasarkan parameter warna dari ketiga status (Hijau = Normal/Sesuai/Baik, Kuning = Berisiko/Meragukan/Kurang Optimal, Merah = Sangat Buruk/Penyimpangan):

- Jika terdapat 3 indikator Merah ➔ **"Perlu Konsultasi"**
- Jika terdapat 2 indikator Merah ➔ **"Perlu Pendampingan"**
- Jika terdapat 1 indikator Merah ➔ **"Perlu Perhatian"**
- Jika tidak ada Merah, dan terdapat 3 indikator Kuning ➔ **"Perlu Perhatian"**
- Jika tidak ada Merah, dan terdapat 1 atau 2 indikator Kuning ➔ **"Perkembangan Baik"**
- Jika semuanya (3 indikator) bernilai Hijau ➔ **"Tumbuh Optimal"**
- Jika salah satu/lebih dari ketiga status tersebut belum memiliki data ("Tidak Diketahui" / "Tidak Tersedia") ➔ **"Data Belum Lengkap"**

- **Response Error**:

| Status | Kasus                                           |
| ------ | ----------------------------------------------- |
| 403    | `mother_profile_id` bukan milik user yang login |

- **Catatan [FIX v6]**:
    - `height_cm`/`weight_kg` diambil dari `child_growth_reports` **terbaru**, `kpsp_score` dari `child_development_reports` **terbaru**, `protein` (+`target_protein`) dari `child_nutrition_reports` **terbaru**.
    - **Validasi Streak Dinamis**: Nilai `streak` dihitung secara aman terhadap tanggal hari ini zona WIB (`utils.TodayWIB()`). Jika tanggal foto terakhir (`children.last_streak_date`) sudah lewat lebih dari 1 hari kalender sebelum hari ini, nilai `streak` yang dikembalikan adalah `0` (streak terputus). Hal ini memastikan tampilan dashboard selalu konsisten bagi pengguna di seluruh zona waktu Indonesia.

---

## 11. Modul: Checkin

### 66. Generate Checkin QR Token (POV Ibu)

- **Method & Path [BARU]**: `POST /checkin/generate`
- **Authorization**: `Bearer <token>` (Ibu)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "childId": "123e4567-e89b-12d3-a456-426614174000"
}
```

- **Response Body (200)**:

```json
{
    "token": "4a2b8c9d1e3f...",
    "expiresAt": "2026-08-04T12:05:00Z"
}
```

### 67. Validate Checkin QR (POV Caregiver)

- **Method & Path [BARU]**: `POST /checkin/validate`
- **Authorization**: `Bearer <token>` (Caregiver)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "token": "4a2b8c9d1e3f..."
}
```

- **Response Body (200)**:

```json
{
    "valid": true,
    "engagementId": "...",
    "checkedInAt": "2026-08-04T12:02:00Z"
}
```

- **Response Error**:

| Status | Kasus                                 |
| ------ | ------------------------------------- |
| 404    | `token not found` / `child not found` |
| 403    | `token expired` (token kedaluwarsa)   |
| 403    | User tidak punya profile caregiver    |

> **Catatan**: Jika `active engagement already exists`, API tetap akan mengembalikan status **200 OK** (karena secara bisnis ini tetap dianggap sebagai check-in yang sukses) namun tanpa ID _engagement_ baru.

## 12. Modul: Images (Upload R2)

### 68. [BARU] Dapatkan URL Presign untuk Upload Gambar ke R2

- **Method & Path**: `POST /images/presign-upload`
- **Authorization**: `user_id` diambil dari token
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**:

```json
{
    "category": "social",
    "owner_id": "",
    "child_id": "0c4b4722-...",
    "content_type": "image/webp"
}
```

| Field        | Type   | Wajib | Keterangan                                                                                                      |
| ------------ | ------ | ----- | --------------------------------------------------------------------------------------------------------------- |
| category     | string | Ya    | enum: `profile`, `child-profile`, `social`                                                                      |
| owner_id     | string | Tidak | Abaikan jika kategori `social`/`child-profile`. Relevan hanya jika ada kasus `owner_id` manual.                 |
| child_id     | string | Ya\*  | **Wajib diisi** jika `category` adalah `social` atau `child-profile` untuk cross-checking & folder positioning. |
| content_type | string | Ya    | `image/webp`, `image/jpeg`, atau `image/png`                                                                    |

- **Response Body (200)**:

```json
{
    "upload_url": "https://<account>.r2.cloudflarestorage.com/nusagizi-storage/social/mother_profile_id/uuid.webp?X-Amz-Algorithm=...",
    "object_key": "social/1234abcd.../abcd1234....webp"
}
```

- **Response Error**:

| Status | Kasus                                          |
| ------ | ---------------------------------------------- |
| 400    | Parameter `category` atau `content_type` salah |
| 403    | User tidak punya hak akses ke `child_id` tsb   |

---

## 13. Modul: Meal Alarm

### 69. [BARU] Get daftar 5 alarm makan ibu

- **Method & Path**: `GET /profile/alarms`
- **Authorization**: `user_id` diambil dari token (harus memiliki `mother_profiles`)
- **Path Params**: `-` (tidak ada)
- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada)
- **Response Body (200)**:

```json
[
    {
        "meal_time": "breakfast",
        "title": "Sarapan",
        "time": "07.00 - 08.00",
        "is_active": false
    },
    {
        "meal_time": "morning_snack",
        "title": "Selingan Siang",
        "time": "10.00 - 11.00",
        "is_active": false
    },
    {
        "meal_time": "lunch",
        "title": "Makan Siang",
        "time": "12.00 - 13.00",
        "is_active": false
    },
    {
        "meal_time": "afternoon_snack",
        "title": "Selingan Sore",
        "time": "15.00 - 16.00",
        "is_active": false
    },
    {
        "meal_time": "dinner",
        "title": "Makan Malam",
        "time": "18.00 - 19.00",
        "is_active": false
    }
]
```

| meal_time | string | Nilai enum sesi makan (`breakfast`, `morning_snack`, `lunch`, `afternoon_snack`, `dinner`) |
| title | string | Nama sesi makan ("Sarapan", "Selingan Siang", dst.) |
| time | string | Rentang jam makan tetap yang didefinisikan backend |
| is_active | boolean | Status alarm aktif (`true`) atau mati (`false`) |

- **Response Error**:

| Status | Kasus                                   |
| ------ | --------------------------------------- |
| 401    | Token tidak ada atau tidak valid        |
| 403    | User login tidak memiliki profil mother |
| 500    | Terjadi kesalahan internal server       |

### 70. [BARU] Toggle status on/off alarm makan

- **Method & Path**: `PATCH /profile/alarms/{meal_time}`
- **Authorization**: `user_id` diambil dari token (harus memiliki `mother_profiles`)
- **Path Params**:

| Field     | Type   | Wajib | Keterangan                                |
| --------- | ------ | ----- | ----------------------------------------- |
| meal_time | string | Ya    | Nilai enum sesi makan yang akan di-toggle |

- **Query Params**: `-` (tidak ada)
- **Request Body**: `-` (tidak ada body)
- **Response Body (200)**:

```json
{
    "meal_time": "breakfast",
    "title": "Sarapan",
    "time": "07.00 - 08.00",
    "is_active": true
}
```

| 400 | `meal_time` bukan nilai enum yang valid |
| 401 | Token tidak ada atau tidak valid |
| 403 | User login tidak memiliki profil mother |
| 404 | Alarm dengan `meal_time` tersebut tidak ada |
| 500 | Terjadi kesalahan internal server |

## Ringkasan Semua Endpoint (1-70)

| #   | Modul                    | Method & Path                                                                  | Ringkasan                                                                     |
| --- | ------------------------ | ------------------------------------------------------------------------------ | ----------------------------------------------------------------------------- |
| 1   | Auth & User Profile      | `PATCH /user`                                                                  | Update profil user                                                            |
| 2   | Auth & User Profile      | `DELETE /user`                                                                 | Hapus user (soft delete)                                                      |
| 3   | Auth & User Profile      | `GET /user`                                                                    | [BARU] Get profil user sendiri                                                |
| 4   | Auth & User Profile      | `POST /mother-profiles`                                                        | [BARU] Daftar sebagai mother (pilih role)                                     |
| 5   | Auth & User Profile      | `POST /caregiver-profiles`                                                     | [BARU] Daftar sebagai caregiver (pilih role)                                  |
| 6   | Auth & User Profile      | `GET /mother-profiles`                                                         | [BARU] Get profil mother sendiri (termasuk friend_code)                       |
| 7   | Child Profile            | `POST /children`                                                               | Tambah profil anak + data pertumbuhan awal [FIX v6]                           |
| 8   | Child Profile            | `PATCH /children/{child_id}`                                                   | Update profil anak                                                            |
| 9   | Child Profile            | `DELETE /children/{child_id}`                                                  | [BARU] Hapus profil anak (soft delete)                                        |
| 10  | Child Profile            | `GET /children/{child_id}/profile`                                             | [BARU] Get detail profil anak                                                 |
| 11  | Child Profile            | `GET /children`                                                                | [BARU] Get list anak milik mother (ringan)                                    |
| 12  | Child Profile            | `GET /children/{child_id}`                                                     | [BARU] Get profil anak (ringan)                                               |
| 13  | Child Growth             | `GET /children/{child_id}/growth-reports/latest`                               | Get child_growth_reports terbaru                                              |
| 14  | Child Growth             | `GET /children/{child_id}/growth-analyses`                                     | Get child_growth_analyses (filter age-range & analysis_type) [FIX]            |
| 15  | Child Growth             | `GET /children/{child_id}/growth-reports`                                      | Get riwayat child_growth_reports                                              |
| 16  | Child Growth             | `POST /children/{child_id}/growth-reports`                                     | Tambah child_growth_reports                                                   |
| 17  | Child Growth             | `PATCH /growth-reports/{child_growth_report_id}`                               | [BARU] Edit child_growth_reports                                              |
| 18  | Child Growth             | `DELETE /growth-reports/{child_growth_report_id}`                              | [BARU] Hapus child_growth_reports                                             |
| 19  | Child Development (KPSP) | `GET /children/{child_id}/development-reports/latest`                          | Get child_development_reports terbaru + 4 domain                              |
| 20  | Child Development (KPSP) | `GET /children/{child_id}/development-reports`                                 | Get riwayat asesmen KPSP                                                      |
| 21  | Child Development (KPSP) | `GET /development-reports/{child_development_report_id}`                       | Get detail hasil asesmen KPSP                                                 |
| 22  | Child Development (KPSP) | `GET /assessment-kpsp-questions`                                               | Get pertanyaan assessment_kpsp_questions                                      |
| 23  | Child Development (KPSP) | `POST /children/{child_id}/development-reports`                                | Simpan hasil asesmen KPSP (create)                                            |
| 24  | Child Development (KPSP) | `PATCH /children/{child_id}/development-reports/{child_development_report_id}` | Update hasil asesmen KPSP terbaru                                             |
| 25  | Child Development (KPSP) | `GET /checklist-milestone-tasks`                                               | Get checklist_milestone_tasks                                                 |
| 26  | Child Development (KPSP) | `GET /children/{child_id}/development-reports/{report_id}/recommendations`     | Get rekomendasi aksi KPSP berdasarkan hasil asesmen                           |
| 27  | Child Development (KPSP) | `PATCH /children/{child_id}/checklist-milestone-progress`                      | Tandai checklist milestone (Sync / UPSERT)                                    |
| 28  | Child Development (KPSP) | `DELETE /development-reports/{child_development_report_id}`                    | [BARU] Hapus development-report (salah input)                                 |
| 29  | Child Nutrition          | `GET /children/{child_id}/nutrition/today`                                     | Get nutrition report + menu hari ini + shopping list (POV mother)             |
| 30  | Child Nutrition          | `POST /children/{child_id}/nutrition/reuse-recipe`                             | Reuse Recipe (Tukar Menu dengan Hari Lalu)                                    |
| 31  | Child Nutrition          | `PATCH /recipes/{recipe_id}/complete`                                          | Update status selesai recipe                                                  |
| 32  | Child Nutrition          | `PATCH /recipes/{recipe_id}/bookmark`                                          | [BARU] Update bookmark recipe                                                 |
| 33  | Child Nutrition          | `GET /recipes/{recipe_id}`                                                     | Get detail recipe                                                             |
| 34  | Child Nutrition          | `PATCH /recipes/main-ingredients/priority`                                     | Tukar prioritas main_ingredients [FIX v6]                                     |
| 35  | Child Nutrition          | `GET /children/{child_id}/recipes/bookmarked`                                  | Get bookmark menu                                                             |
| 36  | Child Nutrition          | `GET /children/{child_id}/nutrition-reports`                                   | [BARU] Get riwayat nutrition report per bulan [FIX v6]                        |
| 37  | Child Nutrition          | `GET /menu/daily-shop`                                                         | [BARU] Get list ingredient untuk daily shop (POV Mother & Caregiver)          |
| 38  | Child Nutrition          | `GET /children/{child_id}/nutrition-reports/today/shopping`                    | [BARU] Get menu hari ini + shopping list (POV caregiver)                      |
| 39  | Child Nutrition          | `POST /menu/generate/from-child`                                               | [BARU] Generate menu dari AI Food Engine (opsional start_date) [FIX v6]       |
| 40  | Child Nutrition          | `GET /children/{child_id}/nutrition-reports/{report_id}`                       | [BARU] Get report menu by ID                                                  |
| 41  | Child Nutrition          | `POST /menu/skip-today`                                                        | [BARU] Skip menu hari ini + shift menu berikutnya mundur 1 hari               |
| 42  | Photos & Contacts        | `GET /mother-profiles/contacts`                                                | Get list teman (contacts)                                                     |
| 43  | Photos & Contacts        | `DELETE /contacts/{contact_id}`                                                | Hapus teman                                                                   |
| 44  | Photos & Contacts        | `GET /mother-profiles/child-photos`                                            | Get foto anak milik mother (Timeline harian / Carousel / All) [FIX v6]        |
| 45  | Photos & Contacts        | `GET /contacts/{contact_id}/child-photos`                                      | Get foto anak dari suatu contact                                              |
| 46  | Photos & Contacts        | `GET /mother-profiles/child-photos/all`                                        | Get semua foto (gabungan 39+40)                                               |
| 47  | Photos & Contacts        | `GET /child-photos/{child_photo_id}`                                           | Get detail foto                                                               |
| 48  | Photos & Contacts        | `POST /children/{child_id}/photos/mother`                                      | Tambah foto (POV mother, streak photo_date) [FIX v6]                          |
| 49  | Photos & Contacts        | `POST /children/{child_id}/photos/caregiver`                                   | Tambah foto (POV caregiver, streak photo_date) [FIX v6]                       |
| 50  | Photos & Contacts        | `POST /mother-profiles/contacts`                                               | [BARU] Tambah contact/teman via friend code                                   |
| 51  | Photos & Contacts        | `PATCH /children/{child_id}/photos/{child_photo_id}`                           | [BARU] Edit foto                                                              |
| 52  | Photos & Contacts        | `DELETE /child-photos/{child_photo_id}`                                        | [BARU] Hapus foto                                                             |
| 53  | Caregiver                | `GET /mother-profiles/caregiver-engagements`                                   | Get list akses caregiver (POV mother)                                         |
| 54  | Caregiver                | `GET /mother-profiles/caregiver-engagements/revoked`                           | [BARU] Get riwayat akses caregiver yang sudah dicabut (POV mother)            |
| 55  | Caregiver                | `DELETE /caregiver-engagements/{caregiver_engagement_id}`                      | Hapus akses caregiver                                                         |
| 56  | Caregiver                | `GET /caregiver-profiles`                                                      | Get profil caregiver [FIX]                                                    |
| 57  | Medical                  | `GET /medical-notes`                                                           | Get list medical_notes aktif per anak (filter month pada start_date) [FIX v6] |
| 58  | Medical                  | `GET /medical-notes`                                                           | Get riwayat medical_notes [FIX v6]                                            |
| 59  | Medical                  | `GET /medical-notes/{medical_note_id}`                                         | Get rincian medical_notes                                                     |
| 60  | Medical                  | `POST /medical-notes`                                                          | Tambah catatan dokter                                                         |
| 61  | Medical                  | `PATCH /medical-notes/{medical_note_id}`                                       | [BARU] Edit catatan dokter                                                    |
| 62  | Medical                  | `DELETE /medical-notes/{medical_note_id}`                                      | [BARU] Hapus catatan dokter                                                   |
| 63  | Notification             | `GET /notifications`                                                           | Get seluruh notifikasi [FIX]                                                  |
| 64  | Notification             | `GET /notifications/latest`                                                    | Get notifikasi terbaru                                                        |
| 65  | Dashboard (gabungan)     | `GET /dashboard/children`                                                      | Get seluruh anak + pertumbuhan, KPSP, gizi & streak valid [FIX v6]            |
| 66  | Checkin                  | `POST /checkin/generate`                                                       | Generate Checkin QR Token (POV Ibu)                                           |
| 67  | Checkin                  | `POST /checkin/validate`                                                       | Validate Checkin QR (POV Caregiver)                                           |
| 68  | Images                   | `POST /images/presign-upload`                                                  | [BARU] Dapatkan URL Presign untuk Upload Gambar ke R2                         |
| 69  | Meal Alarm               | `GET /profile/alarms`                                                          | [BARU] Get daftar 5 alarm makan ibu                                           |
| 70  | Meal Alarm               | `PATCH /profile/alarms/{meal_time}`                                            | [BARU] Toggle status on/off alarm makan                                       |

---
