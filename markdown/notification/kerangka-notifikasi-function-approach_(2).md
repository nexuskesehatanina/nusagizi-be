# Kerangka Notifikasi (Golang + OneSignal SDK): Pendekatan Function

Layer: **handler → service → repository**, ditambah **pusher** (pembungkus SDK OneSignal) dan **models** (struct data).

Batasan: single container, tanpa lock, tanpa logging/tabel log.
Dokumen ini hanya kerangka: struktur folder, tanggung jawab tiap layer, signature function, dan alur.

**Revisi besar:** pengiriman ke OneSignal kini memakai SDK resmi `github.com/OneSignal/onesignal-go-api/v5`, bukan `net/http` langsung. Bagian lain (cron v3, idempotency, penanganan respons) tetap mengikuti dokumentasi resmi. Hal yang belum terverifikasi dikumpulkan di bagian 13.

---

## 1. Apa yang Dimaksud Pendekatan Function

Tidak ada struct pembungkus dengan method (`type XService struct`). Yang ada:

- **Package-level function**, misalnya `repository.UsersWithoutPhotoToday(ctx, db)`
- **Dependensi dikirim lewat parameter** (`db`, fungsi pengirim), bukan disimpan di field struct
- **Closure** dipakai untuk menyiapkan dependensi sekali (klien SDK OneSignal), lalu mengembalikan function siap pakai
- **Tidak ada interface** di paket `models`. Folder `models` hanya berisi struct data

### Dependensi dan versi

```bash
go get github.com/robfig/cron/v3
go get github.com/OneSignal/onesignal-go-api/v5
go get github.com/google/uuid        # untuk idempotency key (UUID)
```

```go
import (
	"github.com/robfig/cron/v3"                          // wajib dengan /v3
	onesignal "github.com/OneSignal/onesignal-go-api/v5" // wajib dengan /v5
)
```

| Hal | Keterangan |
|---|---|
| `robfig/cron/v3` | Wajib memakai `/v3`. Tanpa itu Anda mendapat v1.2.0 yang formatnya berbeda (6 field, detik wajib) dan tidak punya `WithLocation` |
| `onesignal-go-api/v5` | SDK resmi OneSignal, digenerate dari spesifikasi OpenAPI. Cek registry untuk versi terbaru dan kunci versinya di `go.mod` |
| `google/uuid` | Untuk membuat `idempotency_key` (format UUID). Boleh diganti pembuat UUID lain |
| Go 1.22+ | Dibutuhkan untuk pola route `"POST /photos"` di `http.ServeMux` |

---

## 2. Layer dan Tanggung Jawab

```
┌────────────────────────────────────────────────────────────┐
│ HANDLER                                                    │
│   • handler/http  → pemicu event-based                     │
│   • handler/cron  → pemicu jadwal                          │
│   Hanya menerima pemicu dan memanggil function service     │
└───────────────────────────┬────────────────────────────────┘
                            ▼
┌────────────────────────────────────────────────────────────┐
│ SERVICE                                                    │
│   Function logika bisnis: memilih penerima, menyusun Notif │
│   Memanggil function repository dan function pengirim      │
└───────────────┬─────────────────────────┬──────────────────┘
                ▼                         ▼
┌──────────────────────────┐   ┌─────────────────────────────┐
│ REPOSITORY               │   │ PUSHER                      │
│   Function berisi SQL    │   │   Membungkus SDK OneSignal  │
│   Mengembalikan []userID │   │   Batching, retry, cek hasil│
└──────────────┬───────────┘   └──────────────┬──────────────┘
               ▼                              ▼
          PostgreSQL            onesignal-go-api/v5 → OneSignal REST API
```

| Layer | Boleh | Tidak boleh |
|---|---|---|
| Handler | Parsing request, memanggil service, dijadwalkan cron | SQL, menyusun teks notifikasi |
| Service | Aturan bisnis, memilih penerima, menyusun `Notif` | Menulis SQL, meng-import SDK OneSignal |
| Repository | SQL, scan hasil | Logika bisnis, memanggil OneSignal |
| Pusher | Memakai SDK OneSignal, retry, idempotency, cek respons | Tahu soal DB atau aturan bisnis |
| Models | Definisi struct | Logika, SQL, import paket lain |

