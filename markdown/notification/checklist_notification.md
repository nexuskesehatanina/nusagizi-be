# Rancangan Notifikasi Checklist Makan Berdasarkan Role Pengirim

## Tujuan

Endpoint `PATCH /recipes/{recipe_id}/complete` dapat dipanggil oleh mother maupun caregiver untuk memperbarui status checklist makan anak. Notifikasi dikirim berdasarkan role user yang login dan tidak pernah dikirim kepada pengirim sendiri.

## Aturan bisnis final

Setiap user yang terkait dengan anak menerima notifikasi, **kecuali user yang melakukan update**.

| Pengirim | Penerima | Tidak menerima |
|---|---|---|
| Mother | Semua caregiver aktif | Mother pengirim |
| Caregiver | Mother dan semua caregiver aktif lainnya | Caregiver pengirim |

```text
User update checklist
└── kirim ke seluruh mother/caregiver aktif yang terkait dengan anak
    └── kecualikan user pengirim
```

Jika terdapat mother Sarah, caregiver Andi, dan caregiver Siti:

- Sarah update: Andi dan Siti menerima notifikasi.
- Andi update: Sarah dan Siti menerima notifikasi.
- Siti update: Sarah dan Andi menerima notifikasi.

Contoh yang diminta:

```text
Andi → Sarah (mother)
Andi → Siti  (caregiver lain)
Andi ✕ Andi (diri sendiri)
```

## Kontrak endpoint

Request body tetap sama dan tidak perlu menerima `sender_type`:

```json
{
  "portions_consumed": 0.33,
  "report_date": "2026-08-14"
}
```

Jangan mempercayai `sender_type` dari client karena nilainya dapat dipalsukan. Backend menentukan identitas dan role pengirim dari `requester.ID` yang berasal dari authentication middleware.

## Penentuan role

