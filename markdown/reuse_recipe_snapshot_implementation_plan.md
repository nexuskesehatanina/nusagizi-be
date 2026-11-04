# Implementation Plan — Snapshot Resep per Laporan

> **Status:** Draft implementasi  
> **Tujuan:** Reuse membuat salinan resep khusus untuk laporan tujuan agar riwayat laporan sumber tetap utuh.  
> **Batasan:** Pakai tabel existing dari migration 000004; tidak membuat tabel baru.

## 1. Keputusan desain

Resep yang terhubung ke laporan diperlakukan sebagai snapshot untuk laporan itu. Saat resep dari Laporan A digunakan pada Laporan B, buat row baru di `recipes` dengan UUID baru, salin detailnya, lalu hubungkan row baru ke Laporan B melalui `child_nutrition_recipes`. Jangan mengubah source.

```text
Before:
Laporan A ─┐
           ├─ child_nutrition_recipes ─ recipes X ─ detail X
Laporan B ─┘

After reuse:
Laporan A ─ child_nutrition_recipes ─ recipes X  ─ detail X
Laporan B ─ child_nutrition_recipes ─ recipes X' ─ detail X'
                                         X' != X
```

Reuse tidak mengubah resep sumber X atau Laporan A.

## 2. Skema yang digunakan

Mengacu pada [migration 000004](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L297-L415):

| Tabel | Peran |
|---|---|
| `child_nutrition_reports` | Laporan per anak/tanggal. |
| `recipes` | Atribut resep; snapshot menjadi row baru ber-ID baru. |
| `child_nutrition_recipes` | Junction report-recipe dan `portions_consumed`. |
| `main_ingredients` | Bahan, FK ke `recipes.id`. |
| `cooking_steps` | Langkah masak, FK ke `recipes.id`. |
| `recipe_spices` | Bumbu, FK ke `recipes.id`. |
| `ingredients` | Master bahan yang direferensikan; tidak diduplikasi. |

Relasi: `child_nutrition_reports 1:N child_nutrition_recipes N:1 recipes`; `recipes 1:N` ke masing-masing tabel detail.

**Audit wajib sebelum coding:** semua migration setelah 000004, FK/kolom yang memakai `recipe_id`, kolom gram dari migration 000010, dan semua detail lain harus diperiksa. Clone setiap detail yang merupakan bagian resep; jangan clone master `ingredients`.

## 3. Aturan domain

1. Target report harus sudah ada berdasarkan child dan tanggal.
2. User harus punya akses ke child.
3. Source harus tervalidasi milik/tersedia untuk child target sesuai aturan produk.
4. Snapshot baru memakai ID berbeda dari source dan old target.
5. Salin atribut resep dan seluruh detail yang dapat diedit/ditampilkan.
6. `portions_consumed` snapshot baru diinisialisasi `0` (sesuai perilaku saat ini).
7. Ganti tepat satu resep target dengan `meal_time` yang sama; setiap laporan wajib memiliki tepat satu resep untuk setiap `meal_time`.
8. Resep lama target dihapus hanya bila tak lagi direferensikan report mana pun.
9. Report sumber dan data source tak berubah.

## 4. Perubahan Endpoint 30 (reuse)

Kontrak HTTP tetap `POST /children/{child_id}/nutrition/reuse-recipe`, body `source_recipe_id` dan `report_date`; response sukses tetap seperti dokumentasi endpoint.

### Handler/service

Pertahankan parsing UUID/date, bind JSON, dan access check. Service mencari target report, memvalidasi source, lalu memanggil satu operasi repository atomik. Pemeriksaan source/slot yang rentan race sebaiknya divalidasi ulang di dalam transaksi. Gunakan typed/sentinel errors untuk mapping, bukan pencocokan string bila memungkinkan.

### Repository transaction

Urutan:

