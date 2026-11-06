# Implementation Plan — Event-Driven Trigger Notification (Mother Updates Checklist → Caregiver)

Status: **Selesai Diimplementasikan (Verified & Tested)**

---

## 1. Latar Belakang & Tujuan

Berdasarkan arsitektur **Case 2: Event-Driven Immediate Push Tanpa CronJob**, notifikasi ini dipicu secara instan oleh aksi pengguna, bukan oleh jadwal waktu berkala.

Ketika seorang Ibu/Orang Tua berhasil memperbarui status cheklist pemberian makan harian anak melalui endpoint:

> **`PATCH /recipes/{recipe_id}/complete`** — [`UpdateRecipeCompleteStatus`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go#L203-L255)

Backend harus segera mengirimkan notifikasi kepada **semua pengasuh (caregiver) aktif** yang terhubung ke anak bersangkutan, memberitahu mereka bahwa Ibu baru saja memperbarui status makan anak.

### Tujuan Utama:

1. Memberi tahu Caregiver secara langsung bahwa Ibu/Orang Tua telah melakukan update cheklist makan harian anaknya.
2. Memungkinkan Caregiver untuk memantau perkembangan makan anak dari sisi Ibu secara _real-time_.
3. Menjamin proses pengiriman notifikasi bersifat **asinkron (non-blocking)** sehingga respons HTTP `200 OK` kepada Ibu tidak terhambat oleh latensi jaringan OneSignal.
4. Menyimpan riwayat notifikasi ke dalam inbox tabel `notifications` untuk setiap caregiver penerima.

---

## 2. Analisis Endpoint Target

### Endpoint 31: `PATCH /recipes/{recipe_id}/complete`

| Komponen       | File                                                                                                                                                             |
| :------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Handler**    | [`ChildNutritionHandler.UpdateRecipeCompleteStatus`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go#L203-L255)         |
| **Service**    | [`ChildNutritionService.UpdateRecipeCompleteStatus`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/child_nutrition_service.go#L95-L111)          |
| **Repository** | [`ChildNutritionRepository.UpdateRecipeCompleteStatus`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/child_nutrition_repository.go#L288-L295) |

**Alur saat ini:**

1. Handler menerima `recipe_id` dari path dan `portions_consumed`, `report_date` dari body.
2. Handler memanggil `h.service.UpdateRecipeCompleteStatus(...)`.
3. Service memanggil `GetChildIDByRecipeID` untuk mendapatkan `childID` dari `recipe_id`.
4. Service memvalidasi akses user ke anak (`checkChildAccess`).
5. Service memanggil `GetReportByChildAndDate` untuk mendapatkan laporan hari itu.
6. Service memanggil `repo.UpdateRecipeCompleteStatus(...)` untuk update porsi.
7. Handler mengembalikan `200 OK` dengan body kosong.

**Konteks penting:** `ChildNutritionHandler` saat ini hanya menyuntikkan dua dependency:

```go
type ChildNutritionHandler struct {
    service     *services.ChildNutritionService
    menuService *services.MenuService
}
```

**Tidak ada `notifSvc`** — ini yang harus ditambahkan (mirip pola pada `PhotosContactsHandler`).

---

## 3. Analisis Data yang Dibutuhkan

Untuk mengirim notifikasi ke caregiver, kita membutuhkan data berikut:

| Data                         | Sumber                                                       | Cara Mendapatkan                                                      |
| :--------------------------- | :----------------------------------------------------------- | :-------------------------------------------------------------------- |
| `child_id`                   | `child_nutrition_recipes` → `child_nutrition_reports`        | Dikembalikan oleh `UpdateRecipeCompleteStatus` service (Keputusan #1) |
| `mother_name` (nama Ibu)     | `users.full_name` WHERE `users.id = mother_profiles.user_id` | Query baru di repo                                                    |
| `child_name`                 | `children.full_name`                                         | Query baru di repo                                                    |
| `meal_time` (slot makan)     | `recipes.meal_time` — JOIN via `recipe_id` (Keputusan #2)    | Query baru di repo, diformat ke bahasa Indonesia                      |
| Daftar `caregiver_user_id[]` | `caregiver_engagements` → `caregiver_profiles` → `users`     | Query baru di repo, filter `deleted_at IS NULL` (Keputusan #7)        |

### Relasi Database untuk Query

```
recipe_id ─────────────────────────────────────────── (input dari handler)
    │
    └─ recipes.meal_time ──────────────────────────── (slot makan → diformat ke ID)
    │
children.id ──────────────────────────────────────── (childID dari service return value)
    │
    ├─ children.full_name ─────────────────────────── (child_name)
    │
    ├─ children.mother_profile_id
    │       │
    │       └─ mother_profiles.user_id
    │               │
    │               └─ users.full_name ──────────────── (mother_name / fallback: 'Orang Tua')
    │
    └─ caregiver_engagements.child_id (WHERE deleted_at IS NULL)
            │
            └─ caregiver_engagements.caregiver_profile_id
                    │
                    └─ caregiver_profiles.user_id
                            │
                            └─ users.id::text[] ──────── (caregiver_user_ids[])
```

---

## 4. Diagram Alur (Sequence Diagram)

```mermaid
sequenceDiagram
    autonumber
    actor M as 👩‍🦰 Ibu (Mother)
    participant F as 📱 Flutter App (Mother)
    participant H as 🚪 ChildNutritionHandler
    participant S as ⚙️ ChildNutritionService
    participant DB as 🗄️ PostgreSQL
    participant NS as 🔔 NotificationService
    participant OS as 🌐 OneSignal API
    actor C as 🧑‍🍼 Pengasuh (Caregiver)
    participant Tray as 📲 HP Pengasuh

    M->>F: Centang cheklist makan anak (pilih porsi)
    F->>H: PATCH /recipes/{recipe_id}/complete {portions_consumed, report_date}
    H->>S: UpdateRecipeCompleteStatus(motherUserID, recipeID, portions, date)
    S->>DB: GetChildIDByRecipeID + checkChildAccess + GetReportByChildAndDate
    DB-->>S: childID, reportData
    S->>DB: UPDATE portions_consumed di DB
    DB-->>S: OK
    S-->>H: childID, nil (sukses)
    H-->>F: 200 OK (Respon instan ke Ibu)

    Note over H,NS: Background Goroutine (Non-blocking)
    H->>NS: NotifyMealChecklistUpdatedByMother(motherUserID, childID, recipeID)
    NS->>DB: GetMealChecklistNotifContext(childID, recipeID)
    DB-->>NS: mother_name, child_name, meal_time_label, []caregiver_user_ids
    loop Setiap caregiver_user_id
        NS->>DB: INSERT INTO notifications (type='meal_checklist_activity')
    end
    NS->>OS: Send (external_ids=[]caregiver_user_ids)
    OS-->>Tray: Push Banner ke semua HP Caregiver
    Tray-->>C: Notifikasi berbunyi
    C->>Tray: Tap banner
    Tray->>C: Navigasi ke home_caregiver_page
```

---

## 5. Kontrak Notifikasi & Payload (Final)

### A. Teks Notifikasi (Judul & Pesan)

- **Judul**: `🍽️ Update Makan [Nama Anak]`
- **Pesan**: `"[Nama Ibu] baru saja memperbarui catatan [Slot Makan] [Nama Anak]. Yuk pantau perkembangannya!"`
    - _Contoh_: `"Sarah baru saja memperbarui catatan Makan Siang Budi. Yuk pantau perkembangannya!"`
    - _Fallback nama Ibu_: Jika `full_name` kosong: `"Orang tua baru saja memperbarui catatan Makan Siang Budi. Yuk pantau perkembangannya!"`

**Mapping `meal_time` → Label Bahasa Indonesia:**

| Nilai DB (`meal_time`) | Label Tampil  |
| :--------------------- | :------------ |
| `breakfast`            | `Sarapan`     |
| `morning_snack`        | `Snack Pagi`  |
| `lunch`                | `Makan Siang` |
| `afternoon_snack`      | `Snack Sore`  |
| `dinner`               | `Makan Malam` |
| _(fallback)_           | `Makan`       |

### B. Format Payload OneSignal & Deep Linking Flutter (Final)

```json
{
    "type": "meal_checklist_activity",
    "extra": {
        "page": "home_caregiver_page",
        "child_id": "873e0bed-3a51-4b8b-bf4f-ed83c701651c",
        "recipe_id": "c1a9c35b-1234-5678-90ab-cdef12345678"
    }
}
```

> [!NOTE]
> `portions_consumed` **tidak** disertakan di teks notifikasi maupun payload `extra` karena tidak diperlukan di sisi Flutter (Keputusan #5).

---

## 6. Rencana Perubahan Kode per Layer

### 6.1. Migration Database (`migrations/000011_add_reminder_notification_types.up.sql`)

**Ubah langsung** file migration [`000011`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000011_add_reminder_notification_types.up.sql) dengan menambahkan nilai `'meal_checklist_activity'` ke ENUM (aman karena tabel `notifications` masih kosong di database):

```sql
-- SESUDAH (tambahkan 'meal_checklist_activity'):
CREATE TYPE notification_type AS ENUM (
    'meal_reminder',
    'doctor_activity',
    'photo_activity',
    'shop_activity',
    'invitation_activity',
    'new_menu_reminder',
    'achievement',
    'growth_reminder',
    'development_reminder',
    'meal_checklist_activity'   -- TAMBAHAN BARU
);
```

File `.down.sql` dari migration `000011` juga perlu disesuaikan agar tetap sinkron.

### 6.2. Model Layer (`internal/models/notification/notification.go`)

Tambahkan struct konteks baru ke [`notification.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/models/notification/notification.go):

```go
type MealChecklistNotifContext struct {
    MotherName       string
    ChildName        string
    MealTimeLabel    string   // Label bahasa Indonesia dari meal_time
    CaregiverUserIDs []string
}
```

### 6.3. Repository Layer (`internal/repository/notification_repository.go`)

Tambahkan method query baru di [`notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go):

```go
// GetMealChecklistNotifContext mengambil nama Ibu, nama Anak, label slot makan,
// dan daftar user_id semua caregiver aktif yang terhubung ke anak.
func (r *NotificationRepository) GetMealChecklistNotifContext(ctx context.Context, childID uuid.UUID, recipeID uuid.UUID) (*notification.MealChecklistNotifContext, error) {
    ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
    defer cancel()

    query := `
        SELECT
            COALESCE(u_m.full_name, 'Orang Tua')      AS mother_name,
            c.full_name                                AS child_name,
            COALESCE(r.meal_time::text, '')            AS meal_time,
            COALESCE(
                array_agg(u_cg.id::text) FILTER (WHERE u_cg.id IS NOT NULL),
                '{}'::text[]
            )                                          AS caregiver_user_ids
        FROM children c
        JOIN mother_profiles mp  ON mp.id = c.mother_profile_id
        JOIN users u_m           ON u_m.id = mp.user_id
        LEFT JOIN recipes r      ON r.id = $2
        LEFT JOIN caregiver_engagements ce
            ON ce.child_id = c.id AND ce.deleted_at IS NULL
        LEFT JOIN caregiver_profiles cp  ON cp.id = ce.caregiver_profile_id
        LEFT JOIN users u_cg             ON u_cg.id = cp.user_id
        WHERE c.id = $1 AND c.deleted_at IS NULL
        GROUP BY u_m.full_name, c.full_name, r.meal_time
    `

    var raw struct {
        MotherName       string
        ChildName        string
        MealTime         string
        CaregiverUserIDs []string
    }
    err := r.pool.QueryRow(ctx, query, childID, recipeID).Scan(
        &raw.MotherName,
        &raw.ChildName,
        &raw.MealTime,
        &raw.CaregiverUserIDs,
    )
    if err != nil {
        if errors.Is(err, pgx.ErrNoRows) {
            return nil, ErrNotFound
        }
        return nil, err
    }

    return &notification.MealChecklistNotifContext{
        MotherName:       raw.MotherName,
        ChildName:        raw.ChildName,
        MealTimeLabel:    mealTimeToLabel(raw.MealTime),
        CaregiverUserIDs: raw.CaregiverUserIDs,
    }, nil
}

// mealTimeToLabel mengkonversi nilai meal_time database ke label bahasa Indonesia.
func mealTimeToLabel(mealTime string) string {
    switch mealTime {
    case "breakfast":
        return "Sarapan"
    case "morning_snack":
        return "Snack Pagi"
    case "lunch":
        return "Makan Siang"
    case "afternoon_snack":
        return "Snack Sore"
    case "dinner":
        return "Makan Malam"
    default:
        return "Makan"
    }
}
```

### 6.4. Service Layer — NotificationService (`internal/services/notification_service.go`)

Tambahkan method di [`notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go) (mengikuti konvensi penamaan yang konsisten dengan `NotifyPhotoUploadedByCaregiver`):

```go
// NotifyMealChecklistUpdatedByMother sends in-app and push notifications to all active caregivers
// in a background goroutine when a mother updates the meal checklist for a child.
func (s *NotificationService) NotifyMealChecklistUpdatedByMother(motherUserID string, childID uuid.UUID, recipeID uuid.UUID) {
    if s == nil || s.repo == nil {
        return
    }
    go func() {
        ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
        defer cancel()

        notifCtx, err := s.repo.GetMealChecklistNotifContext(ctx, childID, recipeID)
        if err != nil {
            slog.ErrorContext(ctx, "failed to get meal checklist notification context", "child_id", childID, "error", err)
            return
        }

        if len(notifCtx.CaregiverUserIDs) == 0 {
            // Tidak ada caregiver aktif, tidak perlu mengirim notifikasi
            return
        }

        title    := fmt.Sprintf("🍽️ Update Makan %s", notifCtx.ChildName)
        body     := fmt.Sprintf("%s baru saja memperbarui catatan %s %s. Yuk pantau perkembangannya!", notifCtx.MotherName, notifCtx.MealTimeLabel, notifCtx.ChildName)
        notifType := "meal_checklist_activity"

        // 1. Simpan inbox ke setiap caregiver
        for _, caregiverUserID := range notifCtx.CaregiverUserIDs {
            if err := s.repo.CreateNotification(ctx, caregiverUserID, title, body, notifType); err != nil {
                slog.ErrorContext(ctx, "failed to create in-app notification for meal checklist",
                    "caregiver_user_id", caregiverUserID, "error", err)
            }
        }

        // 2. Kirim push via OneSignal ke semua caregiver sekaligus
        if s.pusherClient != nil {
            if err := s.pusherClient.Send(ctx, notifCtx.CaregiverUserIDs, models.Notif{
                Type:  notifType,
                Title: title,
                Body:  body,
                Extra: map[string]string{
                    "page":      "home_caregiver_page",
                    "child_id":  childID.String(),
                    "recipe_id": recipeID.String(),
                },
            }); err != nil {
                slog.ErrorContext(ctx, "failed to send push notification for meal checklist",
                    "child_id", childID, "error", err)
            }
        }
    }()
}
```

### 6.5. Service Layer — ChildNutritionService (`internal/services/child_nutrition_service.go`)

`ChildNutritionService` murni menangani logika domain tanpa dependency ke `NotificationService` (menjaga aturan arsitektur project: _service tidak memanggil service lain_). Method `UpdateRecipeCompleteStatus` mengembalikan `(childID uuid.UUID, err error)` agar `childID` dapat diteruskan oleh handler ke notifikasi:

```go
// UpdateRecipeCompleteStatus (Endpoint: 31)
func (s *ChildNutritionService) UpdateRecipeCompleteStatus(ctx context.Context, userID string, recipeID uuid.UUID, portionsConsumed float64, reportDate time.Time) (uuid.UUID, error) {
    childID, err := s.repo.GetChildIDByRecipeID(ctx, recipeID)
    if err != nil {
        return uuid.Nil, err
    }
    if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
        return uuid.Nil, err
    }

    todayReport, err := s.repo.GetReportByChildAndDate(ctx, childID, reportDate)
    if err != nil {
        return uuid.Nil, fmt.Errorf("failed to get nutrition report for the specified date: %w", err)
    }

    if err := s.repo.UpdateRecipeCompleteStatus(ctx, recipeID, todayReport.ID, portionsConsumed); err != nil {
        return uuid.Nil, err
    }

    return childID, nil
}
```

### 6.6. Handler Layer (`internal/handlers/child_nutrition_handler.go`)

Trigger notifikasi dipanggil di handler layer (konsisten dengan pola [`PhotosContactsHandler`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/photos_contacts_handler.go#L376)):

```go
type ChildNutritionHandler struct {
    service     *services.ChildNutritionService
    menuService *services.MenuService
    notifSvc    *services.NotificationService
}

func NewChildNutritionHandler(service *services.ChildNutritionService, menuService *services.MenuService, notifSvc *services.NotificationService) *ChildNutritionHandler {
    return &ChildNutritionHandler{service: service, menuService: menuService, notifSvc: notifSvc}
}

func (h *ChildNutritionHandler) UpdateRecipeCompleteStatus(c *gin.Context) {
    // ... validasi request body ...

    childID, err := h.service.UpdateRecipeCompleteStatus(c.Request.Context(), requester.ID, recipeID, reqBody.PortionsConsumed, reportDate)
    if err != nil {
        if errors.Is(err, repository.ErrForbidden) {
            c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this recipe"}})
            return
        }
        c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
        return
    }

    h.notifSvc.NotifyMealChecklistUpdatedByMother(requester.ID, childID, recipeID)

    c.Status(http.StatusOK)
}
```

````

### 6.7. Wire Dependency Injection di `cmd/api/main.go`

Update inisialisasi handler di [`cmd/api/main.go`](file:///f:/Project/ProjectLomba/nusagizi_be/cmd/api/main.go#L125):

```go
// SEBELUM:
childNutriHandler := handlers.NewChildNutritionHandler(childNutriSvc, menuSvc)

// SESUDAH:
childNutriHandler := handlers.NewChildNutritionHandler(childNutriSvc, menuSvc, notificationSvc)
````

---

## 7. Skenario Pengujian

| Skenario                           | Langkah Pengujian                                                 | Hasil yang Diharapkan                                                                                                                   |
| :--------------------------------- | :---------------------------------------------------------------- | :-------------------------------------------------------------------------------------------------------------------------------------- |
| **Normal Flow**                    | Ibu update cheklist makan anak yang punya 1 caregiver aktif       | HTTP 200 OK instan ke Ibu; Caregiver menerima push banner + record baru di tabel `notifications` dengan type `meal_checklist_activity`. |
| **Teks Notifikasi Akurat**         | Periksa judul dan pesan yang diterima caregiver                   | Menyertakan nama Ibu, label slot makan yang benar, dan nama Anak.                                                                       |
| **Multi-Caregiver**                | Anak punya 2+ caregiver aktif                                     | Semua caregiver aktif menerima notifikasi masing-masing.                                                                                |
| **Tanpa Caregiver**                | Anak tidak punya caregiver aktif (semua `deleted_at IS NOT NULL`) | HTTP 200 OK; tidak ada notifikasi dikirim; tidak ada error di log.                                                                      |
| **Fallback Ibu Tanpa Nama**        | Ibu belum isi `full_name` di tabel `users`                        | Teks menggunakan fallback `"Orang tua baru saja memperbarui..."`.                                                                       |
| **Payload Deep Link**              | Periksa payload OneSignal yang dikirim                            | Berisi `page: "home_caregiver_page"`, `child_id`, dan `recipe_id`.                                                                      |
| **Error Isolasi (OneSignal Down)** | OneSignal gagal / timeout                                         | Respons ke Ibu tetap 200 OK; error hanya dicatat di server log tanpa crash.                                                             |

---

## 8. Urutan Eksekusi Implementasi

1. **Migration** ([`migrations/000011_add_reminder_notification_types.up.sql`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000011_add_reminder_notification_types.up.sql) & `.down.sql`):
    - Tambahkan `'meal_checklist_activity'` ke ENUM `notification_type`.
2. **Model Layer** ([`internal/models/notification/notification.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/models/notification/notification.go)):
    - Tambahkan struct `MealChecklistNotifContext` (dengan field `MealTimeLabel`).
3. **Repository Layer** ([`internal/repository/notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go)):
    - Implementasikan `GetMealChecklistNotifContext(ctx, childID, recipeID)` beserta helper `mealTimeToLabel`.
4. **Service Layer — NotificationService** ([`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go)):
    - Implementasikan `NotifyMealChecklistUpdatedByMother(motherUserID, childID, recipeID)`.
5. **Service Layer — ChildNutritionService** ([`internal/services/child_nutrition_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/child_nutrition_service.go)):
    - Ubah return type `UpdateRecipeCompleteStatus` menjadi `(uuid.UUID, error)`.
6. **Handler Layer** ([`internal/handlers/child_nutrition_handler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go)):
    - Tambahkan field `notifSvc` + update konstruktor `NewChildNutritionHandler`.
    - Update `UpdateRecipeCompleteStatus` handler untuk tangkap `childID` dan trigger notifikasi.
7. **Main Wiring** ([`cmd/api/main.go`](file:///f:/Project/ProjectLomba/nusagizi_be/cmd/api/main.go)):
    - Update: `handlers.NewChildNutritionHandler(childNutriSvc, menuSvc, notificationSvc)`.
8. **Verifikasi**:
    - `go build ./...` untuk validasi kompilasi keseluruhan.
    - `go test ./...` untuk memastikan tidak ada regresi.

---

## 9. ✅ Keputusan Desain (Dikonfirmasi)

> [!NOTE]
> Seluruh poin desain telah dijawab dan dikonfirmasi. Plan ini siap untuk diimplementasikan.

---

### Keputusan #1 — Cara Mendapatkan `childID` di Handler Layer

**✅ Disetujui: Opsi A** — Ubah return type `UpdateRecipeCompleteStatus` di service layer menjadi `(childID uuid.UUID, err error)`.

Handler menerima `childID` dari return value service, lalu meneruskannya ke trigger notifikasi. Tidak ada round-trip DB tambahan, tidak ada cross-service dependency.

---

### Keputusan #2 — Penyertaan `meal_time` di Teks/Payload Notifikasi

**✅ Disetujui: Ya, sertakan `meal_time`.**

Query `GetMealChecklistNotifContext` menerima `recipeID` sebagai parameter tambahan dan JOIN ke tabel `recipes` untuk mendapatkan `meal_time`, kemudian dikonversi ke label bahasa Indonesia via `mealTimeToLabel`.

---

### Keputusan #3 — Nilai `notification_type` yang Digunakan

**✅ Disetujui: Gunakan nilai enum baru `'meal_checklist_activity'`.**

Karena tabel `notifications` **masih kosong di database**, migration `000011` langsung dimodifikasi (bukan membuat file migration baru). Tidak ada risiko data loss atau `ALTER TYPE` pada data existing.

---

### Keputusan #4 — Halaman Tujuan di Flutter (Deep Link)

**✅ Disetujui: `home_caregiver_page`.**

Payload `extra.page` diisi `"home_caregiver_page"`. Caregiver yang men-tap banner notifikasi diarahkan ke halaman utama/home aplikasi caregiver.

---

### Keputusan #5 — `portions_consumed` di Teks Notifikasi

**✅ Disetujui: Tidak ditampilkan.**

Teks notifikasi hanya menyebutkan nama Ibu, slot makan, dan nama anak. `portions_consumed` tidak disertakan di teks maupun payload `extra`.

---

### Keputusan #6 — Trigger Notifikasi untuk `portions_consumed = 0`

**✅ Diklarifikasi: Kondisi `portions_consumed = 0` tidak mungkin terjadi sebagai aksi aktif Ibu.**

Dari desain UI, Ibu hanya dapat memilih nilai `0.33`, `0.66`, atau `1`. Nilai `0` di database berarti slot **belum dichecklist** (bukan aksi Ibu). Oleh karena itu **tidak perlu filter** `portions_consumed > 0` di kode notifikasi — endpoint ini hanya akan dipanggil jika Ibu memilih salah satu porsi valid, sehingga notifikasi selalu relevan untuk dikirim.

---

### Keputusan #7 — Siapa Saja Caregiver Penerima

**✅ Disetujui: Semua caregiver aktif yang terhubung ke anak bersangkutan.**

Filter: `caregiver_engagements.deleted_at IS NULL`. Konsisten dengan pola [`GetActiveCaregiversByMealTime`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go#L311) yang sudah ada. Tidak ada filter jadwal tambahan.
