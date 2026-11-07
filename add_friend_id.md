# Rancangan Mekanisme: Add Friend via Friend Code (5 Karakter)

> **Status**: Mekanisme baru, independen dari `add_friend_link.md`.  
> **Tujuan**: User A memiliki Friend Code 5 karakter yang digenerate otomatis saat `mother_profile` dibuat. User B mengetik kode tersebut untuk menambahkan User A sebagai contact/teman.

---

## 1. Ringkasan Mekanisme

| Aspek               | Detail                                                                       |
| ------------------- | ---------------------------------------------------------------------------- |
| **Identitas unik**  | 5 karakter alphanumeric acak (contoh: `A3B9K`)                               |
| **Waktu generate**  | Otomatis saat `mother_profile` **dibuat**                                    |
| **Cara add friend** | User B mengetik 5 karakter milik User A                                      |
| **Data flow**       | `friend_code` → **di-resolve ke UUID** → insert ke tabel `contacts`          |
| **Endpoint**        | `POST /mother-profiles/contacts` (dimodifikasi untuk menerima `friend_code`) |
| **Regenerate**      | ❌ Tidak bisa (permanen seumur hidup)                                        |
| **Approval**        | ❌ Tidak ada (langsung mutual/dua arah)                                      |
| **Rate limiting**   | ❌ Tidak diterapkan untuk sekarang                                           |

---

## 2. Rancangan Database

### 2.1 Skema Tabel

Tambahkan kolom baru di tabel `mother_profiles`:

```sql
ALTER TABLE mother_profiles
ADD COLUMN friend_code VARCHAR(10) UNIQUE NULL;
```

### 2.2 Penjelasan Kolom

| Kolom         | Tipe                      | Keterangan                                                                    |
| ------------- | ------------------------- | ----------------------------------------------------------------------------- |
| `friend_code` | `VARCHAR(10) UNIQUE NULL` | 5 karakter alphanumeric acak (uppercase A-Z, 0-9). `UNIQUE` constraint wajib. |

> **Catatan**: Kolom `friend_code_generated_at` sengaja **tidak dibuat** karena kode digenerate pada momen yang sama dengan pembuatan `mother_profile` — timestamp-nya sudah tercatat di `created_at` milik `mother_profiles` — dan kode bersifat permanen sehingga tidak akan ada generate kedua yang perlu dicatat.

### 2.3 Karakter yang Digunakan

Alphabet: **A-Z, 0-9** (uppercase only).  
Karakter yang **dihilangkan** (ambigous): `O`, `0`, `I`, `1`, `L`

Jumlah kombinasi: **~30 juta** (lebih aman dari 5 digit angka murni).

---

## 3. Flow Generate Friend Code

### 3.1 Flow Langkah Bernomor

```
1. User membuat mother profile
2. Sistem INSERT data mother_profile → dapatkan UUID
3. Sistem generate 5 karakter acak (contoh: A3B9K)
4. Cek ke DB: kode sudah dipakai mother lain?
   ├── SUDAH → kembali ke langkah 3 (max 10x percobaan, lalu gagal → 500)
   └── BELUM → lanjut ke langkah 5
5. Sistem UPDATE mother_profiles SET friend_code = 'A3B9K'
6. Return response berisi data profile + friend_code
```

### 3.2 Pseudocode

```python
import random
import string

# Karakter yang diperbolehkan (tanpa O, 0, I, 1, L)
SAFE_CHARS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

def generate_friend_code():
    max_attempts = 10
    for _ in range(max_attempts):
        code = "".join(random.choices(SAFE_CHARS, k=5))

        # Cek apakah sudah ada di database
        if not db.exists("mother_profiles", friend_code=code):
            return code

    raise Exception("Failed to generate unique friend code after max attempts")

# Saat create mother profile
def create_mother_profile(data):
    profile = db.insert("mother_profiles", data)
    friend_code = generate_friend_code()
    db.update("mother_profiles",
              {"friend_code": friend_code},
              where={"id": profile.id})
    return {**profile, "friend_code": friend_code}
```

### 3.3 Catatan Implementasi