[`checkChildAccess`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/access.go#L11-L39) memvalidasi apakah user adalah mother pemilik child atau caregiver dengan engagement aktif. Untuk notifikasi, backend perlu memperoleh role tersebut:

```go
type ActorRole string

const (
    ActorRoleMother    ActorRole = "mother"
    ActorRoleCaregiver ActorRole = "caregiver"
)
```

Resolver role dapat memeriksa mother terlebih dahulu, lalu caregiver. Jika tidak memenuhi salah satu akses, kembalikan `repository.ErrForbidden`.

## Perubahan handler

Handler [`UpdateRecipeCompleteStatus`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/handlers/child_nutrition_handler.go#L195-L249) sebaiknya memanggil fungsi umum, bukan fungsi khusus mother:

```go
h.notifSvc.NotifyMealChecklistUpdatedAsync(
    requester.ID,
    childID,
    recipeID,
)
```

Alur handler:

```go
childID, err := h.service.UpdateRecipeCompleteStatus(
    c.Request.Context(),
    requester.ID,
    recipeID,
    reqBody.PortionsConsumed,
    reportDate,
)
if err != nil {
    // error handling
    return
}

h.notifSvc.NotifyMealChecklistUpdatedAsync(
    requester.ID,
    childID,
    recipeID,
)

c.Status(http.StatusOK)
```

Pengiriman notifikasi dilakukan asynchronous agar response `200 OK` tidak menunggu OneSignal.

## Context data notifikasi

Repository [`GetMealChecklistNotifContext`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go#L345-L414) perlu menyediakan data yang cukup untuk kedua arah:

```go
type MealChecklistNotifContext struct {
    RequesterName    string
    RequesterRole    string
    MotherUserID     string
    MotherName       string
    ChildName        string
    MealTimeLabel    string
    CaregiverUserIDs []string
}
```

Kegunaan data:

| Data | Kegunaan |
|---|---|
| `RequesterName` | Nama pengirim di teks notifikasi |
| `RequesterRole` | Menentukan target dan payload `updated_by` |
| `MotherUserID` | Target ketika pengirim caregiver |
| `ChildName` | Judul dan isi notifikasi |
| `MealTimeLabel` | Contoh: Sarapan atau Makan Siang |
| `CaregiverUserIDs` | Target ketika pengirim mother |

## Penentuan recipient

Ambil seluruh pihak yang terkait dengan child, yaitu mother dan caregiver aktif. Kemudian keluarkan `requesterID` dari kedua kelompok tersebut.

```go
motherRecipients := excludeUserID(
    []string{notifCtx.MotherUserID},
    requesterID,
)

caregiverRecipients := excludeUserID(
    notifCtx.CaregiverUserIDs,
    requesterID,
)
```

Pengiriman perlu dipisahkan per kelompok role penerima karena halaman tujuan Flutter berbeda:

```go
sendToMother(
    motherRecipients,
    "home_mother_page",
)

sendToCaregivers(
    caregiverRecipients,
    "home_caregiver_page",
)
```

Filter defensif:

```go
func excludeUserID(userIDs []string, excludedID string) []string {
    result := make([]string, 0, len(userIDs))
    for _, userID := range userIDs {
        if userID != excludedID {
            result = append(result, userID)
        }
    }
    return result
}
```

Dengan pendekatan ini, Andi sebagai caregiver pengirim dikeluarkan dari caregiver list, tetapi Sarah dan Siti tetap memperoleh notifikasi.

## Query recipient

Mother:

```sql
SELECT u.id::text
FROM children c
JOIN mother_profiles mp ON mp.id = c.mother_profile_id
JOIN users u ON u.id = mp.user_id
WHERE c.id = $1
  AND c.deleted_at IS NULL;
```

Caregiver aktif:

```sql
SELECT u.id::text
FROM caregiver_engagements ce
JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
JOIN users u ON u.id = cp.user_id
WHERE ce.child_id = $1
  AND ce.deleted_at IS NULL;
```

Filtering `requester.ID` dapat dilakukan di SQL dengan `AND u.id::text <> $2`, tetapi tetap disarankan melakukan filtering ulang di service.

## Notification service

Ganti fungsi yang terlalu spesifik:

```go
NotifyMealChecklistUpdatedByMotherAsync
```

menjadi:

```go
NotifyMealChecklistUpdatedAsync(
    requesterID string,
    childID uuid.UUID,
    recipeID uuid.UUID,
)
```

Alur fungsi:

1. Jalankan goroutine dengan timeout.
2. Ambil context notifikasi dari repository.
3. Buat dua kelompok penerima: mother dan caregiver aktif.
4. Keluarkan `requesterID` dari masing-masing kelompok.
5. Simpan inbox notification untuk setiap recipient yang tersisa.
6. Kirim push ke mother dengan `home_mother_page`.
7. Kirim push ke caregiver dengan `home_caregiver_page`.
8. Catat error tanpa membatalkan update recipe.

Role pengirim dapat tetap disertakan sebagai `updated_by` atau untuk fallback nama, tetapi tidak membatasi daftar penerima. Tidak adanya recipient bukan error dan tidak perlu memanggil OneSignal.

## Teks notifikasi

Judul:

```text
🍽️ Update Makan [Nama Anak]
```

Body:

```text
[Nama Pengirim] baru saja memperbarui catatan [Slot Makan] [Nama Anak]. Yuk pantau perkembangannya!
```

Contoh:

```text
Sarah baru saja memperbarui catatan Makan Siang Budi. Yuk pantau perkembangannya!
```

Jika nama pengirim kosong, gunakan fallback berdasarkan role, misalnya `Orang tua` atau `Pengasuh`.

## Payload OneSignal dan deep link Flutter

Karena satu event dapat memiliki mother dan caregiver sebagai penerima, push dikirim dalam **dua kelompok**. Isi notifikasi boleh sama, namun `page` harus mengikuti role penerima.

### Push ke mother

```json
{
  "type": "meal_checklist_activity",
  "extra": {
    "page": "home_mother_page",
    "child_id": "873e0bed-3a51-4b8b-bf4f-ed83c701651c",
    "recipe_id": "c1a9c35b-1234-5678-90ab-cdef12345678",
    "updated_by": "caregiver"
  }
}
```

### Push ke caregiver

```json
{
  "type": "meal_checklist_activity",
  "extra": {
    "page": "home_caregiver_page",
    "child_id": "873e0bed-3a51-4b8b-bf4f-ed83c701651c",
    "recipe_id": "c1a9c35b-1234-5678-90ab-cdef12345678",
    "updated_by": "caregiver"
  }
}
```

`updated_by` selalu menggambarkan role pengirim, sedangkan `page` selalu menggambarkan role penerima.

| Penerima | `page` |
|---|---|
| Mother | `home_mother_page` |
| Caregiver | `home_caregiver_page` |

Flutter dapat membaca `page`, `child_id`, `recipe_id`, dan `updated_by` dari additional data notifikasi.

## Matriks perilaku

| Skenario | Pengirim | Target | Self notification |
|---|---|---|---|
| Mother dengan dua caregiver | Mother | Dua caregiver | Tidak |
| Caregiver Andi dengan caregiver Siti | Andi | Mother dan Siti | Tidak |
| Caregiver Siti dengan caregiver Andi | Siti | Mother dan Andi | Tidak |
| Mother tanpa caregiver aktif | Mother | Tidak ada | Tidak |
| Satu caregiver tanpa caregiver lain | Caregiver | Mother | Tidak |

## Error handling

- Jika update recipe berhasil, response tetap `200 OK`.
- Kegagalan mengambil context dicatat melalui `slog`.
- Kegagalan insert inbox tidak membatalkan proses penerima lain.
- Kegagalan OneSignal tidak mengubah response endpoint.
- Background notification menggunakan timeout, misalnya 30 detik.
- Tidak ada recipient berarti tidak ada push.

## Urutan implementasi

1. Tambahkan tipe `ActorRole`.
2. Tambahkan resolver role berdasarkan `requester.ID` dan `childID`.
3. Perluas `MealChecklistNotifContext`.
4. Ubah repository agar mengambil mother dan caregiver aktif.
5. Ubah service menjadi `NotifyMealChecklistUpdatedAsync`.
6. Terapkan aturan: semua mother/caregiver aktif menerima, kecuali pengirim.
7. Filter `requester.ID` dari recipient mother dan caregiver.
8. Kirim push terpisah untuk `home_mother_page` dan `home_caregiver_page`.
9. Simpan inbox notification.
10. Kirim push secara asynchronous.
11. Tambahkan test untuk semua recipient selain pengirim.

## Test case wajib

### Mother update

- Dua caregiver aktif menerima inbox dan push.
- Mother tidak menerima notifikasi.
- Kedua payload caregiver menggunakan `home_caregiver_page`.
- `updated_by` bernilai `mother`.

### Caregiver update

- Mother menerima inbox dan push dengan `home_mother_page`.
- Caregiver lain yang aktif menerima inbox dan push dengan `home_caregiver_page`.
- Caregiver pengirim tidak menerima notifikasi.
- `updated_by` bernilai `caregiver`.

### Edge case

- Tidak ada caregiver aktif.
- Mother tidak ditemukan.
- Engagement caregiver sudah dihapus.
- Pengirim tidak memiliki akses ke child.
- OneSignal gagal.
- Insert salah satu inbox gagal.
- User memiliki lebih dari satu profil role.

## Kesimpulan

Gunakan satu endpoint dan satu fungsi notifikasi umum. Target adalah seluruh pihak aktif yang terkait dengan child, kecuali pengirim:

```text
requester.ID
    ↓
validasi akses ke child
    ↓
ambil mother + semua caregiver aktif
    ↓
exclude requester.ID
    ↓
kirim ke mother dan caregiver lain (dikelompokkan per halaman tujuan)
    ↓
simpan inbox + kirim push asynchronous
```

Desain ini menjaga request body tetap sederhana, mencegah pemalsuan role dari client, memastikan semua pihak lain memperoleh pembaruan, dan mengecualikan pengirim dari notifikasinya sendiri.
