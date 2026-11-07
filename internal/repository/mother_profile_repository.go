package repository

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"math/big"
	"time"

	"nusagizi_be/internal/models"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type MotherProfileRepository struct {
	pool *pgxpool.Pool
}

func NewMotherProfileRepository(pool *pgxpool.Pool) *MotherProfileRepository {
	return &MotherProfileRepository{pool: pool}
}

// GetByUserID returns the mother_profile ID for a given users.id.
// Used internally by the child service to obtain the mother's profile ID from a user ID.
func (r *MotherProfileRepository) GetByUserID(ctx context.Context, userID string) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var motherProfileID uuid.UUID
	var query string = `
		SELECT id 
		FROM mother_profiles 
		WHERE user_id = $1`

	err := r.pool.QueryRow(ctx, query, userID).Scan(&motherProfileID)

	if errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, ErrNotFound
	}
	return motherProfileID, err
}

func (r *MotherProfileRepository) Create(ctx context.Context, userID string) (uuid.UUID, string, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	newID := uuid.New()
	const maxAttempts = 10
	var friendCode string

	for attempt := 0; attempt < maxAttempts; attempt++ {
		friendCode = generateFriendCode()
		query := `
			INSERT INTO mother_profiles (id, user_id, friend_code)
			VALUES ($1, $2, $3)
		`
		_, err := r.pool.Exec(ctx, query, newID, userID, friendCode)
		if err == nil {
			return newID, friendCode, nil
		}
		if !isUniqueViolation(err) {
			return uuid.Nil, "", err
		}
	}
	return uuid.Nil, "", fmt.Errorf("failed to generate unique friend_code after %d attempts", maxAttempts)
}

// GetByFriendCode resolves a friend_code to the mother_profile UUID.
func (r *MotherProfileRepository) GetByFriendCode(ctx context.Context, friendCode string) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var motherProfileID uuid.UUID
	query := `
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

// GetFriendCodeByUserID returns the friend_code for the mother_profile belonging to the given user.
func (r *MotherProfileRepository) GetFriendCodeByUserID(ctx context.Context, userID string) (*string, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var friendCode *string
	query := `
		SELECT friend_code
		FROM mother_profiles
		WHERE user_id = $1
	`
	err := r.pool.QueryRow(ctx, query, userID).Scan(&friendCode)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrNotFound
	}
	return friendCode, err
}

// GetAllForMenuCron returns all mother profiles with their last_menu_generate_date for menu generation cron processing.
func (r *MotherProfileRepository) GetAllForMenuCron(ctx context.Context) ([]models.MotherProfileForMenuCron, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	query := `
		SELECT id, user_id, last_menu_generate_date
		FROM mother_profiles
	`
	rows, err := r.pool.Query(ctx, query)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var list []models.MotherProfileForMenuCron
	for rows.Next() {
		var row models.MotherProfileForMenuCron
		if err := rows.Scan(&row.ID, &row.UserID, &row.LastMenuGenerateDate); err != nil {
			return nil, err
		}
		list = append(list, row)
	}
	return list, rows.Err()
}

// UpdateLastMenuGenerateDate updates last_menu_generate_date for a mother profile.
func (r *MotherProfileRepository) UpdateLastMenuGenerateDate(ctx context.Context, motherProfileID uuid.UUID, date time.Time) error {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	query := `
		UPDATE mother_profiles
		SET last_menu_generate_date = $1, updated_at = now()
		WHERE id = $2
	`
	_, err := r.pool.Exec(ctx, query, date, motherProfileID)
	return err
}

// GetCaregiverUserIDsByMotherProfileID returns the user IDs of active caregivers for children belonging to this mother.
func (r *MotherProfileRepository) GetCaregiverUserIDsByMotherProfileID(ctx context.Context, motherProfileID uuid.UUID) ([]string, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	query := `
		SELECT DISTINCT cp.user_id::text
		FROM children c
		JOIN caregiver_engagements ce ON ce.child_id = c.id AND ce.deleted_at IS NULL
		JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
		WHERE c.mother_profile_id = $1 AND c.deleted_at IS NULL
	`
	rows, err := r.pool.Query(ctx, query, motherProfileID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var caregiverIDs []string
	for rows.Next() {
		var uid string
		if err := rows.Scan(&uid); err != nil {
			return nil, err
		}
		caregiverIDs = append(caregiverIDs, uid)
	}
	return caregiverIDs, rows.Err()
}

// GetCaregiverUserIDsByChildID returns the user IDs of active caregivers linked to a specific child.
func (r *MotherProfileRepository) GetCaregiverUserIDsByChildID(ctx context.Context, childID uuid.UUID) ([]string, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	query := `
		SELECT DISTINCT cp.user_id::text
		FROM caregiver_engagements ce
		JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
		WHERE ce.child_id = $1 AND ce.deleted_at IS NULL
	`
	rows, err := r.pool.Query(ctx, query, childID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var caregiverIDs []string
	for rows.Next() {
		var uid string
		if err := rows.Scan(&uid); err != nil {
			return nil, err
		}
		caregiverIDs = append(caregiverIDs, uid)
	}
	return caregiverIDs, rows.Err()
}

// ================================== HELPER FUNCTION ===================================
// friendCodeChars is the safe character set for friend codes.
// Ambiguous characters O, I, L (similar to 0, 1) are excluded.
const friendCodeChars = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

// generateFriendCode generates a cryptographically random 5-character friend code.
func generateFriendCode() string {
	const length = 5
	result := make([]byte, length)
	max := big.NewInt(int64(len(friendCodeChars)))
	for i := range length {
		n, _ := rand.Int(rand.Reader, max)
		if n == nil {
			result[i] = friendCodeChars[i%len(friendCodeChars)]
			continue
		}
		result[i] = friendCodeChars[n.Int64()]
	}
	return string(result)
}