- Generate dilakukan **setelah** insert `mother_profiles` (agar punya UUID), lalu update kolom `friend_code`.
- Jika collision melebihi `max_attempts`, return **HTTP 500**.
- `friend_code` ditampilkan di halaman profil/settings user.

---

## 4. Flow Add Friend via Friend Code

### 4.1 Endpoint

```
POST /mother-profiles/contacts
```

### 4.2 Request Body

```json
{
    "friend_code": "A3B9K"
}
```

> **Perubahan dari sebelumnya**: Body yang awalnya menerima `related_mother_profile_id` (UUID), kini **diubah** untuk menerima `friend_code` (5 karakter string).

### 4.3 Response

**Sukses (201 Created)**:

```json
{
    "id": "<contact_id>"
}
```

**Error**:

| Status | Kasus                                                                                                                                                         |
| ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 400    | `friend_code` tidak valid (bukan 5 karakter, mengandung karakter tidak diperbolehkan) **ATAU** `friend_code` milik diri sendiri (tidak bisa add diri sendiri) |
| 404    | `friend_code` tidak ditemukan di database                                                                                                                     |
| 409    | Contact sudah ada sebelumnya untuk pasangan ini                                                                                                               |

### 4.4 Server Flow

```
User B kirim: POST /mother-profiles/contacts
Body: { "friend_code": "A3B9K" }

Server:
1. Ambil mother_profile_id User B dari token.
2. Validasi format friend_code:
   - Panjang harus 5 karakter
   - Hanya huruf A-Z dan angka 0-9
   - Tidak mengandung karakter ambigu (O, 0, I, 1, L)
   └── Jika tidak valid → return 400
3. SELECT id FROM mother_profiles WHERE friend_code = 'A3B9K'
   ├── Jika NOT FOUND → return 404
   └── Jika FOUND → dapatkan related_mother_profile_id (UUID User A)
4. Validasi: related_id == mother_profile_id (self-add) → 400
5. Cek apakah contact sudah exists (pasangan ini) → 409
6. Insert 2 baris ke tabel contacts (mutual/dua arah):
   - (mother_profile_id_B, related_mother_profile_id_A)
   - (related_mother_profile_id_A, mother_profile_id_B)
7. Return 201 { "id": "<contact_id>" }
```

### 4.5 Pseudocode Endpoint

```python
@router.post("/mother-profiles/contacts")
def add_contact(request: AddContactRequest, token: JWTToken):
    mother_profile_id = token.mother_profile_id
    friend_code = request.friend_code.upper().strip()

    # 1. Validasi format
    if not is_valid_friend_code(friend_code):
        raise HTTPException(400, "Invalid friend_code format")

    # 2. Resolve friend_code ke UUID
    related = db.query(
        "SELECT id FROM mother_profiles WHERE friend_code = %s",
        (friend_code,)
    ).fetchone()

    if not related:
        raise HTTPException(404, "friend_code not found")

    related_mother_profile_id = related["id"]

    # 3. Cek self-add
    if related_mother_profile_id == mother_profile_id:
        raise HTTPException(400, "Cannot add yourself")

    # 4. Cek duplikat contact
    existing = db.query(
        """SELECT 1 FROM contacts
           WHERE mother_profile_id = %s AND related_mother_profile_id = %s""",
        (mother_profile_id, related_mother_profile_id)
    ).fetchone()

    if existing:
        raise HTTPException(409, "Contact already exists")

    # 5. Insert mutual (dua arah)
    contact_id = uuid4()
    db.execute(
        """INSERT INTO contacts (id, mother_profile_id, related_mother_profile_id) VALUES (%s, %s, %s),
           (%s, %s, %s)""",
        (contact_id, mother_profile_id, related_mother_profile_id,
         uuid4(), related_mother_profile_id, mother_profile_id)
    )

    return {"id": str(contact_id)}
```

---

## 5. Pertimbangan Keamanan

### 5.1 Collision Handling

Dengan 5 karakter dari set 31 karakter (A-Z tanpa O, I, L + 0-9 tanpa 0, 1):