**Aturan penting:** hanya paket `pusher` yang meng-import SDK OneSignal. Tipe SDK (`onesignal.Notification`, dan seterusnya) tidak boleh bocor ke service atau handler. Service hanya mengenal `models.Notif`. Dengan begitu, mengganti SDK atau OneSignal nanti hanya menyentuh satu paket.

---

## 3. Struktur Folder

```
backend/
├── cmd/api/
│   └── main.go                       # wiring dependensi + start HTTP & cron
├── internal/
│   ├── models/
│   │   └── notification.go           # struct Notif
│   ├── handler/
│   │   ├── http/
│   │   │   ├── photo.go              # POST /photos
│   │   │   ├── checklist.go          # PUT  /meal-checklist
│   │   │   └── menu.go               # POST /menus/generate
│   │   └── cron/
│   │       └── scheduler.go          # daftar jadwal, memanggil service
│   ├── service/
│   │   └── notification.go           # function logika notifikasi
│   ├── repository/
│   │   └── notification.go           # function query SQL
│   └── pusher/
│       └── onesignal.go              # pembungkus SDK onesignal-go-api
```

Nama paket: `models`, `httphandler` dan `cronhandler` (agar tidak bentrok dengan `net/http` dan `robfig/cron`), `service`, `repository`, `pusher`.

---

## 4. Models

```go
package models

type Notif struct {
	Type  string            // untuk deep link di Flutter, mis. "NO_PHOTO_DAILY"
	Title string
	Body  string
	Extra map[string]string // data tambahan, mis. child_id
}
```

Hanya struct data, tanpa tag ORM, tanpa interface, dan tanpa tipe dari SDK.

---

## 5. Repository

Satu function = satu query. Dependensi `db` dikirim lewat parameter.

```go
package repository

// Cron: mengembalikan daftar users.id
func UsersWithoutPhotoToday(ctx context.Context, db *sql.DB) ([]string, error)
func ParentsWithoutGrowthThisMonth(ctx context.Context, db *sql.DB) ([]string, error)
func ParentsDueForKPSP(ctx context.Context, db *sql.DB) ([]string, error)

// Event
func GetParentID(ctx context.Context, db *sql.DB, childID string) (string, error)
func GetCaregiverID(ctx context.Context, db *sql.DB, childID string) (string, error)

// helper privat (huruf kecil)
func queryIDs(ctx context.Context, db *sql.DB, query string, args ...any) ([]string, error)
```

Pemetaan query:

| Function | Logika query (ringkas) |
|---|---|
| `UsersWithoutPhotoToday` | Orang tua + pengasuh dari anak aktif yang tidak punya foto di tanggal hari ini (WIB) |
| `ParentsWithoutGrowthThisMonth` | Orang tua dari anak aktif tanpa record tumbuh di bulan ini |
| `ParentsDueForKPSP` | Orang tua dari anak aktif yang usianya (bulan) termasuk jadwal KPSP dan belum punya hasil periode itu |
| `GetParentID` / `GetCaregiverID` | Ambil `parent_id` / `caregiver_id` dari tabel `children` |

Gunakan `AT TIME ZONE 'Asia/Jakarta'` di semua query yang membandingkan tanggal, **hanya untuk kolom `timestamptz`**. Jika kolomnya bertipe `date` (misalnya `photo_date`), bandingkan langsung dengan `(now() AT TIME ZONE 'Asia/Jakarta')::date` tanpa `AT TIME ZONE` pada kolomnya. Nama tabel dan kolom di dokumen ini adalah asumsi, sesuaikan dengan skema Anda.

---

## 6. Pusher (Pembungkus SDK)

Pusher menerjemahkan `models.Notif` menjadi request SDK, lalu menangani semua hal yang **tidak** ditangani SDK: batching, retry, idempotency, dan pengecekan hasil. Klien SDK dibuat sekali di dalam closure.

