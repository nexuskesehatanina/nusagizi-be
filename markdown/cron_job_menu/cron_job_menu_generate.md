# Implementation Plan: Server Cron Menu + OneSignal

> Dokumen referensi: [server_cron_menu_plan.md](file:///f:/Project/ProjectLomba/nusagizi_be/server_cron_menu_plan.md) · [kerangka-notifikasi-function-approach.md](file:///f:/Project/ProjectLomba/nusagizi_be/kerangka-notifikasi-function-approach.md)

---

## Latar Belakang & Tujuan

Flutter saat ini memegang logika "kapan generate menu" via `MidnightSyncCubit` (HydratedBloc). Ini tidak reliable karena hanya berjalan saat app terbuka dan state hanya tersimpan di satu device.

**Solusi:** Pindahkan tanggung jawab ini ke server dengan:
1. **Cron job harian (00:00 WIB)** sebagai trigger utama.
2. **Lazy generation fallback** di `GET /nutrition/today` sebagai jaring pengaman.
3. **Push notifikasi OneSignal** setelah menu siap, menggunakan arsitektur **function-based** (closure, bukan struct).

---

## Keputusan Desain Final

| Keputusan | Pilihan |
|---|---|
| `POST /menu/generate` | **Tetap ada** — tombol manual Flutter tetap berfungsi, tanpa body, server pakai `time.Now()` WIB |
| Cron library | `github.com/robfig/cron/v3` + `WithChain(cron.Recover(...))` |
| Timezone | `TZ=Asia/Jakarta` di env var + `cron.WithLocation(wib)` di kode |
| Notifikasi | Arsitektur **function-based** — `pusher.NewSender(...)` menghasilkan `SendFunc` (closure) |
| Idempotency | UUID per batch, dipakai ulang di tiap retry untuk cegah notifikasi ganda |

---

## Gambaran Alur Baru

```
Cron 00:00 WIB
  → Ambil semua mother_profiles
  → Untuk tiap profil: cek last_menu_generate_date NULL atau >= 7 hari?
      → Ya → GenerateMenu(userID) → simpan menu → update last_menu_generate_date
              → goroutine: NotifyWeeklyMenuGenerated(send, motherUserID)
      → Tidak → skip

GET /nutrition/today (Flutter)
  → Menu ada? → return menu
  → Menu tidak ada?
      → last_menu_generate_date NULL atau >= 7 hari? → trigger lazy generate background → 202
      → Belum 7 hari? → 404

POST /menu/generate (tombol manual)
  → GenerateMenu(userID, time.Now() WIB)
  → goroutine: NotifyWeeklyMenuGenerated(send, motherUserID)
  → 201

User baru (CreateChild pertama kali)
  → goroutine: TriggerIfNeeded(userID) → generate karena NULL → update tanggal
```

---

## Proposed Changes

### 0. Dependency — Sudah Ada

File: [go.mod](file:///f:/Project/ProjectLomba/nusagizi_be/go.mod)

```
github.com/robfig/cron/v3 v3.0.1  ← sudah ada
```

---

### 1. Database Migration

#### [NEW] [000007_add_last_menu_generate_date.up.sql](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000007_add_last_menu_generate_date.up.sql)

```sql
ALTER TABLE mother_profiles
    ADD COLUMN last_menu_generate_date DATE;
```

#### [NEW] [000007_add_last_menu_generate_date.down.sql](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000007_add_last_menu_generate_date.down.sql)

```sql
ALTER TABLE mother_profiles
    DROP COLUMN last_menu_generate_date;
```

---

### 2. Config

#### [MODIFY] [internal/config/config.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/config/config.go)

Tambah 2 field ke struct [Config](file:///f:/Project/ProjectLomba/nusagizi_be/internal/config/config.go#10-44) dan [Load()](file:///f:/Project/ProjectLomba/nusagizi_be/internal/config/config.go#45-84):

```go
// OneSignal
OneSignalAppID  string  // env: ONESIGNAL_APP_ID
OneSignalAPIKey string  // env: ONESIGNAL_REST_API_KEY
```

`.env` / Railway environment variables yang dibutuhkan:

```env
ONESIGNAL_APP_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
ONESIGNAL_REST_API_KEY=os_v2_app_xxxxxxxxxx
TZ=Asia/Jakarta
```

---

### 3. Models

#### [NEW] `internal/models/notification.go`

Hanya struct data, tanpa logika, tanpa interface:

```go
package models

type Notif struct {
    Type  string            // deep link type untuk Flutter, mis. "WEEKLY_MENU_GENERATED"
    Title string
    Body  string
    Extra map[string]string // data tambahan opsional
}
```

---

### 4. Pusher Package

Package baru menggantikan `internal/notifier/` yang sudah ada.

#### [DELETE] `internal/notifier/types.go`
#### [DELETE] `internal/notifier/onesignal.go`

#### [NEW] `internal/pusher/onesignal.go`

```go
package pusher

import (
    "bytes"
    "context"
    "encoding/json"
    "fmt"
    "net/http"
    "time"

    "nusagizi_be/internal/models"
    "github.com/google/uuid"
)

const (
    endpoint  = "https://api.onesignal.com/notifications" // tanpa ?c=push
    batchSize = 2000
    maxRetry  = 3
)

// SendFunc adalah tipe function yang diterima oleh service layer.
type SendFunc func(ctx context.Context, userIDs []string, n models.Notif) error

// NewSender dipanggil sekali di main.go.
// Mengembalikan closure SendFunc yang sudah menyimpan kredensial dan http.Client.
func NewSender(appID, apiKey string) SendFunc {
    c := &http.Client{Timeout: 15 * time.Second}
    return func(ctx context.Context, userIDs []string, n models.Notif) error {
        if len(userIDs) == 0 || appID == "" || apiKey == "" {
            return nil
        }
        var firstErr error
        for _, batch := range chunk(userIDs, batchSize) {
            idemKey := newIdempotencyKey()          // satu key per batch
            if err := sendWithRetry(ctx, c, appID, apiKey, batch, n, idemKey); err != nil && firstErr == nil {
                firstErr = err
            }
        }
        return firstErr
    }
}

func sendWithRetry(ctx context.Context, c *http.Client, appID, apiKey string, ids []string, n models.Notif, idemKey string) error {
    var lastErr error
    for attempt := 0; attempt < maxRetry; attempt++ {
        if attempt > 0 {
            jeda := time.Duration(attempt*attempt) * time.Second // 1s, 4s
            select {
            case <-time.After(jeda):
            case <-ctx.Done():
                return ctx.Err()
            }
        }
        lastErr = post(ctx, c, appID, apiKey, ids, n, idemKey)
        if lastErr == nil {
            return nil
        }
        // Jangan retry untuk 4xx selain 429
        if isNonRetryable(lastErr) {
            return lastErr
        }
    }
    return lastErr
}

func post(ctx context.Context, c *http.Client, appID, apiKey string, ids []string, n models.Notif, idemKey string) error {
    data := map[string]string{"type": n.Type}
    for k, v := range n.Extra {
        data[k] = v
    }
    payload := map[string]any{
        "app_id":          appID,
        "target_channel":  "push",
        "include_aliases": map[string]any{"external_id": ids},
        "headings":        map[string]string{"en": n.Title, "id": n.Title},
        "contents":        map[string]string{"en": n.Body, "id": n.Body},
        "data":            data,
        "external_id":     idemKey, // idempotency key tingkat notifikasi
    }
    buf, err := json.Marshal(payload)
    if err != nil {
        return err
    }
    req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(buf))
    if err != nil {
        return err
    }
    req.Header.Set("Content-Type", "application/json")
    req.Header.Set("Authorization", "Key "+apiKey) // awalan "Key ", bukan "Basic"

    resp, err := c.Do(req)
    if err != nil {
        return err // error jaringan → retry
    }
    defer resp.Body.Close()

    if resp.StatusCode >= 300 {
        return &httpError{code: resp.StatusCode}
    }

    // Cek isi body — 2xx tidak otomatis sukses
    var body struct {
        ID     string   `json:"id"`
        Errors []string `json:"errors"`
    }
    if err := json.NewDecoder(resp.Body).Decode(&body); err == nil {
        if len(body.Errors) > 0 {
            return fmt.Errorf("onesignal errors: %v", body.Errors)
        }
    }
    return nil
}

type httpError struct{ code int }
func (e *httpError) Error() string { return fmt.Sprintf("onesignal: HTTP %d", e.code) }

func isNonRetryable(err error) bool {
    var he *httpError
    if errors.As(err, &he) {
        return he.code >= 400 && he.code < 500 && he.code != 429
    }
    return false
}

func chunk(s []string, size int) [][]string {
    var out [][]string
    for len(s) > size {
        out = append(out, s[:size])
        s = s[size:]
    }
    return append(out, s)
}

func newIdempotencyKey() string {
    return uuid.New().String()
}
```

---

### 5. Repository Layer

#### [MODIFY] [internal/repository/mother_profile_repository.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/mother_profile_repository.go)

Tambah struct dan 4 method baru:

```go
type MotherProfileCronRow struct {
    ID                   uuid.UUID
    UserID               string
    LastMenuGenerateDate *time.Time
}

// GetAllForCron — dipakai cron scheduler
func (r *MotherProfileRepository) GetAllForCron(ctx context.Context) ([]MotherProfileCronRow, error)
    // SELECT id, user_id, last_menu_generate_date FROM mother_profiles

// UpdateLastMenuGenerateDate — dipanggil HANYA saat generate berhasil
func (r *MotherProfileRepository) UpdateLastMenuGenerateDate(ctx context.Context, motherProfileID uuid.UUID, date time.Time) error
    // UPDATE mother_profiles SET last_menu_generate_date = $1, updated_at = now() WHERE id = $2

// GetLastMenuGenerateDateByUserID — dipakai lazy fallback
func (r *MotherProfileRepository) GetLastMenuGenerateDateByUserID(ctx context.Context, userID string) (*time.Time, error)
    // SELECT last_menu_generate_date FROM mother_profiles WHERE user_id = $1

// GetCaregiverUserIDsByMotherProfileID — dipakai saat kirim notifikasi ke pengasuh
func (r *MotherProfileRepository) GetCaregiverUserIDsByMotherProfileID(ctx context.Context, motherProfileID uuid.UUID) ([]string, error)
    // SELECT DISTINCT cp.user_id::text
    // FROM children c
    // JOIN caregiver_engagements ce ON ce.child_id = c.id AND ce.deleted_at IS NULL
    // JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
    // WHERE c.mother_profile_id = $1 AND c.deleted_at IS NULL
```

> [!IMPORTANT]
> Gunakan `AT TIME ZONE 'Asia/Jakarta'` untuk kolom `timestamptz`. Kolom `last_menu_generate_date` bertipe `DATE` — bandingkan langsung dengan `(now() AT TIME ZONE 'Asia/Jakarta')::date`.

#### [NEW] `internal/repository/notification_repository.go`

Package-level functions tanpa struct (sesuai kerangka §5):

```go
package repository

// UsersWithoutPhotoToday — untuk cron reminder foto (20:00 WIB)
// Mengembalikan user_id orang tua + pengasuh yang punya anak aktif
// namun tidak punya foto di tanggal hari ini (WIB).
func UsersWithoutPhotoToday(ctx context.Context, db *pgxpool.Pool) ([]string, error) {
    return queryIDs(ctx, db, `
        SELECT DISTINCT u.id::text
        FROM users u
        JOIN mother_profiles mp ON mp.user_id = u.id
        JOIN children c ON c.mother_profile_id = mp.id AND c.deleted_at IS NULL
        LEFT JOIN child_photos cp
            ON cp.child_id = c.id
            AND (cp.created_at AT TIME ZONE 'Asia/Jakarta')::date = (now() AT TIME ZONE 'Asia/Jakarta')::date
        WHERE cp.id IS NULL
    `)
}

// ParentsWithoutGrowthThisMonth — untuk cron reminder tumbuh (tgl 25, 09:00 WIB)
func ParentsWithoutGrowthThisMonth(ctx context.Context, db *pgxpool.Pool) ([]string, error) {
    return queryIDs(ctx, db, `
        SELECT DISTINCT u.id::text
        FROM users u
        JOIN mother_profiles mp ON mp.user_id = u.id
        JOIN children c ON c.mother_profile_id = mp.id AND c.deleted_at IS NULL
        LEFT JOIN child_growth_reports cgr
            ON cgr.child_id = c.id
            AND date_trunc('month', cgr.measured_at) = date_trunc('month', (now() AT TIME ZONE 'Asia/Jakarta')::date)
        WHERE cgr.id IS NULL
    `)
}

// ParentsDueForKPSP — untuk cron reminder KPSP (tiap Senin, 09:00 WIB)
// Orang tua dari anak aktif yang belum ada laporan perkembangan dalam 3 bulan terakhir.
func ParentsDueForKPSP(ctx context.Context, db *pgxpool.Pool) ([]string, error) {
    return queryIDs(ctx, db, `
        SELECT DISTINCT u.id::text
        FROM users u
        JOIN mother_profiles mp ON mp.user_id = u.id
        JOIN children c ON c.mother_profile_id = mp.id AND c.deleted_at IS NULL
        LEFT JOIN child_development_reports cdr
            ON cdr.child_id = c.id
            AND cdr.created_at >= now() - INTERVAL '3 months'
        WHERE cdr.id IS NULL
    `)
}

// queryIDs — helper privat
func queryIDs(ctx context.Context, db *pgxpool.Pool, query string, args ...any) ([]string, error) {
    rows, err := db.Query(ctx, query, args...)
    if err != nil { return nil, err }
    defer rows.Close()
    var ids []string
    for rows.Next() {
        var id string
        if err := rows.Scan(&id); err != nil { return nil, err }
        ids = append(ids, id)
    }
    return ids, rows.Err()
}
```

---

### 6. Service Layer

#### [MODIFY] [internal/services/menu_service.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/menu_service.go)

Setelah seluruh menu 7 hari berhasil disimpan, update `last_menu_generate_date`:

```go
// Di akhir GenerateMenu, setelah saveErrs kosong:
if err := s.motherRepo.UpdateLastMenuGenerateDate(ctx, motherProfileID, startDate); err != nil {
    slog.ErrorContext(ctx, "failed to update last_menu_generate_date", "error", err)
    // Non-fatal: menu sudah tersimpan, tanggal gagal update hanya menyebabkan generate ulang besok
}
```

#### [NEW] `internal/services/notification_service_fn.go`

Package-level functions, dependensi dikirim via parameter (sesuai kerangka §7):

```go
package services

import (
    "context"
    "nusagizi_be/internal/models"
    "nusagizi_be/internal/repository"
    "github.com/jackc/pgx/v5/pgxpool"
)

// SendFunc adalah tipe function pengirim yang diterima service dari pusher.
// Didefinisikan di sini agar service layer tidak import pusher (tidak circular).
type SendFunc func(ctx context.Context, userIDs []string, n models.Notif) error

// ───── Cron Jobs (dipanggil scheduler) ─────────────────────────────────────

func RemindNoPhoto(ctx context.Context, db *pgxpool.Pool, send SendFunc) error {
    ids, err := repository.UsersWithoutPhotoToday(ctx, db)
    if err != nil || len(ids) == 0 { return err }
    return send(ctx, ids, models.Notif{
        Type:  "NO_PHOTO_DAILY",
        Title: "Foto makan si kecil belum ada hari ini!",
        Body:  "Yuk, abadikan momen makannya agar nutrisinya terpantau.",
    })
}

func RemindNoGrowth(ctx context.Context, db *pgxpool.Pool, send SendFunc) error {
    ids, err := repository.ParentsWithoutGrowthThisMonth(ctx, db)
    if err != nil || len(ids) == 0 { return err }
    return send(ctx, ids, models.Notif{
        Type:  "NO_GROWTH_MONTHLY",
        Title: "Sudah catat tumbuh kembang si kecil bulan ini?",
        Body:  "Yuk, perbarui tinggi dan berat badannya.",
    })
}

func RemindNoKPSP(ctx context.Context, db *pgxpool.Pool, send SendFunc) error {
    ids, err := repository.ParentsDueForKPSP(ctx, db)
    if err != nil || len(ids) == 0 { return err }
    return send(ctx, ids, models.Notif{
        Type:  "NO_KPSP",
        Title: "Waktunya cek perkembangan si kecil!",
        Body:  "Kuesioner KPSP siap diisi untuk memantau tahap perkembangannya.",
    })
}

// ───── Event-based (dipanggil HTTP handler setelah commit) ──────────────────

// NotifyWeeklyMenuGenerated mengirim notifikasi ke ibu (motherUserID)
// dan seluruh pengasuh aktif yang terhubung dengan anak-anaknya.
func NotifyWeeklyMenuGenerated(
    ctx context.Context,
    motherRepo *repository.MotherProfileRepository,
    send SendFunc,
    motherUserID string,
) error {
    // 1. Notify mother
    _ = send(ctx, []string{motherUserID}, models.Notif{
        Type:  "WEEKLY_MENU_GENERATED",
        Title: "Menu minggu ini sudah siap!",
        Body:  "Menu makanan si kecil untuk 7 hari ke depan sudah selesai disiapkan.",
    })

    // 2. Notify caregivers
    motherProfileID, err := motherRepo.GetByUserID(ctx, motherUserID)
    if err != nil { return nil } // non-fatal

    caregiverIDs, err := motherRepo.GetCaregiverUserIDsByMotherProfileID(ctx, motherProfileID)
    if err != nil || len(caregiverIDs) == 0 { return nil }

    return send(ctx, caregiverIDs, models.Notif{
        Type:  "WEEKLY_MENU_GENERATED",
        Title: "Menu minggu ini sudah siap!",
        Body:  "Orang tua telah membuat menu baru untuk si kecil.",
    })
}
```

#### [NEW] `internal/services/cron_menu_service.go`

Mengorkestrasikan logika cron generate + lazy generation. Tidak lagi menyimpan `notifier.Client` — send dilakukan via function parameter di handler.

```go
package services

import (
    "context"
    "log/slog"
    "time"
    "nusagizi_be/internal/repository"
    "github.com/google/uuid"
)

type CronMenuService struct {
    menuService *MenuService
    motherRepo  *repository.MotherProfileRepository
}

func NewCronMenuService(
    menuService *MenuService,
    motherRepo *repository.MotherProfileRepository,
) *CronMenuService {
    return &CronMenuService{menuService: menuService, motherRepo: motherRepo}
}

func wibLocation() *time.Location {
    loc, err := time.LoadLocation("Asia/Jakarta")
    if err != nil { return time.FixedZone("WIB", 7*3600) }
    return loc
}

// RunDailyMenuCron dipanggil scheduler setiap 00:00 WIB.
// Iterasi semua mother_profiles; untuk yang eligible, generate menu dan
// kirim notifikasi via goroutine terpisah menggunakan send yang dikirim dari scheduler.
func (s *CronMenuService) RunDailyMenuCron(ctx context.Context, send SendFunc) error {
    wib := wibLocation()
    today := time.Now().In(wib).Truncate(24 * time.Hour)

    profiles, err := s.motherRepo.GetAllForCron(ctx)
    if err != nil {
        return fmt.Errorf("GetAllForCron: %w", err)
    }

    for _, p := range profiles {
        eligible := p.LastMenuGenerateDate == nil ||
            today.Sub(*p.LastMenuGenerateDate) >= 7*24*time.Hour

        if !eligible { continue }

        slog.InfoContext(ctx, "cron: triggering menu gen", "user_id", p.UserID)
        if err := s.menuService.GenerateMenu(ctx, p.UserID, today); err != nil {
            slog.ErrorContext(ctx, "cron: menu gen failed", "user_id", p.UserID, "error", err)
            continue
        }

        // Notifikasi setelah commit — goroutine, context.Background()
        uID := p.UserID
        go func() {
            nCtx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
            defer cancel()
            _ = NotifyWeeklyMenuGenerated(nCtx, s.motherRepo, send, uID)
        }()
    }
    return nil
}

// TriggerIfNeeded adalah lazy fallback untuk GET /nutrition/today.
// Jika eligible, generate di goroutine background dan return true.
func (s *CronMenuService) TriggerIfNeeded(ctx context.Context, userID string, send SendFunc) (bool, error) {
    lastDate, err := s.motherRepo.GetLastMenuGenerateDateByUserID(ctx, userID)
    if err != nil { return false, err }

    wib := wibLocation()
    today := time.Now().In(wib).Truncate(24 * time.Hour)
    eligible := lastDate == nil || today.Sub(*lastDate) >= 7*24*time.Hour
    if !eligible { return false, nil }

    go func() {
        bgCtx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
        defer cancel()
        slog.InfoContext(bgCtx, "lazy gen: triggering", "user_id", userID)
        if err := s.menuService.GenerateMenu(bgCtx, userID, today); err != nil {
            slog.ErrorContext(bgCtx, "lazy gen: failed", "user_id", userID, "error", err)
            return
        }
        _ = NotifyWeeklyMenuGenerated(bgCtx, s.motherRepo, send, userID)
    }()

    return true, nil
}
```

> [!IMPORTANT]
> `RunDailyMenuCron` dan `TriggerIfNeeded` sekarang menerima `send SendFunc` sebagai parameter, bukan field struct. Ini sesuai pendekatan function dari kerangka.

#### [MODIFY] [internal/services/child_service.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/child_service.go)

Setelah `repo.Create` berhasil, trigger lazy generation sebagai onboarding trigger:

```go
// Di CreateChild, setelah childID berhasil dibuat:
if s.cronMenuSvc != nil && s.send != nil {
    go func() {
        _, _ = s.cronMenuSvc.TriggerIfNeeded(context.Background(), userID, s.send)
    }()
}
```

Tambah field `cronMenuSvc *CronMenuService` dan `send SendFunc` ke `ChildService`, dengan setter method `SetCronDeps(svc *CronMenuService, send SendFunc)`.

---

### 7. Scheduler

#### [NEW] `internal/scheduler/scheduler.go`

```go
package scheduler

import (
    "context"
    "log/slog"
    "time"

    _ "time/tzdata" // embed timezone database ke binary

    "nusagizi_be/internal/services"
    "github.com/jackc/pgx/v5/pgxpool"
    "github.com/robfig/cron/v3"
)

type Scheduler struct {
    c    *cron.Cron
    pool *pgxpool.Pool
    send services.SendFunc
    menu *services.CronMenuService
}

// New membuat dan mendaftarkan semua cron job.
// Mengembalikan error jika ada ekspresi cron yang tidak valid — app HARUS gagal start.
func New(pool *pgxpool.Pool, send services.SendFunc, menuSvc *services.CronMenuService) (*Scheduler, error) {
    wib, err := time.LoadLocation("Asia/Jakarta")
    if err != nil { wib = time.FixedZone("WIB", 7*3600) }

    c := cron.New(
        cron.WithLocation(wib),
        cron.WithChain(cron.Recover(cron.DiscardLogger)), // cegah panic matikan server
    )

    s := &Scheduler{c: c, pool: pool, send: send, menu: menuSvc}

    jobs := []struct {
        spec string
        fn   func(ctx context.Context) error
        name string
    }{
        {
            "0 0 * * *",   // 00:00 WIB
            func(ctx context.Context) error { return s.menu.RunDailyMenuCron(ctx, s.send) },
            "cron_weekly_menu",
        },
        {
            "0 20 * * *",  // 20:00 WIB
            func(ctx context.Context) error { return services.RemindNoPhoto(ctx, pool, send) },
            "remind_no_photo",
        },
        {
            "0 9 25 * *",  // tanggal 25, 09:00 WIB
            func(ctx context.Context) error { return services.RemindNoGrowth(ctx, pool, send) },
            "remind_no_growth",
        },
        {
            "0 9 * * 1",   // setiap Senin, 09:00 WIB
            func(ctx context.Context) error { return services.RemindNoKPSP(ctx, pool, send) },
            "remind_no_kpsp",
        },
    }

    for _, j := range jobs {
        name := j.name
        fn := j.fn
        if _, err := c.AddFunc(j.spec, wrap(name, fn)); err != nil {
            return nil, fmt.Errorf("invalid cron expr for %s: %w", name, err)
        }
    }

    return s, nil
}

func (s *Scheduler) Start() {
    s.c.Start()
    slog.Info("cron scheduler started", "timezone", "Asia/Jakarta")
}

// Stop menunggu semua job yang sedang berjalan selesai sebelum return.
func (s *Scheduler) Stop() {
    <-s.c.Stop().Done()
    slog.Info("cron scheduler stopped gracefully")
}

// wrap membungkus job dengan context timeout 10 menit dan logging.
func wrap(name string, fn func(ctx context.Context) error) func() {
    return func() {
        ctx, cancel := context.WithTimeout(context.Background(), 10*time.Minute)
        defer cancel()
        slog.Info("cron job started", "job", name)
        if err := fn(ctx); err != nil {
            slog.Error("cron job failed", "job", name, "error", err)
            return
        }
        slog.Info("cron job done", "job", name)
    }
}
```

> [!NOTE]
> `cron.WithChain(cron.Recover(...))` dipasang eksplisit karena dokumentasi v3 tidak konsisten soal default recover. Panic di 1 job tidak boleh mematikan HTTP server.

---

### 8. Handler Layer

#### [MODIFY] [internal/handlers/menu_handler.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/menu_handler.go)

```go
type MenuHandler struct {
    menuService *services.MenuService
    motherRepo  *repository.MotherProfileRepository
    send        services.SendFunc
}

func NewMenuHandler(menuService *services.MenuService, motherRepo *repository.MotherProfileRepository, send services.SendFunc) *MenuHandler {
    return &MenuHandler{menuService: menuService, motherRepo: motherRepo, send: send}
}

func (h *MenuHandler) GenerateMenu(c *gin.Context) {
    // ... ambil user dari context ...

    wib, _ := time.LoadLocation("Asia/Jakarta")
    startDate := time.Now().In(wib).Truncate(24 * time.Hour)

    if err := h.menuService.GenerateMenu(c.Request.Context(), requester.ID, startDate); err != nil {
        // ... error handling ...
        return
    }

    // Notifikasi setelah commit — goroutine, context.Background()
    uID := requester.ID
    send := h.send
    motherRepo := h.motherRepo
    go func() {
        ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
        defer cancel()
        _ = services.NotifyWeeklyMenuGenerated(ctx, motherRepo, send, uID)
    }()

    c.JSON(http.StatusCreated, gin.H{"status": "created", "message": "7 hari menu berhasil di-generate"})
}
```

#### [MODIFY] [internal/handlers/child_nutrition_handler.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go) — `GetTodayNutritionReport`

```go
type ChildNutritionHandler struct {
    service         *services.ChildNutritionService
    cronMenuService *services.CronMenuService
    send            services.SendFunc
}

func NewChildNutritionHandler(
    service *services.ChildNutritionService,
    cronMenuService *services.CronMenuService,
    send services.SendFunc,
) *ChildNutritionHandler { ... }
```

Lazy fallback di `GetTodayNutritionReport`, sebelum return `NOT_FOUND`:

```go
if strings.Contains(err.Error(), "not found") || errors.Is(err, repository.ErrNotFound) {
    if h.cronMenuService != nil {
        isGenerating, _ := h.cronMenuService.TriggerIfNeeded(c.Request.Context(), requester.ID, h.send)
        if isGenerating {
            c.JSON(http.StatusAccepted, gin.H{
                "status":  "generating",
                "message": "menu sedang disiapkan oleh server",
            })
            return
        }
    }
    c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", ...}})
    return
}
```

---

### 9. Wiring di `main.go`

#### [MODIFY] [cmd/api/main.go](file:///f:/Project/ProjectLomba/nusagizi_be/cmd/api/main.go)

```go
import (
    "net/http"
    "os"
    "os/signal"
    "syscall"
    "time"
    _ "time/tzdata"

    "nusagizi_be/internal/pusher"
    "nusagizi_be/internal/scheduler"
    "nusagizi_be/internal/services"
    // ...
)

func main() {
    // ... setup cfg, pool, auth ...

    // Notifier closure — dibuat sekali, dikirim lewat parameter
    send := pusher.NewSender(cfg.OneSignalAppID, cfg.OneSignalAPIKey)

    // Services
    menuSvc := services.NewMenuService(cfg, menuRepo, motherRepo, childRepo, childNutriRepo)
    cronMenuSvc := services.NewCronMenuService(menuSvc, motherRepo)
    childSvc.SetCronDeps(cronMenuSvc, send)

    // Scheduler — gagal start jika ekspresi cron invalif
    sch, err := scheduler.New(pool, send, cronMenuSvc)
    if err != nil {
        log.Fatal("Failed to create cron scheduler:", err)
    }
    sch.Start()

    // Handlers
    menuHandler := handlers.NewMenuHandler(menuSvc, motherRepo, send)
    childNutriHandler := handlers.NewChildNutritionHandler(childNutriSvc, cronMenuSvc, send)
    // ...

    // HTTP Server
    srv := &http.Server{Addr: ":" + cfg.Port, Handler: router}
    go func() {
        if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
            log.Fatal(err)
        }
    }()

    // Graceful shutdown
    quit := make(chan os.Signal, 1)
    signal.Notify(quit, os.Interrupt, syscall.SIGTERM)
    <-quit

    sch.Stop() // tunggu job yang sedang berjalan selesai
    ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
    defer cancel()
    srv.Shutdown(ctx)
}
```

---

### 10. Flutter — Yang Dihapus

Ini scope Flutter, bukan backend. Dicatat di sini untuk kelengkapan:

| Yang Dihapus | File |
|---|---|
| `MidnightSyncCubit` | `midnight_sync_cubit.dart` |
| `MidnightSyncEntity` | entity terkait |
| Timer tengah malam | bagian dari cubit |
| `AppLifecycleListener` untuk cek generate | `nutrition_page.dart` |
| Logika `_checkAndGenerate()` | `nutrition_page.dart` |

Yang **tidak berubah** di Flutter: `fetchNutritionToday`, layar loading, tombol Generate Manual.

---

## Checklist dari Kerangka

- [ ] `models.Notif` hanya struct, tanpa interface/logika
- [ ] Tidak ada SQL di service atau handler
- [ ] Tidak ada HTTP OneSignal di service — hanya via `SendFunc` param
- [ ] `AddFunc` error selalu dicek — app gagal start jika ekspresi salah
- [ ] Notifikasi event dipanggil setelah commit, di goroutine, `context.Background()`
- [ ] Idempotency key dibuat sekali per batch, dipakai ulang di setiap retry
- [ ] Retry hanya untuk error jaringan, `429`, `5xx` — `4xx` lain tidak di-retry
- [ ] Isi response body OneSignal (field `id` dan `errors`) diperiksa
- [ ] `_ "time/tzdata"` diimport agar timezone tersedia di binary tanpa tzdata OS
- [ ] `cron.WithChain(cron.Recover(...))` dipasang eksplisit

---

## Verification Plan

| # | Langkah | Expected |
|---|---|---|
| 1 | Jalankan migration `000007` | `SELECT last_menu_generate_date FROM mother_profiles` — kolom ada, nilai `NULL` |
| 2 | `go build ./...` | 0 error |
| 3 | `POST /menu/generate` tanpa body | `201`, menu tersimpan, `last_menu_generate_date` terisi |
| 4 | `GET /nutrition/today` saat menu kosong + eligible (NULL) | `202 {"status":"generating"}` |
| 5 | `GET /nutrition/today` saat menu kosong + tidak eligible (< 7 hari) | `404 NOT_FOUND` |
| 6 | Ubah cron `0 0 * * *` → `* * * * *` sementara, tunggu 1 menit | `last_menu_generate_date` terisi, log `cron job done` |
| 7 | Kirim notif ke `external_id` acak | Verifikasi format field `errors` di response OneSignal |
| 8 | Restart server saat cron sedang berjalan | Log `cron scheduler stopped gracefully` setelah job selesai |
| 9 | Onboarding anak baru | `last_menu_generate_date` terisi dalam beberapa detik |