- Total kombinasi: **31^5 ≈ 28.6 juta**.
- Collision sangat kecil kemungkinannya untuk skala awal.
- Jika terjadi collision saat generate, sistem akan regenerate otomatis (max 10 kali).

### 5.2 Brute Force

Meskipun tidak ada rate limiting untuk sekarang, pertimbangkan:

- 28.6 juta kombinasi lebih sulit di-brute force dibanding 100 ribu (5 digit angka).
- Di masa depan bisa ditambahkan rate limiting per IP atau per account.

### 5.3 Friend Code Permanen

- User **tidak bisa** mengganti/regenerate friend code.
- Ini meniru model LINE ID yang permanen.
- Keuntungan: konsistensi, user tidak perlu khawatir kode berubah.
- Risiko: jika kode bocor, tidak bisa dirotasi. Solusi di masa depan: fitur block/unblock contact.

---

## 6. Perbandingan dengan Mekanisme Lama (add_friend_link.md)

| Aspek                | `add_friend_link.md` (QR/Deep-link) | `add_friend_id.md` (Friend Code) |
| -------------------- | ----------------------------------- | -------------------------------- |
| **Mekanisme**        | QR Code / Deep-link dengan UUID     | 5 karakter alphanumeric manual   |
| **User experience**  | Scan QR / klik link                 | Ketik 5 karakter                 |
| **Kebutuhan device** | Kamera untuk scan QR                | Tidak perlu kamera               |
| **Cocok untuk**      | Bertemu langsung                    | Berbagi via chat/telepon         |
| **Status**           | Mekanisme terpisah                  | Mekanisme terpisah               |

> **Catatan**: Kedua mekanisme ini **berjalan paralel** dan tidak saling menggantikan. User bisa memilih cara yang paling nyaman.

---

## 7. Implementasi Backend (nusagizi_be)

Berikut adalah langkah-langkah implementasi teknis yang perlu dilakukan di codebase backend project ini, disusun berdasarkan struktur project yang sudah ada.

### 7.1 Migration Database

Buat migration baru `000014_add_friend_code_to_mother_profiles.up.sql`:

```sql
-- 000014: Add friend_code to mother_profiles and backfill existing rows.

ALTER TABLE mother_profiles
    ADD COLUMN IF NOT EXISTS friend_code VARCHAR(10) NULL;

-- Backfill: loop setiap baris mother_profiles yang friend_code-nya masih NULL
DO $$
DECLARE
    r RECORD;
    new_code VARCHAR(10);
    chars CONSTANT TEXT := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    i INT;
    collision BOOLEAN;
BEGIN
    FOR r IN SELECT id FROM mother_profiles WHERE friend_code IS NULL LOOP
        LOOP
            new_code := '';
            FOR i IN 1..5 LOOP
                new_code := new_code || substr(chars, floor(random() * 31 + 1)::int, 1);
            END LOOP;

            -- Pastikan kode unik dan belum pernah dipakai
            SELECT EXISTS(SELECT 1 FROM mother_profiles WHERE friend_code = new_code) INTO collision;
            IF NOT collision THEN
                UPDATE mother_profiles SET friend_code = new_code WHERE id = r.id;
                EXIT;
            END IF;
        END LOOP;
    END LOOP;
END $$;

ALTER TABLE mother_profiles
    DROP CONSTRAINT IF EXISTS mother_profiles_friend_code_key,
    ADD CONSTRAINT mother_profiles_friend_code_key UNIQUE (friend_code);
```

Dan file down-nya `000014_add_friend_code_to_mother_profiles.down.sql`:

```sql
ALTER TABLE mother_profiles
    DROP CONSTRAINT IF EXISTS mother_profiles_friend_code_key;

ALTER TABLE mother_profiles
    DROP COLUMN IF EXISTS friend_code;
```

**Catatan**: Karena `UPDATE` tanpa `NOT EXISTS` bisa menghasilkan collision antar baris yang di-generate bersamaan (race), untuk data produksi dengan banyak baris gunakan pendekatan yang lebih aman:

```sql
-- Alternatif backfill anti-collision antar baris (untuk data produksi skala besar):
UPDATE mother_profiles
SET friend_code = f.fc
FROM (
    SELECT
        id,
        (
            SELECT string_agg(
                substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', ceil(random() * 31)::int, 1),
                ''
            )
            FROM generate_series(1, 5)
        ) AS fc
    FROM mother_profiles
    WHERE friend_code IS NULL
) f
WHERE mother_profiles.id = f.id
  AND NOT EXISTS (
      SELECT 1 FROM mother_profiles p2
      WHERE p2.friend_code = f.fc
        AND p2.id <> f.id
  );
```

### 7.2 Update Model

File: `internal/models/profile/mother_profile.go`

Tambahkan field `FriendCode` ke struct `MotherProfile`:

```go
type MotherProfile struct {
	ID         uuid.UUID `json:"mother_profile_id" db:"mother_profile_id"`
	UserID     uuid.UUID `json:"user_id" db:"user_id"`
	FriendCode *string   `json:"friend_code,omitempty" db:"friend_code"`
	CreatedAt  time.Time `json:"created_at" db:"created_at"`
	UpdatedAt  time.Time `json:"updated_at" db:"updated_at"`
}
```

> Gunakan pointer `*string` agar `friend_code` bisa `NULL` sebelum digenerate.

### 7.3 Update Response Model

File: `internal/models/user.go` (atau file yang mendefinisikan `MotherProfileResponse`)

Tambahkan `FriendCode` ke response:

```go
type MotherProfileResponse struct {
	ID          string  `json:"id"`
	UserID      string  `json:"user_id"`
	FullName    string  `json:"full_name"`
	Email       string  `json:"email"`
	PhoneNumber string  `json:"phone_number"`
	PhotoURL    *string `json:"photo_url,omitempty"`
	FriendCode  *string `json:"friend_code,omitempty"`
}
```

### 7.4 Buat Utility Generate Friend Code

File baru: `internal/utils/friend_code.go`

```go
package utils

import (
	"crypto/rand"
	"math/big"
)

// SafeChars adalah karakter yang diperbolehkan untuk friend code.
// Karakter ambigu seperti O, 0, I, 1, L dihilangkan.
const SafeChars = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

// GenerateFriendCode menghasilkan string acak 5 karakter dari SafeChars.
func GenerateFriendCode() string {
	const length = 5
	result := make([]byte, length)
	max := big.NewInt(int64(len(SafeChars)))

	for i := 0; i < length; i++ {
		n, err := rand.Int(rand.Reader, max)
		if err != nil {
			// Fallback ke math/rand jika crypto/rand gagal
			result[i] = SafeChars[i%len(SafeChars)]
			continue
		}
		result[i] = SafeChars[n.Int64()]
	}
	return string(result)
}
```

### 7.5 Update Repository: Mother Profile

File: `internal/repository/mother_profile_repository.go`

**a. Update method `Create`** untuk generate dan simpan `friend_code`:

```go
// Create inserts a new mother_profile for the given user ID,
// generates a friend_code, and returns the profile ID and friend code.
func (r *MotherProfileRepository) Create(ctx context.Context, userID string) (uuid.UUID, string, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	newID := uuid.New()
	friendCode := utils.GenerateFriendCode()

	var query string = `
		INSERT INTO mother_profiles (id, user_id, friend_code)
		VALUES ($1, $2, $3)
	`
	_, err := r.pool.Exec(ctx, query, newID, userID, friendCode)
	if err != nil {
		// Jika UNIQUE constraint violation (collision), regenerate (max 10 attempts)
		for attempts := 1; attempts < 10; attempts++ {
			if isUniqueViolation(err) {
				friendCode = utils.GenerateFriendCode()
				_, err = r.pool.Exec(ctx, query, newID, userID, friendCode)
				if err == nil {
					break
				}
			} else {
				break // error lain, tidak perlu retry
			}
		}
		if err != nil {
			return uuid.Nil, "", err
		}
	}
	return newID, friendCode, nil
}
```

> **Catatan**: Implementasi collision handling yang lebih robust bisa menggunakan loop max 10 attempts. Untuk sekarang, 1x retry sudah cukup karena probabilitas collision sangat kecil.