1. Begin transaction.
2. Lock report target (`SELECT ... FOR UPDATE`) untuk serialisasi operasi pada report tersebut.
3. Baca/validasi source dan ownership di transaksi.
4. Insert salinan `recipes` tanpa menyalin PK/timestamps; ambil UUID baru dengan `RETURNING id`.
5. Clone `main_ingredients` ke recipe ID baru, termasuk ingredient, unit, priority, slot, serta kolom gram aktif. PK detail baru dari default.
6. Clone `cooking_steps` (step number, instruction, image dan field aktif lainnya), PK detail baru.
7. Clone `recipe_spices`, PK detail baru.
8. Cari tepat satu old recipe pada report target untuk meal_time yang sama. Karena setiap report wajib memiliki satu resep per meal_time, data tidak ada atau duplikat menunjukkan pelanggaran integritas; gagalkan transaksi dan laporkan internal/data-integrity error, bukan insert atau memilih row arbitrer.
9. Hapus junction old recipe dari report target.
10. Insert junction `(target_report_id, new_recipe_id, portions_consumed=0)`.
11. Hapus old target recipe hanya jika `NOT EXISTS` pada seluruh junction. Lakukan setelah unlink; FK cascade akan membersihkan detail orphan.
12. Recalculate report target bila aturan nutrisi mengharuskannya.
13. Commit. Error di tahap mana pun rollback clone, detail, relasi, dan recalc.

Semua SQL selama transaksi memakai `tx`, bukan `pool`.

Contoh konseptual clone utama (kolom final harus diverifikasi):

```sql
INSERT INTO recipes (
  name, meal_time, meal_texture, calories, protein, carbohydrate, fat,
  description, image_url, cooking_time, is_bookmarked
)
SELECT name, meal_time, meal_texture, calories, protein, carbohydrate, fat,
       description, image_url, cooking_time, FALSE
FROM recipes WHERE id = $1
RETURNING id;
```

Detail memakai `INSERT ... SELECT`, mengganti `recipe_id` dengan ID baru dan tidak menyalin PK lama. `is_bookmarked` pada snapshot baru harus selalu `FALSE`; nilai bookmark source tidak disalin.

## 5. Nutrisi dan kalkulasi ulang

Audit implementasi kalkulasi: apakah makro recipe dihitung dari bahan, apakah total `child_nutrition_reports` agregat recipe dan `portions_consumed`, serta mekanisme kalkulasi ulang yang sudah ada. Jika total laporan adalah agregat menu, reuse/edit harus menghitung ulang report target dalam transaksi; jangan mengubah report sumber atau target harian. Gunakan helper kalkulasi bersama.

## 6. Ownership, slot, concurrency, FK

- Audit query ownership yang memakai `LIMIT 1`; jangan menganggap recipe ID global milik satu child jika dapat terhubung ke beberapa report/child.
- Terapkan invariant satu resep per meal_time; jika ditemukan ketiadaan/duplikasi pada target, gagalkan transaksi sebagai data-integrity error.
- Lock report target `FOR UPDATE` agar request reuse bersamaan terserialisasi.
- `child_nutrition_recipes` punya PK gabungan; tangani unique violation.
- Hapus junction sebelum mencoba hapus recipe; `NOT EXISTS` menjaga recipe yang masih dipakai.
- Child detail memakai cascade ketika recipe benar-benar dihapus; master `ingredients` tetap direferensikan, tidak dicopy.

## 7. Error/API

| Kasus | Status |
|---|---:|
| Body/UUID/tanggal tidak valid | 400 |
| Akses child ditolak | 403 |
| Target report/source tidak ditemukan | 404 |
| Source recipe bukan milik child target | 400 |
| Slot ganda/konflik data | 409 bila kontrak mengizinkan |
| Database/internal | 500 |

Selaraskan handler dan `endpoint.md`; jangan bocorkan SQL/internal errors.

## 8. Tahapan implementasi

### Tahap 0 — Audit dan keputusan

- Baca migration 000004 dan semua migration setelahnya.
- Cari seluruh tabel/FK/query yang memakai `recipe_id`.
- Audit semua operasi create/delete recipe, detail, dan kalkulasi makro.
- Terapkan aturan source-date, satu resep per meal_time, bookmark default `FALSE`, dan keputusan recalculation.
- Hasilkan daftar kolom lengkap yang harus dicopy.

