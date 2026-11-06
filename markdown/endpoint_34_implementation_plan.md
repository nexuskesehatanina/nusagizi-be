# Implementation Plan — Endpoint 34: Tukar Prioritas Bahan Utama

> **Tujuan:** Menyesuaikan backend Go Endpoint 34 dengan kontrak baru AI Engine batch, memvalidasi seluruh hasil, dan menyimpan perubahan recipe target secara atomik.
> **Status:** Rencana saja; belum ada implementasi kode.
> **Sinkronisasi 28 Oktober 2026:** Dokumen ini menetapkan target integrasi, bukan klaim seluruh kode batch/identitas sudah diterapkan. Profil AI tidak mengirim nama anak; metadata tampilan tetap lokal. Perubahan kali ini hanya file Markdown.
> **Dokumen acuan:** [Endpoint 34](endpoint.md), [kontrak AI batch](markdown/new_generate_menu_mechanism/endpoint_AI%20Engine_implementation_plan.md).

## 1. Perubahan kontrak yang wajib diperhatikan

Endpoint Go tetap `PATCH /recipes/main-ingredients/priority` dengan body `{report_id, selections}` dan response kosong `200`. Yang berubah adalah cara Go meminta panduan ke AI:

- Go mengirim batch ke `POST /api/v1/menu/recalculate-recipe`.
- AI menerima `resep` berisi 1–5 item. Tiap item membawa `request_id`, sesi, profil anak, catatan dokter, tanggal sesi, slot, kode pengganti, dan gram.
- `anak.id` wajib berisi karakter selain spasi dan unik pada daftar profil generate; integrasi Go memakai UUID database. Profil generate/recalculate tidak menyertakan `nama`, tidak mencari UUID lewat nama, dan tidak memakai fallback nama. Dua profil dengan nama lokal sama tetap dibedakan ID.
- Catatan dokter diambil lewat ID anak pemilik report. Root generate memakai map `catatan_dokter[id]` dengan key sama persis dengan `anak[].id`, sedangkan item recalculate memakai **objek dokter atau `null`** langsung di luar profil anak. Nama dokter/bahan/resep dan nama tampilan anak lokal tetap dipertahankan sesuai domainnya.
- Output generate memakai `pertumbuhan.id`, warning diawali ID, dan error root `pertumbuhan` berkunci ID. Ini konteks perakitan profil; jangan mengharapkan `nama` dari AI untuk otorisasi atau korelasi.
- Kontrak generate selingan memakai `id=s1/s2`, bahan `slot=s1a-0/s1b-0/...`, dan pengganti `id=s1a-1/...`; cakupannya satu anak-hari/resep. Komponen simultan bukan alternatif satu sama lain. **Schema recalculate saat review hanya menerima `karbo`, `protein`, `protein_tambahan`, `sayur`, `lemak`**; identitas selingan baru tidak otomatis membuat slot tersebut didukung Endpoint 34. Jangan mengubahnya menjadi slot utama atau meneruskan tanpa kontrak AI yang sesuai.
- Hasil AI dipasangkan menggunakan `request_id`; tiap item menghasilkan `panduan_masak` atau `error`.
- AI dapat mengembalikan sukses dan galat domain dalam HTTP 200. Karena Endpoint 34 atomic, satu item error menggagalkan seluruh operasi Go; tidak ada persistensi.
- Jika selection lebih dari 5, Go membagi item menjadi batch berurutan maksimal 5. Ini mengurangi jumlah call dibanding satu call per selection, tetapi tetap dapat menghasilkan beberapa call upstream.
- **Dokumentasi yang harus diselaraskan:** pada [endpoint.md bagian alur lengkap](endpoint.md), ubah keterangan yang menyatakan AI dipanggil “untuk setiap pilihan” menjadi bahwa backend mengirim pilihan sebagai item batch maksimal 5 per call, mengorelasikan hasil dengan `request_id`, dan tetap membatalkan seluruh operasi jika satu item gagal. Tegaskan pula ini dependency internal; route UI tetap Endpoint 34.
- **Mapping guide yang harus diselaraskan:** pada [endpoint.md bagian data panduan](endpoint.md), dokumentasikan hanya field yang disimpan sesuai tabel bagian 3 di bawah. `guide.Catatan` tidak masuk ke `recipes.description`; tidak perlu migration untuk mapping yang disepakati. Perbarui pula status implementasi di akhir bagian agar tidak lagi mengklaim perlu migration untuk persistensi guide penuh.

## 2. Alur implementasi Go