```go
package pusher

import (
	onesignal "github.com/OneSignal/onesignal-go-api/v5"
)

const (
	batchSize   = 2000 // maks. alias per request
	maxAttempts = 3
)

// Dipanggil sekali di main.go. Mengembalikan function pengirim siap pakai.
func NewSender(appID, apiKey string) func(ctx context.Context, userIDs []string, n models.Notif) error

// helper privat
func sendBatch(ctx context.Context, api *onesignal.APIClient, appID, apiKey string, ids []string, n models.Notif) error
func buildNotification(appID string, ids []string, n models.Notif, idemKey string) onesignal.Notification
func attempt(ctx context.Context, api *onesignal.APIClient, apiKey string, notif onesignal.Notification) (id string, httpResp *http.Response, err error)
func classify(httpResp *http.Response, err error) (action outcome, wait time.Duration)
func chunk(ids []string, size int) [][]string
func newIdempotencyKey() string // uuid.NewString()
```

### 6.1 Menyiapkan klien (sekali, di `NewSender`)

```go
api := onesignal.NewAPIClient(onesignal.NewConfiguration())
```

Atur HTTP client dengan timeout di konfigurasi (lihat bagian 13, perlu diverifikasi nama field-nya di SDK).

### 6.2 Membangun request (`buildNotification`)

Pola dari dokumentasi resmi SDK Go, dengan field yang kita butuhkan:

```go
notif := *onesignal.NewNotification(appID)
notif.SetTargetChannel("push")
notif.SetIncludeAliases(map[string][]string{"external_id": ids}) // sesuai contoh resmi
notif.SetHeadings(onesignal.LanguageStringMap{En: onesignal.PtrString(n.Title)})
notif.SetContents(onesignal.LanguageStringMap{En: onesignal.PtrString(n.Body)})
notif.SetData(...)             // {"type": n.Type, ...n.Extra} ← cek tipe di docs SDK
notif.SetIdempotencyKey(key)   // sesuai contoh resmi; nama lamanya external_id
```

| Field | Isi |
|---|---|
| `target_channel` | `"push"` (wajib saat memakai alias) |
| `include_aliases` | `{"external_id": [<users.id>, ...]}`, maks. 2000 per request |
| `headings` / `contents` | Judul dan isi. Bahasa `en` adalah yang wajib |
| `data` | `type` + `Extra`, dibaca Flutter untuk deep link |
| idempotency key | UUID per batch, **bukan** `external_id` milik user |

### 6.3 Memanggil SDK (`attempt`)

```go
authCtx := context.WithValue(ctx, onesignal.RestApiKey, apiKey)

resp, httpResp, err := api.DefaultApi.
	CreateNotification(authCtx).
	Notification(notif).
	Execute()
```

Header `Authorization` dipasang SDK lewat `authCtx`, jadi tidak perlu disusun manual. `httpResp` berisi status dan header (dibutuhkan untuk `Retry-After`).

### 6.4 Perilaku function pengirim

1. Pecah daftar user ke batch (maks. 2000).
2. Per batch, buat idempotency key **sekali**, lalu pakai nilai yang sama di setiap percobaan.
3. Panggil SDK, lalu klasifikasikan hasilnya:

| Hasil | Tindakan |
|---|---|
| Sukses (tanpa error), `id` terisi, tanpa `errors` | Selesai |
| Sukses (HTTP 200), `id` terisi, tetapi `errors` berisi objek (mis. `invalid_aliases`) | **Berhasil sebagian.** Notifikasi tetap terkirim, sebagian penerima dilewati. Jangan di-retry dan jangan dihitung gagal. Kembalikan sebagai peringatan (`warnings`) agar bisa diperiksa |
| Sukses (HTTP 200) tetapi `id` kosong (`errors` berisi array string) | **Gagal, jangan di-retry** (tidak ada penerima yang cocok). Contohnya "All included players are not subscribed" |
| `429` | Tunggu selama header `Retry-After`, lalu coba lagi |
| `503` | Retry. Jika ada header `Retry-After`, hormati; jika tidak, pakai exponential backoff. Header ini opsional dan bisa kosong jika 503 berasal dari proxy |
| Error jaringan/timeout atau `5xx` lain | Retry dengan exponential backoff |
| `403` | Gagal permanen, jangan di-retry (API key tidak berhak untuk app ini, atau fitur tidak tersedia di plan) |
| `409` | **Tidak terdokumentasi** di halaman referensi Create message. Jika muncul, anggap kemungkinan sudah diproses dan jangan dihitung gagal. Untuk request duplikat, dokumentasi menyebut respons berupa hasil request asli (200) dengan header `Idempotent-Replayed: true` |
| `4xx` lain (key salah, payload salah) | Gagal, jangan di-retry |

