# Implementation Plan — Cron Job Trigger Meal Alarm (Mother)

Status: Rencana implementasi; belum ada perubahan kode aplikasi atau pengujian runtime.

---

## 1. Tujuan

Mengimplementasikan pengingat alarm makan berkala berbasis cron job di server backend Go untuk seluruh pengguna ibu (`mother_profiles`) yang mengaktifkan alarm makan pada tabel [`mother_meal_alarms`](file:///f:/Project/ProjectLomba/nusagizi_be/markdown/notification/migration_alarm.md#L55-L64).

Alur kerja:

```text
Cron Job Scheduler (WIB)
   → Backend mengevaluasi PostgreSQL (mother_meal_alarms WHERE is_active = true)
   → Simpan in-app notification ke tabel `notifications`
   → Kirim Push Notification via OneSignal
   → Pengguna (Ibu) menerima notifikasi sesuai jadwal sesi makan
   → Tap notifikasi membuka halaman terkait di Flutter
```

---

## 2. Temuan Kode dan Basis Data Saat Ini

1. **Tabel Master Template & Preferensi Alarm** (dari migrasi [`000008_create_meal_alarm_tables.up.sql`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000008_create_meal_alarm_tables.up.sql)):
    - `meal_reminder_templates`: Berisi 5 jadwal sesi makan default (Sarapan 07:00, Selingan Siang 10:00, Makan Siang 12:00, Selingan Sore 15:00, Makan Malam 18:00).
    - `mother_meal_alarms`: Menyimpan relasi `mother_id` (FK `mother_profiles`), `template_id` (FK `meal_reminder_templates`), dan flag `is_active` (boolean).
    - Trigger otomatis `trg_seed_mother_meal_alarms` sudah otomatis membuat 5 baris alarm (`is_active = false`) setiap kali profil ibu baru dibuat.
2. **Tipe Enum Database**:
    - Tipe enum `notification_type` pada database PostgreSQL **sudah memiliki nilai `'meal_reminder'`** sejak migrasi awal. Tidak diperlukan migrasi skema database baru untuk enum notifikasi ini.
3. **Repository dan Service**:
    - [`internal/repository/alarm_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/alarm_repository.go) saat ini menangani endpoint API user (`GetAlarmsByMotherID`, `ToggleAlarm`). Belum memiliki fungsi query untuk mencari penerima aktif per sesi cron.
    - [`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go) sudah memiliki pola pengiriman notifikasi berbasis OneSignal dan penyimpanan ke inbox `notifications`.
4. **Scheduler**:
    - [`internal/scheduler/scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go) berjalan dalam zona waktu `Asia/Jakarta` (WIB) dengan robfig/cron/v3.

---

## 3. Jadwal dan Pemetaan Alarm

Berdasarkan template master di database, terdapat 5 jadwal cron harian (WIB):

| No  | Meal Time Key     | Nama Sesi      | Jadwal WIB (`start_hour:start_min`) | Spec Cron Robfig |
| :-- | :---------------- | :------------- | :---------------------------------- | :--------------- |
| 1   | `breakfast`       | Sarapan        | 07:00 WIB                           | `0 7 * * *`      |
| 2   | `morning_snack`   | Selingan Siang | 10:00 WIB                           | `0 10 * * *`     |
| 3   | `lunch`           | Makan Siang    | 12:00 WIB                           | `0 12 * * *`     |
| 4   | `afternoon_snack` | Selingan Sore  | 15:00 WIB                           | `0 15 * * *`     |
| 5   | `dinner`          | Makan Malam    | 18:00 WIB                           | `0 18 * * *`     |

---

## 4. Usulan Kontrak & Arsitektur Implementasi

1. **Karakteristik Pengingat: Alarm Pengingat Murni (Pure Alarm)**:
    - Alarm makan ini bekerja seperti alarm pengingat jam makan harian: selama `mother_meal_alarms.is_active = TRUE`, backend akan mengirimkan notifikasi pada jam yang telah ditentukan tanpa memeriksa apakah anak sudah makan atau belum.
2. **Audience**:
    - Notifikasi dikirimkan kepada akun pengguna ibu (`users.id` yang terhubung via `mother_profiles.user_id`).
3. **Penyimpanan Inbox & Push**:
    - Setiap kali notifikasi dikirimkan:
        1. Disimpan ke tabel database `notifications` dengan `notification_type = 'meal_reminder'`.
        2. Dikirim push via OneSignal dengan `Type: 'meal_reminder'`.
4. **Eksekusi Tunggal dan Modular**:
    - Service menyediakan satu fungsi terpadu `RemindMealAlarm(ctx, mealTimeKey string) error`.
    - Scheduler mendaftarkan 5 job terpisah sesuai jam masing-masing yang memanggil `RemindMealAlarm` dengan parameter yang sesuai.

---

## 5. Tahap Implementasi

### A. Repository Layer

Target: [`internal/repository/alarm_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/alarm_repository.go) (atau ditambahkan di [`notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go)):

- Buat fungsi query, misalnya `GetActiveMothersByMealTime(ctx context.Context, mealTime string) ([]string, error)`.
- Query menghubungkan `users`, `mother_profiles`, `mother_meal_alarms`, dan `meal_reminder_templates`:
    ```sql
    SELECT DISTINCT u.id::text
    FROM users u
    JOIN mother_profiles mp ON mp.user_id = u.id
    JOIN mother_meal_alarms mma ON mma.mother_id = mp.id
    JOIN meal_reminder_templates mrt ON mrt.id = mma.template_id
    WHERE mrt.meal_time = $1::meal_time_type
      AND mma.is_active = TRUE;
    ```

### B. Service Layer

Target: [`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go):

- Tambahkan method `RemindMealAlarm(ctx context.Context, mealTime string) error`.
- Logika method:
    1. Ambil daftar user ID ibu yang alarm-nya aktif untuk sesi `mealTime`.
    2. Tentukan Judul dan Pesan sesuai sesi makan.
    3. Loop atau batch:
        - Insert record ke tabel `notifications` (`notification_type = 'meal_reminder'`).
        - Dispatch push notification OneSignal dengan payload routing Flutter.

### C. Scheduler Layer

Target: [`internal/scheduler/scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go):

- Daftarkan 5 entry cron job baru dengan timezone `Asia/Jakarta`:
    - `0 7 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "breakfast")`
    - `0 10 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "morning_snack")`
    - `0 12 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "lunch")`
    - `0 15 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "afternoon_snack")`
    - `0 18 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "dinner")`

### D. Payload Notifikasi & Deep Linking Flutter

Format payload OneSignal:

```json
{
    "type": "meal_reminder",
    "extra": {
        "page": "nutrition_page",
        "meal_time": "breakfast"
    }
}
```

> Halaman tujuan saat notifikasi di-tap adalah `nutrition_page.dart`.

---

## 6. Skenario Pengujian

| Area               | Skenario                             | Hasil yang Diharapkan                                                                 |
| :----------------- | :----------------------------------- | :------------------------------------------------------------------------------------ |
| **Eligibility**    | Ibu dengan alarm `is_active = false` | Tidak menerima push & tidak ada record inbox                                          |
| **Eligibility**    | Ibu dengan alarm `is_active = true`  | Menerima push & record inbox tersimpan                                                |
| **Pemisahan Sesi** | Cron pukul 07:00 (Sarapan) berjalan  | Hanya ibu yang mengaktifkan Sarapan yang menerima; alarm Makan Siang tidak terpicu    |
| **Inbox**          | Record di tabel `notifications`      | Berisi judul yang tepat, pesan yang sesuai, dan enum `meal_reminder`                  |
| **OneSignal**      | Pengiriman push                      | Mengirim ke external ID user yang tepat dengan extra payload `page: "nutrition_page"` |
| **Scheduler**      | Running di zona waktu WIB            | Menembak tepat pada menit 0 di jam 7, 10, 12, 15, dan 18 WIB                          |

---

## 7. Observability

- Log info saat cron mulai berjalan, jumlah ibu yang aktif ditemukan, jumlah notifikasi tersimpan, dan hasil dispatch OneSignal.
- Log error jika query database atau insert inbox gagal untuk user tertentu tanpa menghentikan user lainnya.

---

## 8. Keputusan & Konfirmasi Produk (Final)

Seluruh 6 poin perencanaan telah disepakati dan difinalisasi:

1. ✅ **Sifat Notifikasi — Keputusan: Alarm Murni (Pure Alarm).**
    - Notifikasi berfungsi sebagai pengingat jam makan harian murni. Selama `mother_meal_alarms.is_active = TRUE`, backend pasti mengirimkan notifikasi pada jam sesi terkait tanpa memeriksa apakah anak sudah makan atau sudah upload foto.

2. ✅ **Format Teks Notifikasi — Keputusan: Teks Hangat Umum untuk Ibu.**
    - Teks notifikasi ditujukan langsung kepada Bunda secara umum (misal: _"Yuk Bunda, siapkan sarapan lezat dan bernutrisi untuk si kecil pagi ini."_) tanpa perlu melakukan query nama anak, sesuai dengan sifat alarm makan yang melekat pada profil ibu di tingkat keluarga.

3. ✅ **Audience — Keputusan: Ibu saja untuk saat ini.**
    - Push notification dan in-app notification dikirimkan khusus ke akun ibu pembuat profil (`mother_profiles.user_id`). Caregiver belum disertakan pada tahap ini.

4. ✅ **Halaman Tujuan di Flutter (Routing/Deep Link) — Keputusan: `nutrition_page.dart`.**
    - Banner push notification mengirimkan extra payload `{"page": "nutrition_page", "meal_time": "<sesi_makan>"}` untuk langsung mengarahkan pengguna ke halaman gizi/nutrisi di aplikasi Flutter.

5. ✅ **Konsep Penjadwalan di Scheduler — Keputusan: 5 Entri Cron Terpisah di `Asia/Jakarta`.**
    - Didaftarkan 5 cron terpisah pada [`scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go):
        - `0 7 * * *` (Sarapan)
        - `0 10 * * *` (Selingan Siang)
        - `0 12 * * *` (Makan Siang)
        - `0 15 * * *` (Selingan Sore)
        - `0 18 * * *` (Makan Malam)
    - Seluruh job memanggil method sentral `s.notifSvc.RemindMealAlarm(ctx, mealTime)`.

