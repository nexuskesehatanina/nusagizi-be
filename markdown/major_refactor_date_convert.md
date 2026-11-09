# NusaGizi — Panduan Refaktor: Validasi & Sinkronisasi Tanggal Kalender (Tanpa Perubahan Skema Database)

Dokumen ini adalah panduan teknis implementasi untuk memastikan **seluruh kolom bertipe `DATE` (tanggal kalender) di database terisi dengan tanggal lokal pengguna yang 100% valid**, tanpa melakukan _overengineering_ (tanpa menambah kolom baru dan tanpa migrasi skema database).

---

## 1. Prinsip Utama: Zero-Overengineering

1. **Skema Database Tetap (No Migration)**:
   Seluruh kebutuhan penanggalan bisnis di NusaGizi **sudah memiliki kolom `DATE` masing-masing** di database (`birth_date`, `measured_at`, `report_date`, `start_date`, `end_date`, `last_streak_date`, dll). Kita **tidak perlu menambah kolom baru**.
2. **Client Sebagai Sumber Tanggal Kalender (Local Context Owner)**:
   Backend berjalan di lingkungan server yang timezone-nya UTC. Karena hanya perangkat pengguna (Flutter) yang mengetahui tanggal lokal sebenarnya (WIB, WITA, WIT), **Flutter yang bertanggung jawab mengirimkan string tanggal kalender secara eksplisit** ke endpoint terkait.
3. **Pemisahan Perlakuan: `DATE` vs `TIMESTAMPTZ`**:
    - Kolom bertipe **`DATE`**: Nilainya murni tanggal kalender (`DD-MM-YYYY` / `YYYY-MM-DD`). Disimpan apa adanya tanpa jam dan tanpa konversi timezone.
    - Kolom bertipe **`TIMESTAMPTZ` (`created_at`)**: Tetap bertindak sebagai audit log teknis dalam UTC. Jika Flutter ingin menampilkan jam/tanggal pembuatannya ke layar, Flutter mem-parsing via `DateTime.parse(isoString).toLocal()`.

---

## 2. Pemetaan Seluruh Kolom Bertipe `DATE` di Database

Berikut adalah inventarisasi lengkap semua kolom bertipe `DATE` di database, status validitas datanya saat ini, dan perbaikan pengisiannya:

| No  | Nama Tabel                  | Nama Kolom (`DATE`)       | Fungsi Bisnis                                           | Kondisi Pengisian Saat Ini                                                                                                                                      | Solusi Pengisian Tanggal yang Valid                                                                                                                               |
| :-- | :-------------------------- | :------------------------ | :------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | `children`                  | `birth_date`              | Tanggal lahir anak                                      | **Sudah Valid** ✅<br>Client mengirim `"birth_date": "22-07-2024"`.                                                                                             | Tidak perlu diubah. Tetap pertahankan kontrak saat ini.                                                                                                           |
| 2   | `children`                  | `last_streak_date`        | Tanggal kalender terakhir kali anak dapat streak foto   | **Bermasalah** ❌<br>Backend menghitung `time.Now().UTC()`. Di jam 00:00–06:59 WIB, streak dianggap hari kemarin di UTC.                                        | **Kirim Tanggal dari Client:**<br>Saat upload foto, client mengirim tanggal lokal HP. Backend meng-update `last_streak_date` menggunakan tanggal tersebut.        |
| 3   | `child_growth_reports`      | `measured_at`             | Tanggal anak ditimbang (berat, tinggi, lingkar kepala)  | **Bermasalah di Endpoint 7** ❌<br>Saat Create Child, client tidak kirim tanggal, backend mengisi `measuredAt := time.Now()`.<br>_(Di Endpoint 16 sudah valid)_ | **Kirim Tanggal dari Client:**<br>Tambahkan field `"measured_at": "08-11-2026"` pada request body `POST /children`. Backend menyimpan tanggal input tersebut.     |
| 4   | `child_development_reports` | `next_check_date`         | Estimasi jadwal skrining KPSP berikutnya                | **Sudah Valid** ✅<br>Dihitung dari umur kalender target skrining.                                                                                              | Tidak perlu diubah.                                                                                                                                               |
| 5   | `child_nutrition_reports`   | `report_date`             | Tanggal kalender menu makanan anak (1 hari per laporan) | **Bermasalah saat Generate Menu** ❌<br>Hari ke-1 menu di-generate mulai dari `time.Now().UTC()`. Menu mundur 1 hari jika dibuat dini hari.                     | **Kirim Tanggal dari Client:**<br>Saat `POST /menu/generate/from-child`, client mengirim `"start_date": "08-11-2026"`. 7 hari menu dimulai dari tanggal tersebut. |
| 6   | `child_menu_statuses`       | `menu_date`               | Tanggal status menu (`menu_created` / blocked)          | **Tergantung `report_date`** ⚠️<br>Mengikuti tanggal menu AI.                                                                                                   | Otomatis valid mengikuti perbaikan `start_date` pada poin 5.                                                                                                      |
| 7   | `medical_notes`             | `start_date`              | Tanggal awal berlakunya catatan dokter                  | **Sudah Valid** ✅<br>Client mengirim `"start_date": "08-11-2026"`.                                                                                             | Tidak perlu diubah.                                                                                                                                               |
| 8   | `medical_notes`             | `end_date`                | Tanggal akhir berlakunya catatan dokter                 | **Sudah Valid** ✅<br>Client mengirim `"end_date": "15-11-2026"`.                                                                                               | Tidak perlu diubah.                                                                                                                                               |
| 9   | `medical_notes`             | `evaluation_date`         | Tanggal target evaluasi klinis                          | **Sudah Valid** ✅<br>Client mengirim `"evaluation_date": "15-11-2026"`.                                                                                        | Tidak perlu diubah.                                                                                                                                               |
| 10  | `mother_profiles`           | `last_menu_generate_date` | Tanggal kalender terakhir kali ibu generate menu        | **Bermasalah** ❌<br>Diisi dengan tanggal server UTC.                                                                                                           | Diisi dengan tanggal kalender `start_date` yang dikirim oleh client saat generate menu.                                                                           |