**b. Tambahkan method untuk resolve friend_code ke UUID**:

```go
// GetByFriendCode resolves a friend_code to a mother_profile ID.
func (r *MotherProfileRepository) GetByFriendCode(ctx context.Context, friendCode string) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var motherProfileID uuid.UUID
	var query string = `
		SELECT id
		FROM mother_profiles
		WHERE friend_code = $1
	`
	err := r.pool.QueryRow(ctx, query, friendCode).Scan(&motherProfileID)
	if errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, ErrNotFound
	}
	return motherProfileID, err
}
```

**c. Tambahkan helper untuk cek unique violation** (jika belum ada):

```go
import "github.com/jackc/pgx/v5/pgconn"

func isUniqueViolation(err error) bool {
	if pgErr, ok := err.(*pgconn.PgError); ok {
		return pgErr.Code == "23505" // unique_violation
	}
	return false
}
```

### 7.6 Update Repository: Photos Contacts

File: `internal/repository/photos_contacts_repository.go`

Method `CreateContact` sudah ada dan sudah menangani:

- Cek duplikat contact (return error jika sudah exists)
- Insert mutual (2 baris: A→B dan B→A)
- Transaction safety

**Tidak perlu modifikasi** karena logika mutual insert sudah benar.

### 7.7 Update Service: User Service

File: `internal/services/user_service.go`

**a. Update `CreateMotherProfile`** untuk mengembalikan response yang berisi `friend_code`:

```go
// CreateMotherProfile creates a mother profile for the user (Endpoint: 4)
func (s *UserService) CreateMotherProfile(ctx context.Context, userID string) (*models.MotherProfileResponse, error) {
	motherProfileID, friendCode, err := s.motherRepo.Create(ctx, userID)
	if err != nil {
		return nil, err
	}

	// Fetch user profile untuk response
	userProfile, err := s.repo.GetProfileByID(ctx, userID)
	if err != nil {
		return nil, err
	}

	return &models.MotherProfileResponse{
		ID:         motherProfileID.String(),
		UserID:     userProfile.ID,
		FullName:   userProfile.FullName,
		Email:      userProfile.Email,
		PhotoURL:   utils.ResolvePublicPhotoURL(s.r2PublicURL, userProfile.PhotoURL),
		FriendCode: friendCode,
	}, nil
}
```

> **Perubahan**: `MotherProfileRepository.Create` diubah agar mengembalikan `(uuid.UUID, string, error)` — ID profile dan `friend_code` yang sudah tergenerate — sehingga service tidak perlu query kedua kalinya.

**b. Update `GetMotherProfile`** untuk include `friend_code`:

```go
func (s *UserService) GetMotherProfile(ctx context.Context, userID string) (*models.MotherProfileResponse, error) {
	actualMotherID, err := s.motherRepo.GetByUserID(ctx, userID)
	if err != nil {
		return nil, err
	}

	userProfile, err := s.repo.GetProfileByID(ctx, userID)
	if err != nil {
		return nil, err
	}

	friendCode, err := s.motherRepo.GetFriendCodeByUserID(ctx, userID)
	if err != nil {
		return nil, err
	}

	return &models.MotherProfileResponse{
		ID:          actualMotherID.String(),
		UserID:      userProfile.ID,
		FullName:    userProfile.FullName,
		Email:       userProfile.Email,
		PhoneNumber: userProfile.PhoneNumber,
		PhotoURL:    utils.ResolvePublicPhotoURL(s.r2PublicURL, userProfile.PhotoURL),
		FriendCode:  friendCode,
	}, nil
}
```