1. **Validasi dan otorisasi.** Pertahankan validasi JWT, UUID, report, selection nonempty, slot, priority > 1, duplikat pasangan `recipe_id + slot`, serta akses user ke anak pemilik report.
2. **Ambil data DB berdasarkan target.** Query menggunakan `report_id + recipe_id` untuk memastikan recipe memang terhubung ke report dan membaca tanggal laporan, status konsumsi, meal_time, bahan/alternatif beserta unit dan gram, langkah/bumbu yang diperlukan untuk membangun bentuk `sesi` AI, profil/alergi anak, dan catatan dokter aktif. Client hanya mengirim pilihan; data AI dirakit dari DB.
3. **Bentuk item batch.** Satu item per selection, dengan `request_id` unik dan field AI: `sesi`, `anak`, `catatan_dokter`, `tanggal_sesi`, `slot`, `kode_pengganti`, `gram_mentah_pengganti`, `gram_matang_pengganti`. Simpan mapping `request_id -> selection/recipe_id`.
4. **Kirim batch.** AI endpoint menerima `{"resep":[...]}` dengan 1–5 item. Selection pada contoh Endpoint 34 (dua recipe berbeda) menjadi dua item dalam satu panggilan AI. Jika total selection melebihi 5, Go mengirim beberapa batch berurutan maksimal 5; satu error di batch mana pun menggagalkan seluruh operasi.
5. **DTO Go yang direncanakan.** Request: `RecalculateRecipesRequest{Resep []RecalculateRecipeItem}`; item: `RequestID`, `Sesi`, `Anak`, `CatatanDokter`, `TanggalSesi`, `Slot`, `KodePengganti`, `GramMentahPengganti`, `GramMatangPengganti`. Response: `RecalculateRecipesResponse{Hasil []RecalculateRecipeItemResult}`; hasil item: `RequestID`, `PanduanMasak *FoodEnginePanduanMasak`, `Error string`. Field JSON mengikuti snake_case kontrak AI.
6. **Tangani respons item.** AI dapat menjawab HTTP 200 dengan campuran `panduan_masak` dan `error`. Setiap hasil harus memiliki tepat satu bentuk; `request_id` harus cocok tepat satu kali dengan item request. ID hilang/asing/duplikat, JSON malformed, status upstream gagal, atau guide tidak valid dianggap kegagalan AI. Jika satu item memiliki `error`, batalkan seluruh Endpoint 34, jangan panggil repository, dan petakan ke `502` tanpa membocorkan detail internal.
7. **Validasi guide.** Sebelum persistensi, pastikan `tekstur`, `resep_nama`, `waktu_masak` tidak kosong; `langkah` berisi item nonkosong; `bumbu` berisi item dengan `nama` dan `satuan` nonkosong.
8. **Persistensi atomik.** Hanya setelah semua batch dan guide sukses, repository memeriksa ulang report, relasi, alternatif, konsumsi, menerapkan copy-on-write, priority, dan mapping guide dalam satu transaksi. Commit menghasilkan `200` body kosong; kegagalan rollback semua. Nama tampilan berasal dari metadata database; ID anak dan request tetap satu-satunya identitas korelasi AI.

Client menjamin satu `recipe_id` muncul paling banyak sekali dalam satu request. Selection beberapa resep berbeda tetap diproses dalam batch yang sama bila jumlahnya maksimal lima.

## 3. Mapping hasil AI ke schema yang ada

Tidak menyimpan seluruh objek AI dan tidak menambah migration untuk mapping ini.

| Field AI         | Penyimpanan                                            |
| ---------------- | ------------------------------------------------------ |
| `tekstur`        | `recipes.meal_texture`                                 |
| `resep_nama`     | `recipes.name`                                         |
| `waktu_masak`    | `recipes.cooking_time`                                 |
| `bumbu[].nama`   | `recipe_spices.name`                                   |
| `bumbu[].satuan` | `recipe_spices.unit`                                   |
| `langkah[]`      | `cooking_steps.instruction`, urut dengan `step_number` |

`usia_label`, `jenis_masakan`, `cara_masak`, `catatan`, dan `bumbu[].gram` tidak disimpan. Karena itu `guide.Catatan` **tidak** ditulis ke `recipes.description`; `description` tetap seperti sebelumnya. Makro recipe/report tidak diubah berdasarkan guide AI.

## 4. Copy-on-write report-specific

Selaraskan dengan snapshot Endpoint 30:

1. Lock report target dan validasi ulang seluruh selection di transaksi.
2. Kelompokkan selection menurut recipe ID; recipe shared di-clone paling banyak sekali per request.
3. Clone row `recipes` dengan ID baru beserta `main_ingredients` (termasuk kolom gram), `cooking_steps`, dan `recipe_spices`; jangan menyalin PK detail. Clone memakai `is_bookmarked=false`.
4. Relink hanya junction report target ke clone dan pastikan tepat satu row berubah. Junction report lain tidak disentuh.
5. Terapkan priority dan guide ke recipe ID target/clone saja.
6. Hapus recipe lama hanya bila tidak lagi direferensikan junction mana pun; cascade membersihkan detail orphan.
7. Semua perubahan selection satu transaksi. Kegagalan apa pun rollback clone, relink, priority, bumbu, dan langkah.