---

## 3. Rincian Endpoint yang Diperbaiki Pengisian Tanggalnya

Hanya ada **4 endpoint** yang perlu diperbaiki kontrak pengisian tanggalnya:

---

### 3.1 Endpoint 7: `POST /children` (Tambah Profil Anak)

- **Tujuan**: Memastikan tanggal timbang awal anak di `child_growth_reports.measured_at` akurat sesuai hari lokal saat anak didaftarkan.
- **Perubahan Request Body**:
  Tambahkan field wajib `measured_at` (dikirim tanggal lokal dari HP Flutter):
    ```json
    {
        "full_name": "Ibor",
        "gender": "male",
        "birth_date": "22-07-2024",
        "photo_url": "profiles/photo1.jpg",
        "notes": "Anak sehat dan aktif",
        "weight_kg": 11.5,
        "height_cm": 86.0,
        "head_circumference_cm": 46.5,
        "measured_at": "08-11-2026"
    }
    ```
- **Perubahan di Backend (`child_repository.go`)**:

    ```go
    // SEBELUM (Salah: menebak jam server UTC)
    measuredAt := time.Now()

    // SESUDAH (Benar: ambil tanggal kalender langsung dari client, tanpa fallback jam server)
    measuredAt, err := time.Parse(models.DateLayout, input.MeasuredAt)
    if err != nil {
        return uuid.Nil, fmt.Errorf("invalid measured_at: %w", err)
    }
    ```

---

### 3.2 Endpoint 47 & 48: `POST /children/{child_id}/photos` (Upload Foto & Hitung Streak)

- **Tujuan**: Memastikan streak harian (`children.last_streak_date`) dan grouping foto dihitung berdasarkan hari kalender lokal pengguna.
- **Perubahan Request Body**:
  Tambahkan field `photo_date` (format `DD-MM-YYYY` dari HP Flutter):
    ```json
    {
        "photo_url": "photos/meal_20261108.jpg",
        "caption": "Makan siang lahap",
        "visibility": "all",
        "is_review_required": false,
        "photo_date": "08-11-2026"
    }
    ```
- **Perubahan di Backend (`photos_contacts_repository.go`)**:
  Hitung streak murni membandingkan dua tanggal kalender (`DATE` vs `DATE`):

    ```go
    // Parse photo_date dari client
    currentDate, _ := time.Parse("02-01-2006", input.PhotoDate)

    // Hitung selisih hari dengan last_streak_date (keduanya di-truncate ke 24 jam)
    if lastStreakDate == nil {
        newStreak = 1
        lastStreakDate = &currentDate
    } else {
        diff := currentDate.Sub(*lastStreakDate).Hours() / 24
        if diff == 1 {
            newStreak = currentStreak + 1
            lastStreakDate = &currentDate
        } else if diff > 1 {
            newStreak = 1 // Streak putus
            lastStreakDate = &currentDate
        }
        // Jika diff == 0: sudah upload di hari yang sama, streak tetap
    }
    ```