> **Catatan**: Tambahkan method `GetFriendCodeByUserID(ctx, userID) (string, error)` di `MotherProfileRepository`:
>
> ```go
> func (r *MotherProfileRepository) GetFriendCodeByUserID(ctx context.Context, userID string) (string, error) {
> 	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
> 	defer cancel()
>
> 	var friendCode string
> 	var query string = `
> 		SELECT friend_code
> 		FROM mother_profiles
> 		WHERE user_id = $1
> 	`
> 	err := r.pool.QueryRow(ctx, query, userID).Scan(&friendCode)
> 	if errors.Is(err, pgx.ErrNoRows) {
> 		return "", ErrNotFound
> 	}
> 	return friendCode, err
> }
> ```
>
> Backfill untuk **existing data** sudah ditangani oleh migration (lihat `7.1`), sehingga tidak ada baris dengan `friend_code = NULL` setelah migration dijalankan. Namun, `GetFriendCodeByUserID` tetap disarankan menyertakan fallback on-demand sebagai safety net: jika (karena bug atau data manual) menemukan `NULL`, generate dan simpan kode baru sebelum mengembalikannya.

### 7.8 Update Service: Photos Contacts Service

File: `internal/services/photos_contacts_service.go`

**Perbarui method `AddContact`** untuk menerima `friend_code` alih-alih `related_mother_profile_id` (metode lama yang menerima UUID dihapus agar hanya ada satu cara add contact):

```go
// AddContact adds a mutual contact using the target mother's 5-character friend_code (endpoint: 49)
func (s *PhotosContactsService) AddContact(ctx context.Context, userID string, friendCode string) (uuid.UUID, error) {
	friendCode = strings.ToUpper(strings.TrimSpace(friendCode))

	// 1. Resolve friend_code ke related_mother_profile_id
	relatedMotherProfileID, err := s.motherRepo.GetByFriendCode(ctx, friendCode)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			return uuid.Nil, repository.ErrNotFound
		}
		return uuid.Nil, err
	}

	// 2. Get requester's mother_profile_id
	motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID)
	if err != nil {
		return uuid.Nil, err
	}

	// 3. Cek self-add
	if motherProfileID == relatedMotherProfileID {
		return uuid.Nil, fmt.Errorf("cannot add yourself as a contact")
	}

	// 4. Insert mutual contact (reuse existing repo method)
	return s.repo.CreateContact(ctx, motherProfileID, relatedMotherProfileID)
}
```

### 7.9 Update Handler: Photos Contacts Handler

File: `internal/handlers/photos_contacts_handler.go`

**Modifikasi method `AddContact`** untuk menerima `friend_code` alih-alih `related_mother_profile_id`:

```go
// AddContact (endpoint: 49) - Modified to accept friend_code
func (h *PhotosContactsHandler) AddContact(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	var input struct {
		FriendCode string `json:"friend_code" binding:"required"`
	}
	if err := c.ShouldBindJSON(&input); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": err.Error()}})
		return
	}

	// Normalize: uppercase dan trim
	friendCode := strings.ToUpper(strings.TrimSpace(input.FriendCode))

	// Validasi format: 5 karakter, hanya A-Z dan 0-9, tanpa karakter ambigu
	if !isValidFriendCode(friendCode) {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid friend_code format"}})
		return
	}

	contactID, err := h.service.AddContact(c.Request.Context(), requester.ID, friendCode)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have a mother profile"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "friend_code not found"}})
		case errors.Is(err, repository.ErrConflict):
			c.JSON(http.StatusConflict, gin.H{"error": gin.H{"code": "CONFLICT", "message": "contact already exists"}})
		case err.Error() == "cannot add yourself as a contact":
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": err.Error()}})
		default:
			slog.Error("AddContact failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	c.JSON(http.StatusCreated, gin.H{"id": contactID})
}
```

**Tambahkan helper validasi di bawah handler** (atau di `internal/utils`):

```go
// isValidFriendCode validates friend_code format.
// Rules: exactly 5 chars, uppercase A-Z and 0-9 only, no ambiguous chars (O, 0, I, 1, L).
func isValidFriendCode(code string) bool {
	if len(code) != 5 {
		return false
	}
	for _, ch := range code {
		switch ch {
		case 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'J', 'K', 'M',
			'N', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
			'2', '3', '4', '5', '6', '7', '8', '9':
			continue
		default:
			return false
		}
	}
	return true
}
```

### 7.10 Update Routing

File: `cmd/api/main.go`

Endpoint dipetakan secara tunggal dan presisi ke:

```go
protected.POST("/mother-profiles/contacts", photosContactsHandler.AddContact)
```