Catatan: `GetErrors()` di SDK Go bertipe `interface{}` karena field-nya polimorfik (array string saat `id` kosong, objek saat berhasil sebagian). Periksa `GetId()` lebih dulu, baru baca `errors`.

4. Maksimal 3 percobaan per batch, dengan idempotency key yang sama.
5. Lanjut ke batch berikutnya meskipun satu batch gagal, lalu kembalikan error pertama.
6. Setiap percobaan memakai context ber-timeout.

### 6.5 Yang tidak dilakukan SDK

SDK hanya membungkus request dan respons. Yang tetap menjadi tugas pusher: batching, retry dan backoff, idempotency key, membaca `Retry-After`, dan pengecekan `id` serta `errors` pada respons 200 (`id` kosong = gagal, `id` terisi dengan `errors` = berhasil sebagian).

---

## 7. Service

Service mendefinisikan tipe function pengirim yang ia butuhkan, lalu menerimanya lewat parameter. Service **tidak** mengenal SDK.

```go
package service

// Tipe function pengirim; pusher.NewSender mengembalikan function dengan bentuk ini
type SendFunc func(ctx context.Context, userIDs []string, n models.Notif) error

// Dipanggil cron handler
func RemindNoPhoto(ctx context.Context, db *sql.DB, send SendFunc) error
func RemindNoGrowth(ctx context.Context, db *sql.DB, send SendFunc) error
func RemindNoKPSP(ctx context.Context, db *sql.DB, send SendFunc) error

// Dipanggil HTTP handler (setelah operasi utama sukses)
func NotifyPhotoUploaded(ctx context.Context, db *sql.DB, send SendFunc, childID string) error
func NotifyMealChecklistUpdated(ctx context.Context, db *sql.DB, send SendFunc, childID string) error
func NotifyWeeklyMenuGenerated(ctx context.Context, db *sql.DB, send SendFunc, childID string) error
```

Pola function cron:

```
1. ids := repository.<Query>(ctx, db)
2. jika kosong → return
3. send(ctx, ids, models.Notif{Type, Title, Body})
```

Pola function event:

```
1. targetID := repository.GetParentID / GetCaregiverID(ctx, db, childID)
2. send(ctx, []string{targetID}, models.Notif{Type, Title, Body, Extra})
```

Isi notifikasi:

| Function | Penerima | `Type` |
|---|---|---|
| `RemindNoPhoto` | Orang tua + pengasuh | `NO_PHOTO_DAILY` |
| `RemindNoGrowth` | Orang tua | `NO_GROWTH_MONTHLY` |
| `RemindNoKPSP` | Orang tua | `NO_KPSP` |
| `NotifyPhotoUploaded` | Orang tua | `PHOTO_UPLOADED` |
| `NotifyMealChecklistUpdated` | Pengasuh | `MEAL_CHECKLIST_UPDATED` |
| `NotifyWeeklyMenuGenerated` | Pengasuh | `WEEKLY_MENU_GENERATED` |

---

## 8. Handler

### 8.1 HTTP handler (event-based)

Handler dibuat lewat function pembangun (closure) yang menerima dependensi, lalu mengembalikan `http.HandlerFunc`.

```go
package httphandler

func UploadPhoto(db *sql.DB, send service.SendFunc) http.HandlerFunc
func UpdateMealChecklist(db *sql.DB, send service.SendFunc) http.HandlerFunc
func GenerateWeeklyMenu(db *sql.DB, send service.SendFunc) http.HandlerFunc
```

Alur `UploadPhoto`:

```
1. simpan foto (fitur foto yang sudah ada), commit
2. balas 201 ke pengasuh
3. go service.NotifyPhotoUploaded(context.Background() + timeout, db, send, childID)
```