---

### 3.3 Endpoint 39: `POST /menu/generate/from-child` (Generate Menu Mingguan)

- **Tujuan**: Memastikan hari ke-1 menu 7 hari dimulai tepat pada hari kalender ibu di HP (`report_date`).
- **Perubahan Request Body**:
  Kirimkan tanggal mulai yang diinginkan:
    ```json
    {
        "start_date": "08-11-2026"
    }
    ```
- **Perubahan di Backend (`menu_service.go`)**:
  Gunakan `start_date` dari input client untuk menentukan tanggal menu hari ke-1 (`H+0`) sampai hari ke-7 (`H+6`), bukan menggunakan `time.Now().UTC()`.

---

### 3.4 Endpoint 56 & 57: `GET /mother-profiles/medical-notes` (Filter Bulan Catatan Dokter)

- **Tujuan**: Memperbaiki filter query pencarian catatan dokter agar memeriksa kolom kalender bisnis yang sudah ada, bukan kolom audit `created_at`.
- **Perubahan Query SQL di Backend (`medical_repository.go`)**:

    ```sql
    -- SEBELUM (Salah: memfilter created_at UTC)
    AND EXTRACT(MONTH FROM m.created_at) = $1

    -- SESUDAH (Benar: memfilter start_date yang bertipe DATE)
    AND EXTRACT(MONTH FROM m.start_date) = $1
    AND EXTRACT(YEAR FROM m.start_date) = $2
    ```

---

## 4. Perbaikan di Sisi Flutter Client (Khusus Kolom Audit `created_at`)

Untuk data yang memang tidak memiliki kolom tanggal kalender (seperti tes KPSP di `child_development_reports` dan foto di `child_photos`), tanggalnya sudah tersimpan sempurna di kolom `created_at` dalam format ISO UTC.

**Satu-satunya bug di Flutter adalah cara membaca string tersebut:**

```dart
// ❌ KODE LAMA DI FLUTTER (date_formatter.dart) - MEMOTONG STRING MENTAH:
static String formatIndonesian(String isoString) {
  final parts = isoString.split('T').first.split('-'); // Hasil: "2026-11-07" (Mundur 1 hari!)
  ...
}

// ✅ KODE BARU DI FLUTTER - PARSE KE WAKTU LOKAL HP:
static String formatIndonesian(String isoString) {
  try {
    final localDateTime = DateTime.parse(isoString).toLocal(); // Otomatis jadi 2026-11-08 jam 02:00 WIB!
    final day = localDateTime.day;
    final month = monthAbbreviation(localDateTime.month);
    return '$day $month ${localDateTime.year}';
  } catch (_) {
    return isoString;
  }
}
```

Dengan 1 baris perbaikan di Flutter di atas (`DateTime.parse(isoString).toLocal()`):

- Tampilan riwayat tes KPSP langsung tepat **8 November**.
- Tampilan tanggal foto di feed sosial langsung tepat **8 November**.
- **Tidak perlu ada perubahan tabel database apapun.**

---

## 5. Ringkasan Tindakan (Action Checklist)

- [ ] **Backend - `child_repository.go`**: Terima `measured_at` pada `POST /children`.
- [ ] **Backend - `photos_contacts_repository.go`**: Terima `photo_date` pada `POST .../photos` dan gunakan untuk kalkulasi `last_streak_date`.
- [ ] **Backend - `menu_service.go`**: Terima `start_date` pada `POST /menu/generate/from-child`.
- [ ] **Backend - `medical_repository.go`**: Arahkan filter SQL `EXTRACT(MONTH ...)` ke kolom `start_date`.
- [ ] **Flutter - `date_formatter.dart`**: Ganti `split('T')` dengan `DateTime.parse(iso).toLocal()`.
- [ ] **Flutter - Request DTOs**: Sisipkan tanggal lokal perangkat (`DateFormat('dd-MM-yyyy').format(DateTime.now())`) pada request `POST /children`, `POST .../photos`, dan `POST /menu/generate/from-child`.
