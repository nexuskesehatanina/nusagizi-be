# Implementation Plan — Cron Job Trigger Meal Alarm (Caregiver / Pengasuh)

Status: Selesai Diimplementasikan (Verified & Tested).

---

## 1. Tujuan

Mengimplementasikan pengingat alarm makan berkala berbasis cron job di server backend Go untuk seluruh pengguna **Pengasuh (Caregiver)** yang memiliki relasi asuh aktif dengan anak dan ibu yang mengaktifkan alarm makan pada jadwal sesi terkait.

Perencanaan ini merupakan padanan dari sisi pengasuh untuk melengkapi implementasi sisi Ibu pada [`cron_job_trigger_mother_2.md`](file:///f:/Project/ProjectLomba/nusagizi_be/markdown/notification/mother_notification/cron_job_trigger_mother_2.md).

### Alur Kerja:

```text
Cron Job Scheduler (WIB) — 5 Jadwal Harian
   │
   ├─► 1. Evaluasi Penerima Ibu (Existing: mother_meal_alarms WHERE is_active = true)
   │      └─► Simpan In-App & Kirim Push ke Akun Ibu
   │
   └─► 2. Evaluasi Penerima Pengasuh (Caregiver POV)
          ├─► Hubungkan caregiver_engagements aktif (deleted_at IS NULL)
          ├─► Evaluasi preferensi alarm ibu dari anak yang diasuh (mother_meal_alarms.is_active = true)
          ├─► Simpan in-app notification ke tabel `notifications` (type = 'meal_reminder')
          ├─► Kirim Push Notification via OneSignal (type = 'meal_reminder', page = 'home_caregiver_page')
          └─► Pengasuh menerima notifikasi alarm makan untuk mendampingi / menyiapkan makan si kecil
```

---

## 2. Temuan Kode dan Basis Data Saat Ini

1. **Struktur Master Template & Preferensi Alarm**:
    - Master data jadwal makan tersimpan di tabel `meal_reminder_templates` ([`migrations/000008_create_meal_alarm_tables.up.sql`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000008_create_meal_alarm_tables.up.sql)):
        - 5 sesi makan baku: Sarapan (07:00 WIB), Selingan Siang (10:00 WIB), Makan Siang (12:00 WIB), Selingan Sore (15:00 WIB), Makan Malam (18:00 WIB).
    - Tabel preferensi yang ada saat ini adalah `mother_meal_alarms` yang terikat ke `mother_profiles`.
    - Tidak diperlukan tabel baru `caregiver_meal_alarms`; pengasuh mewarisi alarm aktif Ibu dari anak yang diasuh.
2. **Relasi Pengasuh (Caregiver Domain)**:
    - Pengasuh terdaftar di tabel `caregiver_profiles` yang berelasi 1:1 dengan `users`.
    - Relasi asuh pengasuh dengan anak dicatat pada tabel `caregiver_engagements` ([`migrations/000004_create_core_domain_tables.up.sql`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L466-L476)):
        - Memiliki penanda soft-delete: `deleted_at`.
        - Caregiver aktif: `caregiver_engagements.deleted_at IS NULL`.
        - Anak aktif: `children.deleted_at IS NULL`.
3. **Tipe Enum Database**:
    - Enum `notification_type` pada database PostgreSQL **sudah memiliki nilai `'meal_reminder'`**.
    - Tidak diperlukan migrasi skema database baru untuk enum notifikasi ini.
4. **Repository dan Service**:
    - Repository [`internal/repository/notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go) ditambahkan method `GetActiveCaregiversByMealTime`.
    - Service [`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go) diperluas pada `RemindMealAlarm(ctx, mealTime)` agar memproses kandidat pengasuh setelah kandidat Ibu.
5. **Scheduler**:
    - Scheduler [`internal/scheduler/scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go) **sudah mendaftarkan kelima jadwal cron harian** (`0 7 * * *`, `0 10 * * *`, `0 12 * * *`, `0 15 * * *`, `0 18 * * *`) dengan timezone `Asia/Jakarta` yang memanggil `RemindMealAlarm`.
    - **Tidak perlu menambahkan entri cron baru di scheduler.**

---

## 3. Jadwal dan Pemetaan Alarm

Jadwal berjalan serentak harian di zona waktu Indonesia Barat (`Asia/Jakarta`):

| No  | Meal Time Key     | Nama Sesi      | Jadwal WIB (`start_hour:start_min`) | Spec Cron Robfig |
| :-- | :---------------- | :------------- | :---------------------------------- | :--------------- |
| 1   | `breakfast`       | Sarapan        | 07:00 WIB                           | `0 7 * * *`      |
| 2   | `morning_snack`   | Selingan Siang | 10:00 WIB                           | `0 10 * * *`     |
| 3   | `lunch`           | Makan Siang    | 12:00 WIB                           | `0 12 * * *`     |
| 4   | `afternoon_snack` | Selingan Sore  | 15:00 WIB                           | `0 15 * * *`     |
| 5   | `dinner`          | Makan Malam    | 18:00 WIB                           | `0 18 * * *`     |

---

## 4. Usulan Kontrak & Arsitektur Implementasi

### 1. Karakteristik Pengingat: Alarm Pengingat Murni (Pure Alarm)

- Identik dengan alarm Ibu: backend mengirimkan notifikasi pada jam yang telah ditentukan selama alarm sesi tersebut aktif pada keluarga anak yang diasuh, **tanpa memeriksa** apakah anak sudah makan atau sudah upload foto.
- Pengingat ini bertujuan menyelaraskan waktu makan anak antara Ibu dan Pengasuh secara real-time.

### 2. Sumber Kebijakan Alarm (Eligibility Source)

- **Model Pewarisan Terpusat (Inherited from Mother — Disetujui Opsi A)**:
    - Pengasuh menerima alarm makan jika Ibu dari anak yang diasuhnya mengaktifkan alarm sesi tersebut (`mother_meal_alarms.is_active = TRUE`).
    - Ini memastikan sinkronisasi jadwal keluarga tanpa membebani pengasuh dengan konfigurasi manual.

### 3. Audience

- Akun pengguna pengasuh (`users.id` yang terhubung via `caregiver_profiles` -> `caregiver_engagements` -> `children` -> `mother_profiles`).
- Syarat validasi:
    - Hubungan asuh aktif (`caregiver_engagements.deleted_at IS NULL`).
    - Data anak tidak dihapus (`children.deleted_at IS NULL`).
    - Alarm makan ibu dari anak tersebut berstatus aktif (`mother_meal_alarms.is_active = TRUE`).

### 4. Penyimpanan Inbox & Push Notification

Setiap kali notifikasi alarm makan dikirimkan ke pengasuh:

1. Disimpan ke tabel database `notifications` dengan `notification_type = 'meal_reminder'`.
2. Dikirim push via OneSignal dengan `Type: 'meal_reminder'`.
3. External ID penerima: ID pengguna pengasuh (`users.id`).
4. Halaman tujuan pada push payload: `"page": "home_caregiver_page"`.

### 5. Arsitektur Terpadu (Zero New Cron Entries)

- Perluasan dilakukan di dalam `RemindMealAlarm(ctx, mealTime)` pada [`notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go).
- Blok pemrosesan Pengasuh berjalan berurutan setelah blok pemrosesan Ibu selesai. Kegagalan pengiriman ke salah satu pihak tidak membatalkan pihak lainnya.

---

## 5. Tahap Implementasi

### A. Repository Layer

Target: [`internal/repository/notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go)

Method query untuk mengambil daftar user ID caregiver aktif yang terhubung dengan alarm makan aktif:

```go
// GetActiveCaregiversByMealTime returns user IDs of active caregivers linked to active children
// whose mothers have an active meal alarm for the given meal time.
func (r *NotificationRepository) GetActiveCaregiversByMealTime(ctx context.Context, mealTime string) ([]string, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	query := `
		SELECT DISTINCT u.id::text
		FROM caregiver_engagements ce
		JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
		JOIN users u ON u.id = cp.user_id
		JOIN children c ON c.id = ce.child_id AND c.deleted_at IS NULL
		JOIN mother_profiles mp ON mp.id = c.mother_profile_id
		JOIN mother_meal_alarms mma ON mma.mother_id = mp.id
		JOIN meal_reminder_templates mrt ON mrt.id = mma.template_id
		WHERE ce.deleted_at IS NULL
			AND mrt.meal_time = $1::meal_time_type
			AND mma.is_active = TRUE;
	`

	rows, err := r.pool.Query(ctx, query, mealTime)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var userIDs []string
	for rows.Next() {
		var id string
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		userIDs = append(userIDs, id)
	}
	return userIDs, rows.Err()
}
```

> **Catatan Optimasi:** Penggunaan `SELECT DISTINCT u.id::text` mencegah pengiriman notifikasi ganda jika seorang pengasuh mengasuh lebih dari 1 anak dari ibu yang sama.

---

### B. Service Layer

Target: [`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go)

Perluasan method `RemindMealAlarm(ctx context.Context, mealTime string) error`:

1. Pertahankan alur pengiriman ke Ibu (`GetActiveMothersByMealTime`).
2. Tentukan teks spesifik untuk Caregiver (ramah peran pengasuh).
3. Panggil `s.repo.GetActiveCaregiversByMealTime(ctx, mealTime)`.
4. Lakukan loop pengiriman ke Caregiver:
    - Simpan ke inbox `notifications` (`type = 'meal_reminder'`).
    - Kirim push notification OneSignal dengan payload routing Flutter (`page: "home_caregiver_page"`).
5. Error handling dibungkus dengan log terisolasi (`slog.ErrorContext`) agar kegagalan individual tidak menghentikan loop atau menjatuhkan cron.

Teks dan payload OneSignal:

```go
// Teks khusus Caregiver
var cgTitle, cgBody string
switch mealTime {
case "breakfast":
    cgTitle = "🍳 Waktunya Sarapan si Kecil!"
    cgBody = "Halo Kak, yuk siapkan atau temani si kecil sarapan bernutrisi pagi ini."
case "morning_snack":
    cgTitle = "🍎 Waktunya Snack Pagi si Kecil!"
    cgBody = "Saatnya camilan sehat untuk menjaga energi si kecil tetap aktif."
case "lunch":
    cgTitle = "🍲 Waktunya Makan Siang si Kecil!"
    cgBody = "Waktunya makan siang bergizi untuk dukung tumbuh kembang si kecil."
case "afternoon_snack":
    cgTitle = "🍌 Waktunya Snack Sore si Kecil!"
    cgBody = "Yuk dampingi si kecil menikmati selingan sore sebelum waktu makan malam."
case "dinner":
    cgTitle = "🌙 Waktunya Makan Malam si Kecil!"
    cgBody = "Lengkapi kebutuhan nutrisi si kecil hari ini dengan makan malam sehat."
default:
    cgTitle = "🍽️ Waktunya Makan si Kecil!"
    cgBody = "Yuk siapkan dan dampingi waktu makan sehat bernutrisi untuk si kecil."
}

cgUserIDs, err := s.repo.GetActiveCaregiversByMealTime(ctx, mealTime)
if err != nil {
    slog.ErrorContext(ctx, "failed to get active caregivers for meal alarm", "meal_time", mealTime, "error", err)
} else {
    for _, userID := range cgUserIDs {
        // Simpan ke inbox
        if err := s.repo.CreateNotification(ctx, userID, cgTitle, cgBody, "meal_reminder"); err != nil {
            slog.ErrorContext(ctx, "failed to create in-app notification for caregiver meal_reminder",
                "user_id", userID, "meal_time", mealTime, "error", err)
        }

        // Kirim push via OneSignal
        if s.send != nil {
            if err := s.send(ctx, []string{userID}, models.Notif{
                Type:  "meal_reminder",
                Title: cgTitle,
                Body:  cgBody,
                Extra: map[string]string{
                    "page":      "home_caregiver_page",
                    "meal_time": mealTime,
                },
            }); err != nil {
                slog.ErrorContext(ctx, "failed to send push notification for caregiver meal_reminder",
                    "user_id", userID, "meal_time", mealTime, "error", err)
            }
        }
    }
}
```

---

### C. Scheduler Layer

Target: [`internal/scheduler/scheduler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go)

- **Tidak ada perubahan kode pada Scheduler.**
- Kelima entri cron berikut sudah aktif berjalan dan langsung memicu implementasi pengasuh baru:
    - `0 7 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "breakfast")`
    - `0 10 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "morning_snack")`
    - `0 12 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "lunch")`
    - `0 15 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "afternoon_snack")`
    - `0 18 * * *` -> `s.notifSvc.RemindMealAlarm(ctx, "dinner")`

---

### D. Payload Notifikasi & Deep Linking Flutter

Format payload OneSignal yang dikirimkan ke aplikasi Flutter pengasuh:

```json
{
    "type": "meal_reminder",
    "extra": {
        "page": "home_caregiver_page",
        "meal_time": "breakfast"
    }
}
```

> **Catatan Routing:** Sesuai keputusan produk, notifikasi pengasuh diarahkan ke `"page": "home_caregiver_page"` agar pengasuh membuka halaman utama aplikasi pengasuh saat jam makan tiba.

---

## 6. Skenario Pengujian

| No  | Area                       | Skenario Pengujian                                                                                           | Hasil yang Diharapkan                                                                        |
| :-- | :------------------------- | :----------------------------------------------------------------------------------------------------------- | :------------------------------------------------------------------------------------------- |
| 1   | **Caregiver Aktif**        | Pengasuh aktif (`deleted_at IS NULL`) mengasuh anak dari Ibu dengan alarm Sarapan aktif (`is_active = true`) | Pengasuh menerima notifikasi inbox dan push Sarapan pada pukul 07:00 WIB                     |
| 2   | **Alarm Ibu Non-Aktif**    | Pengasuh aktif mengasuh anak, tetapi Ibu menonaktifkan alarm Sarapan (`is_active = false`)                   | Pengasuh **TIDAK** menerima notifikasi Sarapan                                               |
| 3   | **Caregiver Non-Aktif**    | Hubungan asuh telah dicabut (`caregiver_engagements.deleted_at IS NOT NULL`), alarm Ibu aktif                | Mantan pengasuh **TIDAK** menerima notifikasi                                                |
| 4   | **Anak Soft-Deleted**      | Data anak telah dihapus (`children.deleted_at IS NOT NULL`), relasi engagement belum terhapus                | Pengasuh **TIDAK** menerima notifikasi                                                       |
| 5   | **Pemisahan Sesi Makan**   | Cron pukul 12:00 WIB (Makan Siang) berjalan                                                                  | Hanya alarm Makan Siang yang terkirim; sesi Sarapan, Selingan, dan Makan Malam tidak terpicu |
| 6   | **Deduplikasi Multi-Anak** | Pengasuh mengasuh 2 anak dari Ibu yang sama                                                                  | Pengasuh hanya menerima **1 notifikasi sesi makan**, bukan duplikat                          |
| 7   | **Isolasi Kegagalan**      | Pengiriman ke salah satu caregiver gagal (misal external ID OneSignal invalid)                               | Log error tercatat, pengiriman ke ibu dan caregiver lain tetap berjalan lancar               |
| 8   | **Regresi Sisi Ibu**       | Implementasi perluasan caregiver ditambahkan ke `RemindMealAlarm`                                            | Notifikasi Ibu tetap terkirim normal seperti semula (tidak ada perubahan perilaku bagi Ibu)  |

---

## 7. Observability

1. **Structured Logging (`slog`)**:
    - Log info saat query pencarian caregiver selesai: jumlah caregiver eligible ditemukan per `meal_time`.
    - Log error jika query database `GetActiveCaregiversByMealTime` gagal.
    - Log error spesifik saat insert inbox atau dispatch push OneSignal gagal untuk ID tertentu.
2. **Audit Data**:
    - Verifikasi melalui tabel `notifications`: kolom `notification_type = 'meal_reminder'`, `user_id = <caregiver_user_id>`.

---

## 8. Keputusan & Konfirmasi Produk (Final)

Seluruh 3 poin perencanaan telah disepakati dan difinalisasi:

1. ✅ **Sumber Kebijakan Alarm — Keputusan: Opsi A (Mewarisi Pengaturan Ibu / Inherited from Mother)**
    - Caregiver otomatis mengikuti pengaturan alarm Ibu (`mother_meal_alarms.is_active = true`).
    - Tidak memerlukan tabel database baru maupun endpoint toggle tambahan untuk pengasuh. Jadwal makan anak tetap tersinkronisasi terpusat dengan instruksi keluarga.

2. ✅ **Format Teks Notifikasi — Keputusan: Opsi A (Teks Sapaan Hangat Umum Pengasuh)**
    - Notifikasi menggunakan sapaan ramah pengasuh secara umum tanpa menyebut nama anak tertentu.
    - Menghindari duplikasi notifikasi jika seorang pengasuh mendampingi lebih dari satu anak dari keluarga yang sama.
    - **Teks Notifikasi Baku:**
        - **Sarapan (07:00 WIB)**: `🍳 Waktunya Sarapan si Kecil!` — `"Halo Kak, yuk siapkan atau temani si kecil sarapan bernutrisi pagi ini."`
        - **Selingan Siang (10:00 WIB)**: `🍎 Waktunya Snack Pagi si Kecil!` — `"Saatnya camilan sehat untuk menjaga energi si kecil tetap aktif."`
        - **Makan Siang (12:00 WIB)**: `🍲 Waktunya Makan Siang si Kecil!` — `"Waktunya makan siang bergizi untuk dukung tumbuh kembang si kecil."`
        - **Selingan Sore (15:00 WIB)**: `🍌 Waktunya Snack Sore si Kecil!` — `"Yuk dampingi si kecil menikmati selingan sore sebelum waktu makan malam."`
        - **Makan Malam (18:00 WIB)**: `🌙 Waktunya Makan Malam si Kecil!` — `"Lengkapi kebutuhan nutrisi si kecil hari ini dengan makan malam sehat."`

3. ✅ **Target Halaman Deep Link di Flutter — Keputusan: `home_caregiver_page`**
    - Push payload mengirimkan rute `"page": "home_caregiver_page"` dengan parameter sesi `"meal_time": "<meal_time>"`.
    - Mengarahkan pengasuh langsung ke halaman beranda pengasuh di aplikasi Flutter saat banner notifikasi ditekan.

---

## 9. Urutan Eksekusi Implementasi

1. [x] Dokumentasikan rancangan lengkap pada `markdown/notification/caregiver_notification/cron_job_trigger_caregiver_2.md`.
2. [x] Konfirmasi dan finalisasi keputusan produk pada Bagian 8.
3. [x] Tambahkan method `GetActiveCaregiversByMealTime` pada [`internal/repository/notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go).
4. [x] Perluas method `RemindMealAlarm` pada [`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go) agar memproses notifikasi untuk Caregiver setelah proses Ibu selesai.
5. [x] Jalankan kompilasi dan pengujian validasi (`go test ./...`) untuk memastikan tidak terjadi regresi.