Aturan: notifikasi dipanggil **setelah commit**, di goroutine, dengan `context.Background()` (bukan `r.Context()`).

| Handler | Endpoint | Memanggil |
|---|---|---|
| `UploadPhoto` | `POST /photos` | `service.NotifyPhotoUploaded` |
| `UpdateMealChecklist` | `PUT /meal-checklist` | `service.NotifyMealChecklistUpdated` |
| `GenerateWeeklyMenu` | `POST /menus/generate` | `service.NotifyWeeklyMenuGenerated` |

### 8.2 Cron handler (jadwal)

```go
package cronhandler

// Membuat scheduler (zona Asia/Jakarta, Recover terpasang), belum dijalankan.
// Mengembalikan error jika ada ekspresi cron yang tidak valid.
func New(db *sql.DB, send service.SendFunc) (*cron.Cron, error)

// helper privat: hanya membungkus job dengan context timeout 10 menit
func wrap(fn func(ctx context.Context) error) func()
```

Pembuatan instance di dalam `New`:

```go
c := cron.New(
	cron.WithLocation(wib),                          // wib = time.LoadLocation("Asia/Jakarta")
	cron.WithChain(cron.Recover(cron.DiscardLogger)), // ganti DefaultLogger jika ingin panic tercatat
)
```

Pendaftaran job, **dengan pengecekan error** (`AddFunc` di v3 mengembalikan `(EntryID, error)`; ekspresi yang salah tidak akan berjalan diam-diam):

```go
jobs := []struct {
	spec string
	fn   func(ctx context.Context) error
}{
	{"0 20 * * *", func(ctx context.Context) error { return service.RemindNoPhoto(ctx, db, send) }},
	{"0 9 25 * *", func(ctx context.Context) error { return service.RemindNoGrowth(ctx, db, send) }},
	{"0 9 * * 1",  func(ctx context.Context) error { return service.RemindNoKPSP(ctx, db, send) }},
}

for _, j := range jobs {
	if _, err := c.AddFunc(j.spec, wrap(j.fn)); err != nil {
		return nil, err
	}
}
return c, nil
```

| Cron expr | Memanggil |
|---|---|
| `0 20 * * *` (tiap hari 20:00 WIB) | `service.RemindNoPhoto` |
| `0 9 25 * *` (tanggal 25, 09:00 WIB) | `service.RemindNoGrowth` |
| `0 9 * * 1` (tiap Senin 09:00 WIB) | `service.RemindNoKPSP` |

KPSP dijadwalkan mingguan, bukan harian, karena tanpa tabel log pengingat harian akan terkirim berulang.

**Mengapa `Recover` dipasang:** panic di goroutine yang tidak di-recover mematikan seluruh proses, termasuk HTTP server. Dokumentasi v3 tidak konsisten soal apakah panic di-recover secara default, jadi dipasang eksplisit.

**Mengapa tanpa `SkipIfStillRunning`:** jarak antar jadwal job yang sama minimal 24 jam, sedangkan setiap job dibatasi context timeout 10 menit. Satu job tidak mungkin masih berjalan saat jadwal berikutnya tiba.

---

## 9. Wiring di `main.go`

```go
db   := sql.Open(...)

send := pusher.NewSender(appID, apiKey)          // closure pengirim (membungkus SDK)

c, _ := cronhandler.New(db, send)                // handler (cron)
c.Start()

mux.HandleFunc("POST /photos", httphandler.UploadPhoto(db, send))
mux.HandleFunc("PUT /meal-checklist", httphandler.UpdateMealChecklist(db, send))
mux.HandleFunc("POST /menus/generate", httphandler.GenerateWeeklyMenu(db, send))
// jalankan server

// tunggu SIGTERM → <-c.Stop().Done() → server.Shutdown()
```

Seluruh dependensi (`db`, `send`) dibuat di `main.go` lalu dikirim ke bawah lewat parameter.

Catatan:

- `cronhandler.New` mengembalikan error. Jika ada ekspresi cron yang salah, aplikasi sebaiknya gagal start, bukan berjalan tanpa job.
- `<-c.Stop().Done()` (v3) menunggu job yang sedang berjalan selesai sebelum `server.Shutdown()`.
- Pola route `"POST /photos"` membutuhkan Go 1.22 atau lebih baru.
- App ID dan REST API key dibaca dari environment variable, bukan ditulis di kode.

---

## 10. Alur Lengkap

**Cron (contoh: foto harian)**

```
Tick 20:00 WIB
  → cron handler: wrap(service.RemindNoPhoto)
  → service: repository.UsersWithoutPhotoToday(ctx, db)
  → service: send(ctx, ids, Notif{NO_PHOTO_DAILY})
  → pusher: batch → SDK CreateNotification (idempotency key sama di tiap retry, maks. 3x)
  → pusher: klasifikasi hasil (status, Retry-After, id kosong, errors)
  → OneSignal → FCM/APNs → HP
```

**Event (contoh: pengasuh upload foto)**

```
POST /photos
  → http handler: simpan foto → commit → balas 201
  → goroutine: service.NotifyPhotoUploaded(db, send, childID)
  → service: repository.GetParentID(ctx, db, childID)
  → service: send(ctx, []string{parentID}, Notif{PHOTO_UPLOADED})
  → pusher → SDK → OneSignal → HP orang tua
```

---

## 11. Strategi Testing

| Layer | Cara uji | Catatan |
|---|---|---|
| Service | Kirim `send` palsu (function biasa yang merekam argumen) | `db` tetap dibutuhkan: pakai Postgres uji atau `sqlmock` |
| Repository | Integration test dengan Postgres uji | Testcontainers atau DB lokal |
| Pusher | Arahkan klien SDK ke server uji (`httptest.Server`) atau ganti transport HTTP-nya | Cek cara mengatur host/HTTP client di `Configuration` SDK (lihat bagian 13). Uji: retry memakai idempotency key yang sama, `429` menghormati `Retry-After`, `4xx` tidak di-retry, respons 200 dengan `id` kosong dianggap gagal, respons 200 dengan `id` terisi dan `errors` objek dianggap berhasil sebagian (tidak di-retry), `403` tidak di-retry |
| Handler | `httptest.NewRecorder` | Dengan `send` palsu |

---

## 12. Trade-off

### Pendekatan function

| Kelebihan | Kekurangan |
|---|---|
| Lebih sedikit boilerplate, tidak ada struct dan konstruktor | Parameter bertambah di setiap function (`db`, `send`) |
| Mudah dibaca dan ditelusuri untuk proyek kecil | Service memanggil function repository langsung, jadi tidak bisa diuji tanpa DB kecuali memakai `sqlmock` |
| Cocok dengan gaya Go yang sederhana | Jika dependensi bertambah, daftar parameter membengkak |

Jika dependensi mulai banyak, bungkus dalam satu struct `Deps`, atau pindah ke struct + interface agar repository bisa diganti fake.

### Memakai SDK `onesignal-go-api`

| Kelebihan | Kekurangan |
|---|---|
| Request dan respons bertipe, salah nama field ketahuan saat kompilasi | Kode lebih panjang (banyak pointer dan setter, mis. `PtrString`) |
| Header otorisasi dipasang SDK | Dependensi tambahan, dan versi SDK mengikuti rilis OneSignal |
| Endpoint lain (user, template, segment, View message) sudah tersedia bila nanti dibutuhkan | Tidak mengurus retry, batching, idempotency, atau pengecekan `id`/`errors`. Semuanya tetap di pusher |
| Sesuai contoh kode Go resmi di dokumentasi OneSignal | Perilaku bergantung pada kode hasil generate, jadi perlu diuji |

Dokumentasi resmi OneSignal tidak memihak SDK maupun REST langsung. Memakai SDK adalah pilihan yang sah, bukan keharusan.

---

## 13. Asumsi yang Belum Terverifikasi

Bagian ini sengaja dipisahkan agar jelas mana yang perlu Anda cek sendiri sebelum produksi.

**Terkait SDK (cek di repositori `onesignal-go-api`, folder `docs/`, file `Notification.md` dan `DefaultApi.md`):**

