# Implementation Plan — Event-Driven Trigger Notification (Caregiver Upload Photo → Mother)

Status: Selesai Diimplementasikan (Verified & Tested).

---

## 1. Latar Belakang & Tujuan

Berdasarkan arsitektur pada [`markdown/notification/notification_arch.md`](file:///f:/Project/ProjectLomba/nusagizi_be/markdown/notification/notification_arch.md#L438-L474) (**Case 2: Event-Driven Immediate Push Tanpa CronJob**), notifikasi ini dipicu secara instan oleh aksi pengguna, bukan oleh jadwal waktu berkala.

Ketika seorang pengasuh (caregiver) berhasil mengunggah foto makanan anak melalui endpoint `POST /caregiver/children/:child_id/photos` ([`PhotosContactsHandler.AddPhotoCaregiver`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/photos_contacts_handler.go#L324-L372)), backend harus segera mengirimkan notifikasi kepada Ibu (`mother_profiles.user_id`) dari anak yang bersangkutan secara _real-time_.

### Tujuan Utama:

1. Memberi tahu Ibu secara langsung bahwa pengasuh baru saja mendokumentasikan makanan anaknya.
2. Memfasilitasi Ibu untuk meninjau foto tersebut (`is_review_required = true` secara default untuk unggahan pengasuh).
3. Menjamin proses pengiriman notifikasi bersifat **asinkron (non-blocking)** sehingga respons HTTP `201 Created` kepada pengasuh tidak terhambat oleh latensi jaringan OneSignal.
4. Menyimpan riwayat notifikasi ke dalam inbox tabel `notifications` (dengan tipe enum database `photo_activity`).

---

## 2. Diagram Alur (Sequence Diagram)

```mermaid
sequenceDiagram
    autonumber
    actor C as 🧑‍🍼 Pengasuh (Caregiver)
    participant F as 📱 Flutter App (Caregiver)
    participant H as 🚪 PhotosContactsHandler
    participant S as ⚙️ PhotosContactsService
    participant DB as 🗄️ PostgreSQL
    participant NS as 🔔 NotificationService
    participant OS as 🌐 OneSignal API
    actor M as 👩‍🦰 Ibu (Mother)
    participant Tray as 📲 HP Ibu (Notification Tray)

    C->>F: Unggah foto makan anak
    F->>H: POST /caregiver/children/:child_id/photos (URL, is_review_required=true)
    H->>S: AddPhotoCaregiver(caregiverUserID, childID, input)
    S->>DB: Validasi hak akses caregiver & simpan foto ke child_photos
    DB-->>S: photo_id
    S-->>H: photo_id
    H-->>F: 201 Created {"id": photo_id} (Respon instan ke Caregiver)

    Note over H,NS: Background Goroutine (Non-blocking)
    H->>NS: NotifyPhotoUploadedByCaregiverAsync(caregiverUserID, childID, photoID)
    NS->>DB: Query data relasi (Mother User ID, Nama Anak, Nama Pengasuh)
    DB-->>NS: mother_user_id, child_name, caregiver_name
    NS->>DB: INSERT INTO notifications (inbox ibu, type='photo_activity')
    NS->>OS: CreateNotificationWithRetry (external_id=mother_user_id)
    OS-->>Tray: Push Banner: "📸 Foto Makan Baru dari [Nama Pengasuh]!"
    Tray-->>M: Notifikasi berbunyi di HP Ibu
    M->>Tray: Tap banner notifikasi
    Tray->>M: Buka social_mother_page.dart di aplikasi Flutter Ibu
```

---

## 3. Temuan Kode & Komponen Terkait Saat Ini

1. **Endpoint Pengasuh**:
    - [`PhotosContactsHandler.AddPhotoCaregiver`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/photos_contacts_handler.go#L324-L372) menangani `POST /caregiver/children/:child_id/photos`.
    - Mengambil `requester.ID` dari token auth caregiver dan `childID` dari URL path.
    - Memvalidasi bahwa `is_review_required` harus bernilai `true`.
2. **Service Foto & Kontak**:
    - [`PhotosContactsService.AddPhotoCaregiver`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/photos_contacts_service.go#L203-L216) saat ini memeriksa hak akses caregiver via `checkCaregiverAccess`, menetapkan `visibility = "private"`, dan menyimpan foto melalui `s.repo.CreatePhoto`.
    - Service ini tetap terisolasi dan fokus pada domain foto/kontak.
3. **Pola Notifikasi Asinkron yang Sudah Ada**:
    - Pada [`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go#L296-L308), terdapat pola `NotifyWeeklyMenuGeneratedAsync` yang membungkus pemanggilan notifikasi event ke dalam goroutine terisolasi dengan timeout konteks 30 detik. Pola yang sama akan digunakan untuk event foto ini.
4. **Enum Database**:
    - Kolom `notification_type` pada tabel `notifications` **sudah memiliki nilai `'photo_activity'`**, sehingga **tidak memerlukan migrasi baru**.

---

## 4. Kontrak Notifikasi & Payload

### A. Teks Notifikasi (Judul & Pesan)

- **Judul**: `📸 Foto Makan Baru!`
- **Pesan**: `"[Nama Pengasuh] telah menambahkan foto makan baru untuk [Nama Anak]. Yuk lihat momennya!"`
    - _Catatan Fallback_: Jika nama pengasuh belum terisi di database, pesan menjadi: `"Pengasuh telah menambahkan foto makan baru untuk [Nama Anak]. Yuk lihat momennya!"`

### B. Format Payload OneSignal & Deep Linking Flutter

```json
{
    "type": "photo_activity",
    "extra": {
        "page": "social_mother_page",
        "child_id": "873e0bed-3a51-4b8b-bf4f-ed83c701651c",
        "photo_id": "c1a9c35b-1234-5678-90ab-cdef12345678",
        "uploaded_by": "caregiver"
    }
}
```

- `type`: Menggunakan string `"photo_activity"` sesuai nilai enum database.
- `extra.page`: Mengarahkan ke `"social_mother_page"` (halaman album/foto ibu).
- `extra.child_id`: ID anak untuk memfilter feed/album foto terkait.
- `extra.photo_id`: ID foto yang baru saja diunggah untuk penyorotan/detail foto.
- `extra.uploaded_by`: `"caregiver"` sebagai penanda sumber pengunggah.

---

## 5. Rencana Perubahan Kode per Layer

### 1. Repository Layer (`internal/repository/`)

Tambahkan method query di [`notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go) untuk mencari data kontekstual penerima:

```go
type CaregiverPhotoNotifContext struct {
    MotherUserID  string
    ChildName     string
    CaregiverName string
}

// GetCaregiverPhotoNotifContext mengambil ID user ibu, nama anak, dan nama pengasuh.
func (r *NotificationRepository) GetCaregiverPhotoNotifContext(ctx context.Context, caregiverUserID string, childID uuid.UUID) (*CaregiverPhotoNotifContext, error) {
    query := `
        SELECT
            mp.user_id::text AS mother_user_id,
            c.full_name AS child_name,
            COALESCE(u_cg.full_name, 'Pengasuh') AS caregiver_name
        FROM children c
        JOIN mother_profiles mp ON mp.id = c.mother_profile_id
        LEFT JOIN users u_cg ON u_cg.id = $1::uuid
        WHERE c.id = $2 AND c.deleted_at IS NULL
    `
    var result CaregiverPhotoNotifContext
    err := r.db.QueryRow(ctx, query, caregiverUserID, childID).Scan(
        &result.MotherUserID,
        &result.ChildName,
        &result.CaregiverName,
    )
    if err != nil {
        return nil, err
    }
    return &result, nil
}
```

### 2. Service Layer (`internal/services/notification_service.go`)

Implementasikan method asinkron non-blocking langsung pada `NotificationService`:

```go
// NotifyPhotoUploadedByCaregiverAsync mengirimkan notifikasi inbox dan push ke ibu dalam goroutine terpisah agar non-blocking.
func (s *NotificationService) NotifyPhotoUploadedByCaregiverAsync(caregiverUserID string, childID uuid.UUID, photoID uuid.UUID) {
    if s == nil || s.repo == nil {
        return
    }
    go func() {
        ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
        defer cancel()

        notifContext, err := s.repo.GetCaregiverPhotoNotifContext(ctx, caregiverUserID, childID)
        if err != nil {
            slog.ErrorContext(ctx, "failed to get caregiver photo notification context", "child_id", childID, "error", err)
            return
        }

        title := fmt.Sprintf("📸 Foto Makan Baru dari %s!", notifContext.CaregiverName)
        body := fmt.Sprintf("%s telah menambahkan foto makan baru untuk %s. Yuk lihat momennya!", notifContext.CaregiverName, notifContext.ChildName)
        notifType := "photo_activity"

        // 1. Simpan ke database notifications (inbox ibu)
        if err := s.repo.CreateNotification(ctx, notifContext.MotherUserID, title, body, notifType); err != nil {
            slog.ErrorContext(ctx, "failed to create in-app notification for caregiver photo", "error", err)
        }

        // 2. Kirim push via OneSignal ke akun ibu
        if s.send != nil {
            if err := s.send(ctx, []string{notifContext.MotherUserID}, models.Notif{
                Type:  notifType,
                Title: title,
                Body:  body,
                Extra: map[string]string{
                    "page":        "social_mother_page",
                    "child_id":    childID.String(),
                    "photo_id":    photoID.String(),
                    "uploaded_by": "caregiver",
                },
            }); err != nil {
                slog.ErrorContext(ctx, "failed to send push notification for caregiver photo", "child_id", childID, "error", err)
            }
        }
    }()
}
```

### 3. Handler Layer & Wiring Trigger (`internal/handlers/photos_contacts_handler.go`)

Sesuai keputusan arsitektur (**Opsi A**), pemanggilan notifikasi diletakkan pada handler agar `PhotosContactsService` tetap murni menangani logika domain dan penyimpanan foto/kontak:

1. **Perubahan Struct & Konstruktor**:

    ```go
    type PhotosContactsHandler struct {
        service  *services.PhotosContactsService
        notifSvc *services.NotificationService
    }

    func NewPhotosContactsHandler(service *services.PhotosContactsService, notifSvc *services.NotificationService) *PhotosContactsHandler {
        return &PhotosContactsHandler{
            service:  service,
            notifSvc: notifSvc,
        }
    }
    ```

2. **Pemanggilan Trigger Asinkron di `AddPhotoCaregiver` (Endpoint 48)**:

    ```go
    photoID, err := h.service.AddPhotoCaregiver(c.Request.Context(), requester.ID, childID, &input)
    if err != nil {
        // ... penanganan error yang sudah ada
        return
    }

    // Trigger notifikasi asinkron ke Ibu (Non-blocking)
    if h.notifSvc != nil {
        h.notifSvc.NotifyPhotoUploadedByCaregiverAsync(requester.ID, childID, photoID)
    }

    c.JSON(http.StatusCreated, gin.H{"id": photoID})
    ```

### 4. Wire Dependency Injection di `cmd/api/main.go`

Suntikkan `notificationSvc` ke inisialisasi handler:

```go
photosContactsHandler := handlers.NewPhotosContactsHandler(photosContactsSvc, notificationSvc)
```

---

## 6. Skenario Pengujian

| Skenario                           | Langkah Pengujian                                        | Hasil yang Diharapkan                                                                                                                             |
| :--------------------------------- | :------------------------------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Normal Flow**                    | Pengasuh mengunggah foto anak yang valid via endpoint 48 | HTTP 201 Created kembali ke pengasuh secara instan (< 100ms); Ibu menerima banner push OneSignal dan record baru muncul di tabel `notifications`. |
| **Isi Teks Notifikasi**            | Periksa judul dan pesan notifikasi                       | Menyertakan nama pengasuh yang mengunggah dan nama anak penerima secara akurat.                                                                   |
| **Fallback Pengasuh Tanpa Nama**   | Pengasuh belum mengisi `full_name` di tabel `users`      | Teks otomatis menggunakan kata default `"Pengasuh telah menambahkan..."`.                                                                         |
| **Deep Link Payload**              | Periksa payload OneSignal                                | Berisi `page: "social_mother_page"`, `child_id`, `photo_id`, dan `uploaded_by: "caregiver"`.                                                      |
| **Error Isolasi (OneSignal Down)** | OneSignal gagal kirim / timeout                          | Respon upload foto pengasuh tetap 201 Created; error OneSignal hanya tercatat di server log tanpa membuat API crash atau gagal.                   |

---

## 7. Keputusan Desain & Konfirmasi Final (Disetujui)

Seluruh poin rancangan telah dikonfirmasi dan disetujui:

| No  | Poin Desain                               | Keputusan Final                                                                                                                                                                                                                                |
| :-- | :---------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | **Format Teks Notifikasi**                | **Disetujui.** Judul: `📸 Foto Makan Baru dari [Nama Pengasuh]!`, Pesan: `"[Nama Pengasuh] telah menambahkan foto makan baru untuk [Nama Anak]. Yuk lihat momennya!"` (Fallback jika nama pengasuh kosong: `"Pengasuh telah menambahkan..."`). |
| 2   | **Halaman Tujuan di Flutter (Deep Link)** | **`social_mother_page.dart`**. Payload `page` diisi string `"social_mother_page.dart"`.                                                                                                                                                        |
| 3   | **Lokasi Pemanggilan Trigger**            | **Opsi A (Handler Layer)**. Dipanggil pada `PhotosContactsHandler.AddPhotoCaregiver` setelah penyimpanan foto sukses menggunakan `h.notifSvc.NotifyPhotoUploadedByCaregiverAsync(...)`.                                                        |
| 4   | **Target Penerima Notifikasi**            | **Hanya Ibu (`mother_profiles.user_id`)**. Jika anak diasuh oleh lebih dari satu pengasuh, pengasuh lain tidak menerima notifikasi ini.                                                                                                        |

---

## 8. Urutan Eksekusi Implementasi

1. **Repository Layer** ([`internal/repository/notification_repository.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go)):
    - Definisikan struct `CaregiverPhotoNotifContext`.
    - Implementasikan method `GetCaregiverPhotoNotifContext(ctx context.Context, caregiverUserID string, childID uuid.UUID) (*CaregiverPhotoNotifContext, error)`.
2. **Service Layer** ([`internal/services/notification_service.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go)):
    - Implementasikan method asinkron non-blocking `NotifyPhotoUploadedByCaregiverAsync(caregiverUserID string, childID uuid.UUID, photoID uuid.UUID)`.
3. **Handler Layer** ([`internal/handlers/photos_contacts_handler.go`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/photos_contacts_handler.go)):
    - Tambahkan field `notifSvc *services.NotificationService` pada `PhotosContactsHandler` dan konstruktor `NewPhotosContactsHandler`.
    - Panggil `h.notifSvc.NotifyPhotoUploadedByCaregiverAsync(requester.ID, childID, photoID)` pada endpoint `AddPhotoCaregiver` (Endpoint 48) setelah `h.service.AddPhotoCaregiver` sukses.
4. **Main Wiring** ([`cmd/api/main.go`](file:///f:/Project/ProjectLomba/nusagizi_be/cmd/api/main.go)):
    - Update inisialisasi: `photosContactsHandler := handlers.NewPhotosContactsHandler(photosContactsSvc, notificationSvc)`.
5. **Verifikasi & Validasi**:
    - Jalankan `go test ./...` dan pastikan seluruh test suite lolos.
    - Jalankan `go build ./...` untuk memvalidasi kepatuhan terhadap seluruh kompilasi paket.