### Tahap 1 — Repository reuse

- Implementasi clone recipe + seluruh detail dalam transaction.
- Implementasi locking, validasi slot, relink, orphan cleanup, recalc bila perlu.
- Pastikan rollback bersih dan error terklasifikasi.

### Tahap 2 — Service/handler

- Integrasikan operasi baru tanpa memindahkan SQL ke handler.
- Validasi ownership dan target secara aman.
- Pertahankan kontrak response dan update mapping error.

### Tahap 4 — Audit data dan rollout

- Audit recipe ID yang terhubung ke lebih dari satu report.
- Hindari backfill massal tanpa backup dan aturan canonical.
- Deploy reuse snapshot; endpoint edit resep tidak termasuk dalam scope ini.
- Monitor constraint errors, duplicate slots, clone failures, orphan, dan stale totals.

## 9. Test plan

### Repository integration

- Snapshot memiliki UUID berbeda; field resep tersalin.
- Semua ingredients (termasuk gram), steps, spices tersalin dengan PK detail baru.
- Master ingredient tidak diduplikasi.
- Source row/detail/junction pada report A tidak berubah.
- Report B tertaut ke snapshot baru dengan portions 0.
- Old target unlink; recipe lama dihapus hanya bila orphan.
- Old recipe yang masih dipakai report lain tetap ada.
- Slot target yang tidak memiliki tepat satu resep pada meal_time sumber menyebabkan rollback dan error data-integrity; tidak ada fallback insert atau pemilihan arbitrer.
- Error di tengah clone rollback seluruh operasi.
- Request concurrent tidak merusak slot.
- Recalculation hanya mengubah target.

### Regression/handler

- Invalid input 400; forbidden 403; missing resource 404; conflict sesuai kontrak.
- Sukses tetap memakai response terdokumentasi.
- GET report, shopping list, portions update tetap bekerja dengan snapshot IDs.
- Error internal tidak membocorkan query.

## 10. Audit data legacy

Audit awal:

```sql
SELECT recipe_id,
       COUNT(DISTINCT child_nutrition_report_id) AS report_count
FROM child_nutrition_recipes
GROUP BY recipe_id
HAVING COUNT(DISTINCT child_nutrition_report_id) > 1;
```

Perluas query dengan child dan tanggal untuk memahami kondisi data historis. Backfill tidak termasuk scope; lakukan hanya jika kemudian disetujui sebagai pekerjaan terpisah.

## 11. Acceptance criteria

- Reuse membuat recipe ID baru dan menyalin semua detail relevan.
- Report sumber/source tidak berubah.
- Clone/relink/cleanup/recalc atomik dan aman terhadap concurrency.
- Old recipe hanya dihapus bila tidak direferensikan.
- Slot ambigu ditangani deterministik.
- Tests integration/regression lulus dan dokumentasi API sesuai.

## 12. Keputusan yang perlu dikunci

1. Source wajib dari report bertanggal lebih lama daripada target (client sudah membatasi; backend tetap perlu memvalidasi).
2. Source wajib berasal dari report milik child yang sama dengan target.
3. Target wajib memiliki tepat satu resep pada meal_time source; ketiadaan/duplikasi adalah pelanggaran integritas, bukan kondisi normal.
4. Snapshot baru menetapkan `is_bookmarked = FALSE`; bookmark source tidak disalin.
5. Formula makro recipe/report dan apakah reuse memicu recalculation masih perlu diputuskan.
6. Source recipe yang valid tetapi bukan milik child target ditolak dengan HTTP 400, mengikuti kontrak Endpoint 30.

## 13. Referensi kode

- [Endpoint 30](file:///f:/Project/ProjectLomba/nusagizi_be/endpoint.md#L1236-L1264)
- [Reuse service](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/child_nutrition_service.go#L217-L249)
- [Repository transaction saat ini](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/child_nutrition_repository.go#L803-L861)
- [Reuse handler](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go#L452-L503)
- [Skema migration 000004](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L297-L415)