| Asumsi | Cara memverifikasi |
|---|---|
| Tipe argumen `SetData(...)` | Lihat `Notification.md` di repositori SDK |
| Cara mengatur timeout HTTP, host, atau transport pada `Configuration` (misalnya lewat `HTTPClient`) | Lihat `configuration.go` di repositori SDK |
| `context` yang dikirim ke `Execute` ikut membatalkan request saat timeout | Uji dengan context ber-timeout sangat pendek |
| Versi SDK yang dipakai | Cek pkg.go.dev atau registry, lalu kunci di `go.mod` |
| Status `409` pada request duplikat | Tidak ada di halaman referensi. Uji dengan mengirim `idempotency_key` yang sama dua kali dan lihat respons serta header `Idempotent-Replayed` |

**Umum:**

| Asumsi | Cara memverifikasi |
|---|---|
| Batas jumlah alias per request | Halaman referensi terbaru menyebut 20.000 per request, sedangkan dokumentasi model SDK (mis. versi Rust) masih menyebut 2.000. Angka 2000 dipakai karena aman di kedua sumber |
| Nama tabel dan kolom (`daily_photos`, `growth_records`, `kpsp_results.period_months`, `children.birth_date`, dan lain-lain) | Samakan dengan skema Anda, termasuk tipe kolom tanggal (`date` atau `timestamptz`) |
| Jadwal usia KPSP (3, 6, 9, 12, 15, 18, 21, 24, 30, 36, 42, 48, 54, 60, 66, 72 bulan) dan definisi "periode" sebagai usia bulan yang persis sama | Cocokkan dengan pedoman resmi Kemenkes dan tim domain Anda |
| `OneSignal.login(userId)` dan click listener di SDK Flutter | Cek dokumentasi SDK Flutter versi yang Anda pakai |
| Notifikasi event lewat goroutine bisa hilang jika proses mati saat pengiriman | Diterima untuk tahap awal. Pindah ke queue jika notifikasi event menjadi kritis |

Sudah terverifikasi dari dokumentasi resmi: respons HTTP 200 dengan `id` kosong berarti tidak ada penerima yang cocok, sedangkan `id` terisi dengan `errors` berarti berhasil sebagian; `429` selalu menyertakan `Retry-After` (`503` opsional); `idempotency_key` adalah nama field yang direkomendasikan (sebelumnya `external_id`); `SetIdempotencyKey`, `SetIncludeAliases(map[string][]string{...})`, dan otorisasi `onesignal.RestApiKey` sesuai contoh Go resmi; `GetErrors()` bertipe `interface{}`.

---

## 14. Checklist

- [ ] `models` hanya berisi struct, tanpa interface dan tanpa logika
- [ ] Hanya paket `pusher` yang meng-import `onesignal-go-api/v5`
- [ ] Tidak ada SQL di service maupun handler
- [ ] Import memakai `github.com/robfig/cron/v3` (dengan `/v3`)
- [ ] Scheduler memakai `cron.WithLocation(Asia/Jakarta)` dan `cron.WithChain(cron.Recover(...))`
- [ ] Error dari `AddFunc` dicek, dan aplikasi gagal start jika ada ekspresi tidak valid
- [ ] Notifikasi event dipanggil setelah commit, di goroutine, dengan `context.Background()`
- [ ] Dependensi (`db`, `send`) dibuat di `main.go` dan dikirim lewat parameter
- [ ] App ID dan REST API key dibaca dari environment variable
- [ ] Idempotency key dibuat sekali per batch dan dipakai ulang di setiap retry
- [ ] `429` menghormati `Retry-After`, `503` menghormati `Retry-After` bila ada, `5xx` lain memakai exponential backoff, `403` dan `4xx` lain tidak di-retry, `409` (tidak terdokumentasi) tidak dihitung gagal
- [ ] Respons 200 diperiksa: `id` kosong dianggap gagal; `id` terisi dengan `errors` dianggap berhasil sebagian (tidak di-retry); sudah diuji dengan `external_id` palsu
- [ ] Setiap pemanggilan SDK memakai context ber-timeout
- [ ] Flutter memanggil `OneSignal.login(userId)` setelah login
- [ ] Item di bagian 13 sudah diverifikasi