6. ✅ **Teks Notifikasi Default — Final:**

    | Sesi Makan         | `meal_time` Key   | Jam WIB | Judul Notifikasi         | Pesan Notifikasi                                                           |
    | :----------------- | :---------------- | :------ | :----------------------- | :------------------------------------------------------------------------- |
    | **Sarapan**        | `breakfast`       | 07:00   | 🍳 Waktunya Sarapan!     | "Yuk Bunda, siapkan sarapan lezat dan bernutrisi untuk si kecil pagi ini." |
    | **Selingan Siang** | `morning_snack`   | 10:00   | 🍎 Waktunya Snack Pagi!  | "Saatnya camilan sehat untuk menjaga energi si kecil tetap aktif."         |
    | **Makan Siang**    | `lunch`           | 12:00   | 🍲 Waktunya Makan Siang! | "Waktunya makan siang bergizi untuk dukung tumbuh kembang si kecil."       |
    | **Selingan Sore**  | `afternoon_snack` | 15:00   | 🍌 Waktunya Snack Sore!  | "Yuk berikan selingan sore bernutrisi sebelum waktu makan malam tiba."     |
    | **Makan Malam**    | `dinner`          | 18:00   | 🌙 Waktunya Makan Malam! | "Lengkapi kebutuhan nutrisi si kecil hari ini dengan makan malam sehat."   |

---

## 9. Urutan Eksekusi Implementasi

1. ✅ Dokumen perencanaan dan konfirmasi bisnis final (`cron_job_trigger_mother_2.md`).
2. Tambahkan method query `GetActiveMotherUserIDsByMealTime` pada [`alarm_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/alarm_repository.go).
3. Tambahkan method `RemindMealAlarm(ctx context.Context, mealTime string) error` pada [`notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go).
4. Daftarkan 5 jadwal cron pada [`scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go).
5. Jalankan `go test ./...` dan pengujian validasi compile.
