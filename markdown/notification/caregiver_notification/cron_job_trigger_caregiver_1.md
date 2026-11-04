# Implementation Plan — Reminder Cron `remind_no_photo` untuk Caregiver

Status: Selesai Diimplementasikan (Verified & Tested).

## 1. Tujuan

Memperluas cron job `remind_no_photo` yang sudah berjalan untuk Ibu agar **juga mengirimkan notifikasi ke Pengasuh (Caregiver)** yang memiliki hubungan asuh aktif dengan anak yang belum memiliki foto makan hari ini.

Mekanisme identik dengan yang sudah diimplementasikan pada sisi Ibu di [`cron_job_trigger_mother_1.md`](file:///f:/Project/ProjectLomba/nusagizi_be/markdown/notification/mother_notification/cron_job_trigger_mother_1.md):

Cron → Go mengevaluasi PostgreSQL → OneSignal → Flutter → Caregiver mengunggah foto → PostgreSQL berubah → evaluasi berikutnya tidak mengingatkan aksi yang selesai.

| Job               | Jadwal Asia/Jakarta | Eligibility (Caregiver)                                         |
| ----------------- | ------------------- | --------------------------------------------------------------- |
| `remind_no_photo` | `0 20 * * *`        | Caregiver aktif yang anak asuhnya belum ada foto makan hari ini |

Tidak ada cron baru yang didaftarkan. Implementasi adalah perluasan `RemindNoPhoto` yang sudah ada di [`notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go).

## 2. Temuan kode saat ini

- [`scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go) sudah mendaftarkan `remind_no_photo` (`0 20 * * *`) dengan timezone Jakarta dan dipanggil via `notifSvc.RemindNoPhoto(ctx)`. **Tidak perlu diubah.**
- [`notification_service.go#L50-L93`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go#L50-L93) method `RemindNoPhoto` sudah berjalan untuk Ibu — query `UsersWithoutPhotoToday`, loop, simpan inbox, kirim push. Caregiver belum disertakan di sini.
- [`notification_repository.go#L88-L120`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go#L88-L120) method `UsersWithoutPhotoToday` hanya mengambil Ibu via `mother_profiles`. Query untuk Caregiver belum ada.
- [`migrations/000004_create_core_domain_tables.up.sql#L466-L476`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L466-L476): tabel `caregiver_engagements` sudah tersedia, dengan kolom `deleted_at` sebagai penanda soft-delete relasi asuh. Caregiver aktif = `deleted_at IS NULL`.
- Enum `photo_activity` pada tabel `notifications` sudah tersedia sejak [`migrations/000011_add_reminder_notification_types.up.sql`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000011_add_reminder_notification_types.up.sql). **Tidak perlu migrasi baru.**

**Implikasi:** pekerjaan adalah menambah satu query repository baru dan memperluas `RemindNoPhoto` di service. Scheduler dan skema database tidak berubah.

Catatan dan keputusan untuk tahap awal development:

1. **Arti "sudah upload foto" identik dengan sisi Ibu.** Seluruh record di `child_photos` milik anak dianggap sah sebagai bukti foto hari ini, tidak peduli siapa yang mengunggah (Ibu atau Caregiver itu sendiri) dan tidak peduli nilai `is_review_required`. Jika anak sudah punya foto dari manapun, Caregiver tidak akan diingatkan.

2. **Evaluasi per anak, bukan per Caregiver.** Jika seorang Caregiver mengasuh Budi dan Siti, dan hanya Budi yang belum difoto, Caregiver menerima satu reminder khusus untuk Budi. Jika keduanya belum difoto, Caregiver menerima dua reminder terpisah. Reminder untuk anak yang berbeda bukan duplikasi.

3. **Caregiver aktif didefinisikan oleh `caregiver_engagements.deleted_at IS NULL`.** Mantan Caregiver (relasi sudah dicabut/dihapus oleh Ibu) tidak menerima reminder.

4. **Batasi kompleksitas pengiriman sesuai deployment saat ini.** Tidak ada ledger/outbox, tidak ada tracking delivery, tidak ada koordinasi multi-replica. Sama seperti keputusan pada sisi Ibu.

5. **Catch-up jadwal terlewat ditunda.** Sama seperti keputusan pada sisi Ibu — jika container mati saat jadwal, reminder dilewati dan berjalan pada hari berikutnya.

## 3. Kontrak

- Cron `remind_no_photo` (20:00 WIB) dievaluasi per pasangan `(caregiver_user_id, child_id)` untuk setiap Caregiver aktif.
- Closed-loop: foto dari siapapun (Ibu atau Caregiver) hari ini menutup loop untuk anak tersebut.
- Periode dedupe: hari WIB berjalan (00:00–23:59 WIB) — sama dengan sisi Ibu.
- Push OneSignal + record `notifications` inbox untuk setiap notifikasi yang terkirim.
- Teks notifikasi menyertakan nama anak; `child_id` disertakan di payload extra untuk deep link.

**Teks notifikasi:**

| Field  | Nilai                                                                                     |
| :----- | :---------------------------------------------------------------------------------------- |
| Judul  | `📸 Foto Makan Belum Ada!`                                                                |
| Pesan  | `"[Nama Anak] belum punya foto makan hari ini. Yuk bantu abadikan menunya!"`              |
| `type` | `photo_activity`                                                                          |
| `page` | `social_caregiver_page` (mengarahkan ke `CaregiverCameraPage` dengan parameter `childId`) |

**Payload OneSignal:**

```json
{
    "type": "photo_activity",
    "extra": {
        "page": "social_caregiver_page",
        "child_id": "<uuid-anak>"
    }
}
```

## 4. Tahap implementasi

### A. Repository

Target: [`notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go)

- [x] Tambahkan method `CaregiversWithoutPhotoToday(ctx, startWIB, endWIB time.Time) ([]notification.ReminderCandidate, error)`.
- [x] Query mengambil `(caregiver_user_id, child_id, child_name)` untuk setiap pasangan Caregiver–Anak aktif yang anaknya belum memiliki foto hari ini:
    ```sql
    SELECT DISTINCT
        u.id::text  AS user_id,
        c.id::text  AS child_id,
        c.full_name AS child_name
    FROM caregiver_engagements ce
    JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
    JOIN users u ON u.id = cp.user_id
    JOIN children c ON c.id = ce.child_id AND c.deleted_at IS NULL
    WHERE ce.deleted_at IS NULL
      AND NOT EXISTS (
          SELECT 1 FROM child_photos p
          WHERE p.child_id = c.id
            AND p.created_at >= $1
            AND p.created_at <  $2
      )
    ORDER BY u.id, c.id
    ```
- [x] Parameter `$1` dan `$2` adalah batas UTC dari hari WIB berjalan — sama dengan yang dihitung di `RemindNoPhoto` untuk sisi Ibu (`startOfDayWIB.UTC()` dan `endOfDayWIB.UTC()`).
- [x] Return type `[]notification.ReminderCandidate` — **struct yang sama** yang dipakai sisi Ibu, tidak perlu struct baru.

### B. Service

Target: [`notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go)

- [x] Di dalam `RemindNoPhoto`, setelah blok pengiriman ke Ibu selesai, tambahkan blok untuk Caregiver:
    1. Panggil `s.repo.CaregiversWithoutPhotoToday(ctx, startOfDayWIB.UTC(), endOfDayWIB.UTC())`.
    2. Loop hasil — untuk setiap kandidat:
        - Simpan inbox: `s.repo.CreateNotification(ctx, c.UserID, title, body, "photo_activity")`.
        - Kirim push: `s.send(ctx, []string{c.UserID}, models.Notif{...})` dengan `page: "social_caregiver_page"` dan `child_id: c.ChildID`.
- [x] `title` dan `notifType` identik dengan sisi Ibu (`"📸 Foto Makan Belum Ada!"`, `"photo_activity"`). Hanya `body` dan `extra.page` yang berbeda.
- [x] Kegagalan pengiriman ke satu Caregiver tidak menghentikan loop (pattern `slog.ErrorContext` lanjut ke iterasi berikutnya) — sama dengan sisi Ibu.

### C. Scheduler & lifecycle

Target: [`scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go)

- [x] **Tidak ada perubahan.** Cron `remind_no_photo` sudah terdaftar dan memanggil `notifSvc.RemindNoPhoto(ctx)`. Perluasan terjadi di dalam service.

## 5. Pengujian

| Area        | Skenario                                                                                                                                                      |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Repository  | Caregiver aktif dengan anak belum difoto; Caregiver aktif dengan anak sudah difoto (Ibu yang upload)                                                          |
| Repository  | Caregiver non-aktif (`deleted_at NOT NULL`) — tidak muncul di hasil                                                                                           |
| Repository  | Caregiver satu orang, dua anak asuh: satu sudah difoto, satu belum — hanya satu anak muncul di hasil                                                          |
| Repository  | Anak soft-deleted (`children.deleted_at NOT NULL`) — tidak muncul di hasil                                                                                    |
| Service     | Kandidat kosong (semua anak sudah difoto) — tidak ada pengiriman                                                                                              |
| Service     | Query error — log error, return, tidak crash scheduler                                                                                                        |
| Dedupe      | Cron berjalan dua kali berturut-turut (misal manual trigger) — kirim dua kali (risiko residual diterima, didokumentasikan)                                    |
| Closed-loop | Caregiver eligible → Caregiver upload foto via `POST /caregiver/children/:child_id/photos` → cron berikutnya tidak lagi mengirim reminder untuk anak tersebut |

## 6. Acceptance criteria

- [x] Cron `remind_no_photo` yang sudah terdaftar tidak diubah jadwal maupun registrasinya.
- [x] Caregiver aktif menerima reminder per anak yang belum difoto hari ini.
- [x] Foto yang sudah terunggah (oleh siapapun) menutup loop — Caregiver tidak diingatkan lagi untuk anak itu.
- [x] Mantan Caregiver (relasi dicabut) tidak menerima reminder.
- [x] Notifikasi Ibu tidak mengalami regresi.
- [x] Test otomatis dan build aplikasi lulus.

## 7. Keputusan Desain & Bisnis (Telah Disepakati)

1. ✅ **Teks Notifikasi — Keputusan: Format ramah pengasuh dengan nama anak.**
    - **Judul**: `📸 Foto Makan Belum Ada!`
    - **Pesan**: `"[Nama Anak] belum punya foto makan hari ini. Yuk bantu abadikan menunya!"`
    - **Database Enum**: `'photo_activity'` (sudah tersedia di DB, tidak butuh migrasi baru).

2. ✅ **Halaman Tujuan di Flutter (Routing/Deep Link) — Keputusan: `social_caregiver_page`.**
    - Saat notifikasi di-tap oleh Caregiver, payload OneSignal mengarahkan langsung ke halaman kamera anak (`CaregiverCameraPage`) via rute `social_caregiver_page` dengan menyertakan extra parameter `child_id`:
        ```json
        {
            "type": "photo_activity",
            "extra": {
                "page": "social_caregiver_page",
                "child_id": "<child_id>"
            }
        }
        ```
    - Ini mempermudah Caregiver untuk langsung mengambil dan mengunggah foto makanan si kecil tanpa perlu navigasi manual.

3. ✅ **Audience & Relasi Asuh — Keputusan: Hanya Caregiver aktif yang terhubung.**
    - Evaluasi melalui `caregiver_engagements` yang aktif (`deleted_at IS NULL`). Mantan pengasuh yang engagement-nya telah dihapus tidak akan menerima notifikasi.
    - Evaluasi dilakukan per anak aktif (`children.deleted_at IS NULL`). Pengasuh yang mengasuh lebih dari 1 anak dievaluasi secara independen untuk tiap anak.

4. ✅ **Mekanisme Closed-Loop — Keputusan: Validitas foto bersama.**
    - Seluruh record yang tercatat di `child_photos` milik anak pada hari kalender WIB berjalan (00:00 - 23:59 WIB) dihitung sebagai bukti sah sudah ada foto makan hari ini.
    - Jika Ibu atau Pengasuh sudah mengunggah foto makanan anak sebelum jam 20:00 WIB, anak tersebut otomatis tidak eligible, sehingga Pengasuh tidak akan diingatkan lagi pada cron malam itu.

5. ✅ **Penyimpanan Inbox & Push — Keputusan: Push OneSignal + Simpan ke tabel `notifications`.**
    - Setiap reminder yang dikirimkan ke Caregiver akan dicatat ke dalam database tabel `notifications` (`user_id = caregiver_user_id`) dan dikirim sebagai push notification via OneSignal.

## 8. Urutan Eksekusi

1. **Repository Layer**: Tambahkan method `CaregiversWithoutPhotoToday` pada `internal/repository/notification_repository.go`.
2. **Service Layer**: Perluas method `RemindNoPhoto` pada `internal/services/notification_service.go` agar memproses kandidat Caregiver setelah kandidat Ibu.
3. **Pengujian & Verifikasi**: Jalankan `go test ./...` untuk memastikan seluruh test lama tetap lolos dan tidak ada regresi.