## 5. File yang direncanakan

- `internal/services/menu_service.go`: membentuk batch, memecah 1–5, memanggil AI, memvalidasi korelasi dan guide.
- `internal/models/menu/menu_dto.go`: DTO request/response batch dan item result `request_id` + guide/error.
- `internal/repository/child_nutrition_repository.go`: mengambil data tepercaya dan persist atomik dengan copy-on-write.
- `internal/services/child_nutrition_service.go`: urutan otorisasi → persiapan/AI → repository; tidak persist bila ada error.
- `internal/handlers/child_nutrition_handler.go`: kontrak 200 kosong dan error mapping aman.
- `endpoint.md`: selaraskan narasi pemanggilan AI menjadi batch maksimal 5 item, korelasi hasil, mapping guide yang benar, dan status implementasinya.
- Tidak ada migration baru untuk mapping guide yang disepakati.

## 6. Status error yang dituju

- `400`: request/selection invalid, termasuk duplicate `recipe_id + slot` sebagaimana kontrak endpoint.
- `401`: tidak terautentikasi.
- `403`: tidak punya akses ke anak pemilik report.
- `404`: report, recipe pada report, atau alternatif tidak ditemukan.
- `409`: recipe sudah dikonsumsi atau perubahan tidak aman diisolasi.
- `502`: AI tidak tersedia, domain error, malformed response/ID mismatch, atau guide tidak lengkap.
- `500`: kegagalan DB/internal lain.

## 7. Test plan

1. Satu selection menghasilkan batch satu item dengan korelasi request_id benar.
2. Lima selection satu call; enam selection menjadi batch 5+1 (jika batas total mengizinkan).
3. Satu item domain error menggagalkan keseluruhan request dan repository tidak dipanggil.
4. ID hasil hilang/asing/duplikat atau JSON malformed ditolak.
5. Guide wajib kosong, bumbu invalid, atau langkah kosong tidak dipersist.
6. Batch kedua gagal: tidak ada persistensi meski batch pertama sukses.
7. Repository rollback saat selection gagal dan report lain tidak berubah.
8. Recipe shared hanya di-clone sekali dan junction target saja berubah.
9. Uji konsumsi, alternatif/gram hilang, authorization, dan response handler.
10. `go test ./...`; ukur jumlah upstream calls serta latency realistis.

## 8. Prasyarat sebelum coding

- Rakit sesi AI dengan query ke DB berdasarkan `report_id + recipe_id`; pastikan recipe terhubung pada report dan ambil data bahan, gram, makro, serta informasi resep dari schema yang ada.
- Tidak diperlukan kolom/field sesi khusus atau data sesi dari client; bentuk payload AI dari record database yang relevan.
- Client menjamin recipe ID unik dalam satu request; pilihan beberapa recipe berbeda dikirim sebagai item berbeda dalam batch maksimal 5.
- Tetapkan batas total selection Go sesuai kebutuhan operasional; bila lebih dari 5, chunk menjadi batch serial.
- Pastikan kontrak AI batch sudah diterapkan/deploy sebelum Go mengirim `{"resep":[...]}`.
- Pastikan data per bahan dan gram benar-benar tersedia dari jalur generate. Kolom gram `000010` sudah ada, tetapi insert generate saat review belum menulisnya dan builder recalculate belum dapat merakit sesi lengkap secara benar. Mapping guide tanpa migration tidak berarti seluruh prasyarat data sudah selesai.
- Simpan identitas komponen/alternatif selingan sesuai generate untuk API baca; dukungan mutasi selingan tetap memerlukan kontrak AI tersendiri karena enum recalculate sekarang hanya slot utama. Jangan mengarang konversi slot atau gram nol.

## 9. Cakupan perilaku Endpoint 34 yang direncanakan

Rancangan ini mencakup kontrak pada [Endpoint 34](endpoint.md): method/path dan body tetap, JWT/otorisasi, validasi seluruh selection, pembatasan satu `recipe_id` per request sesuai jaminan client, pemeriksaan relasi report dan alternatif, larangan mengubah resep yang telah dikonsumsi, perakitan data AI tepercaya dari DB, pemanggilan AI batch dan penanganan error, persistensi atomic/copy-on-write, response kosong `200`, serta mapping status error.

Bagian [Endpoint 34](endpoint.md#34-tukar-prioritas-main_ingredients) diselaraskan pada pembaruan dokumentasi ini: AI batch maksimal lima item, identitas anak berbasis ID, perbedaan objek dokter generate/recalculate, batas slot selingan, mapping guide, dan status target implementasi. Penyelarasan dokumen tidak mengubah kode backend atau membuktikan seluruh alur telah berjalan.
ui oleh Endpoint 34.