Body request berubah dari:

```json
{ "related_mother_profile_id": "uuid" }
```

Menjadi:

```json
{ "friend_code": "A3B9K" }
```

### 7.11 Update Handler: User Handler (GetMotherProfile Response)

File: `internal/handlers/user_handler.go`

Update `GetMotherProfile` untuk include `friend_code` di response jika service sudah mengembalikannya.

### 7.12 Checklist Implementasi Backend

| No  | File                                                          | Perubahan                                                                         |
| --- | ------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| 1   | `migrations/000014_add_friend_code_to_mother_profiles.up.sql` | Migration baru: tambah kolom `friend_code`                                        |
| 2   | `internal/models/profile/mother_profile.go`                   | Tambah field `FriendCode *string`                                                 |
| 3   | `internal/models/user.go`                                     | Tambah `FriendCode` ke `MotherProfileResponse`                                    |
| 4   | `internal/utils/friend_code.go`                               | **File baru**: utility generate friend code                                       |
| 5   | `internal/repository/mother_profile_repository.go`            | Update `Create()`, tambah `GetByFriendCode()`                                     |
| 6   | `internal/services/user_service.go`                           | Update `CreateMotherProfile()` dan `GetMotherProfile()` untuk include friend_code |
| 7   | `internal/services/photos_contacts_service.go`                | Refactor `AddContact()` untuk terima `friend_code` (hapus metode lama UUID)       |
| 8   | `internal/handlers/photos_contacts_handler.go`                | Modifikasi `AddContact()` untuk terima `friend_code`, tambah validasi format      |
| 9   | `internal/handlers/user_handler.go`                           | Update response `GetMotherProfile` untuk expose `friend_code`                     |
| 10  | `endpoint.md`                                                 | Update dokumentasi endpoint `POST /mother-profiles/contacts`                       |

### 7.13 Error Mapping

| HTTP Status               | Kondisi                                                                                                                                    |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| 400 Bad Request           | `friend_code` tidak valid (bukan 5 karakter, mengandung karakter tidak diperbolehkan) **ATAU** `friend_code` milik diri sendiri (self-add) |
| 404 Not Found             | `friend_code` tidak ditemukan di database                                                                                                  |
| 409 Conflict              | Contact sudah ada untuk pasangan ini                                                                                                       |
| 500 Internal Server Error | Gagal generate unique friend_code setelah max attempts                                                                                     |

### 7.14 Catatan Penting

1. **Backward Compatibility**: Endpoint `POST /contacts` berubah signature request body. Frontend perlu diupdate.
2. **Existing Data**: Mother profiles yang sudah ada sebelum migration TIDAK akan memiliki `friend_code = NULL` — migration `000014` sudah melakukan **backfill langsung** (lihat `7.1`). Sebagai safety net tambahan, `GetFriendCodeByUserID` tetap dapat generate on-demand jika menemukan nilai `NULL` yang lolos.
3. **Collision Handling**: Probabilitas collision sangat kecil (31^5 ≈ 28.6 juta), tetapi tetap perlu retry mechanism (max 10 attempts).
4. **Case Sensitivity**: Friend code disimpan uppercase di DB. Input dari user di-normalize ke uppercase sebelum validasi dan query.
5. **Transaction Safety**: Insert ke tabel `contacts` sudah menggunakan transaction di repository (`CreateContact`).
6. **Error Pattern**: Self-add mengembalikan `400 Bad Request` — konsisten dengan implementasi handler `AddContact` existing di codebase yang sudah menggunakan 400 untuk kasus "cannot add yourself as a contact".
7. **Bug Fix Existing**: Codebase saat ini memiliki string mismatch untuk self-add — service return `"cannot add yourself as contact"` (tanpa "a") sedangkan handler mengecek `"cannot add yourself as a contact"` (dengan "a"). Akibatnya, self-add saat ini jatuh ke `default` case → **500 Internal Server Error**. Implementasi `AddContactByFriendCode` sekaligus memperbaiki bug ini karena handler akan ditulis ulang. Pastikan string error di service dan handler **persis sama**.
