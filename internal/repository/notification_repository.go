package repository

import (
	"context"
	"errors"
	"time"

	"nusagizi_be/internal/models/notification"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type NotificationRepository struct {
	pool *pgxpool.Pool
}

func NewNotificationRepository(pool *pgxpool.Pool) *NotificationRepository {
	return &NotificationRepository{pool: pool}
}

// GetNotifications returns all notifications for a user.
func (r *NotificationRepository) GetNotifications(ctx context.Context, userID string) ([]notification.NotificationResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	query := `
		SELECT id, title, message, notification_type, created_at
		FROM notifications
		WHERE user_id = $1
		ORDER BY created_at DESC
	`

	rows, err := r.pool.Query(ctx, query, userID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var results []notification.NotificationResponse
	for rows.Next() {
		var res notification.NotificationResponse
		if err := rows.Scan(&res.ID, &res.Title, &res.Message, &res.NotificationType, &res.CreatedAt); err != nil {
			return nil, err
		}
		results = append(results, res)
	}
	return results, rows.Err()
}

// GetLatestNotification returns the most recent notification for a user.
func (r *NotificationRepository) GetLatestNotification(ctx context.Context, userID string) (*notification.NotificationResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	query := `
		SELECT id, title, message, notification_type, created_at
		FROM notifications
		WHERE user_id = $1
		ORDER BY created_at DESC
		LIMIT 1
	`
	var res notification.NotificationResponse
	err := r.pool.QueryRow(ctx, query, userID).Scan(&res.ID, &res.Title, &res.Message, &res.NotificationType, &res.CreatedAt)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}
	return &res, nil
}

// CreateNotification inserts a notification record into the notifications table.
func (r *NotificationRepository) CreateNotification(ctx context.Context, userID, title, message, notifType string) error {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	query := `
		INSERT INTO notifications (user_id, title, message, notification_type, created_at, updated_at)
		VALUES ($1, $2, $3, $4::notification_type, now(), now())
	`
	_, err := r.pool.Exec(ctx, query, userID, title, message, notifType)
	return err
}

// UsersWithoutPhotoToday returns mother recipients and child info for active children
// who do not have any photos uploaded today (WIB calendar day).
func (r *NotificationRepository) UsersWithoutPhotoToday(ctx context.Context, startWIB, endWIB time.Time) ([]notification.ReminderCandidate, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	query := `
		SELECT u.id::text AS user_id, c.id::text AS child_id, c.full_name AS child_name
		FROM users u
		JOIN mother_profiles mp ON mp.user_id = u.id
		JOIN children c ON c.mother_profile_id = mp.id AND c.deleted_at IS NULL
		WHERE NOT EXISTS (
			SELECT 1 FROM child_photos cp
			WHERE cp.child_id = c.id
				AND cp.created_at >= $1
				AND cp.created_at < $2
		)
		ORDER BY u.id, c.id
	`

	rows, err := r.pool.Query(ctx, query, startWIB, endWIB)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var candidates []notification.ReminderCandidate
	for rows.Next() {
		var c notification.ReminderCandidate
		if err := rows.Scan(&c.UserID, &c.ChildID, &c.ChildName); err != nil {
			return nil, err
		}
		candidates = append(candidates, c)
	}
	return candidates, rows.Err()
}

// CaregiversWithoutPhotoToday returns caregiver recipients and child info for active children
// who do not have any photos uploaded today (WIB calendar day).
func (r *NotificationRepository) CaregiversWithoutPhotoToday(ctx context.Context, startWIB, endWIB time.Time) ([]notification.ReminderCandidate, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	query := `
		SELECT DISTINCT
			u.id::text AS user_id,
			c.id::text AS child_id,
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
					AND p.created_at < $2
			)
		ORDER BY user_id, child_id
	`

	rows, err := r.pool.Query(ctx, query, startWIB, endWIB)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var candidates []notification.ReminderCandidate
	for rows.Next() {
		var c notification.ReminderCandidate
		if err := rows.Scan(&c.UserID, &c.ChildID, &c.ChildName); err != nil {
			return nil, err
		}
		candidates = append(candidates, c)
	}
	return candidates, rows.Err()
}

// ParentsWithoutGrowthThisMonth returns mother recipients and child info for active children
// who have no growth report records for the current calendar month.
func (r *NotificationRepository) ParentsWithoutGrowthThisMonth(ctx context.Context, startMonth, endMonth time.Time) ([]notification.ReminderCandidate, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	startDateStr := startMonth.Format("2006-01-02")
	endDateStr := endMonth.Format("2006-01-02")

	query := `
		SELECT u.id::text AS user_id, c.id::text AS child_id, c.full_name AS child_name
		FROM users u
		JOIN mother_profiles mp ON mp.user_id = u.id
		JOIN children c ON c.mother_profile_id = mp.id AND c.deleted_at IS NULL
		WHERE NOT EXISTS (
			SELECT 1 FROM child_growth_reports cgr
			WHERE cgr.child_id = c.id
				AND cgr.measured_at >= $1::date
				AND cgr.measured_at < $2::date
		)
		ORDER BY user_id, child_id
	`

	rows, err := r.pool.Query(ctx, query, startDateStr, endDateStr)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var candidates []notification.ReminderCandidate
	for rows.Next() {
		var c notification.ReminderCandidate
		if err := rows.Scan(&c.UserID, &c.ChildID, &c.ChildName); err != nil {
			return nil, err
		}
		candidates = append(candidates, c)
	}
	return candidates, rows.Err()
}

// ParentsDueForKPSP returns mother recipients and child info for active children
// whose latest screening has next_check_date < today (overdue/due) or who have never been screened.
func (r *NotificationRepository) ParentsDueForKPSP(ctx context.Context, todayWIB time.Time) ([]notification.ReminderCandidate, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	todayStr := todayWIB.Format("2006-01-02")

	query := `
		SELECT u.id::text AS user_id, c.id::text AS child_id, c.full_name AS child_name
		FROM users u
		JOIN mother_profiles mp ON mp.user_id = u.id
		JOIN children c ON c.mother_profile_id = mp.id AND c.deleted_at IS NULL
		LEFT JOIN LATERAL (
			SELECT cdr.next_check_date
			FROM child_development_reports cdr
			WHERE cdr.child_id = c.id
			ORDER BY cdr.created_at DESC
			LIMIT 1
		) latest_cdr ON true
		WHERE latest_cdr.next_check_date IS NULL OR latest_cdr.next_check_date < $1::date
		ORDER BY user_id, child_id
	`

	rows, err := r.pool.Query(ctx, query, todayStr)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var candidates []notification.ReminderCandidate
	for rows.Next() {
		var c notification.ReminderCandidate
		if err := rows.Scan(&c.UserID, &c.ChildID, &c.ChildName); err != nil {
			return nil, err
		}
		candidates = append(candidates, c)
	}
	return candidates, rows.Err()
}

// GetActiveMothersByMealTime returns user IDs of mothers who have an active meal alarm
// for the given meal time (e.g. 'breakfast', 'morning_snack', 'lunch', 'afternoon_snack', 'dinner').
func (r *NotificationRepository) GetActiveMothersByMealTime(ctx context.Context, mealTime string) ([]string, error) {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	query := `
		SELECT DISTINCT u.id::text
		FROM users u
		JOIN mother_profiles mp ON mp.user_id = u.id
		JOIN mother_meal_alarms mma ON mma.mother_id = mp.id
		WHERE mma.meal_time = $1::meal_time_type
			AND mma.is_active = TRUE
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
		WHERE ce.deleted_at IS NULL
			AND mma.meal_time = $1::meal_time_type
			AND mma.is_active = TRUE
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

// GetCaregiverPhotoNotifContext retrieves the mother's user ID, child name, and caregiver name
// when a caregiver uploads a photo for a child.
func (r *NotificationRepository) GetCaregiverPhotoNotifContext(ctx context.Context, caregiverUserID string, childID uuid.UUID) (*notification.CaregiverPhotoNotifContext, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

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
	var result notification.CaregiverPhotoNotifContext
	err := r.pool.QueryRow(ctx, query, caregiverUserID, childID).Scan(
		&result.MotherUserID,
		&result.ChildName,
		&result.CaregiverName,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}
	return &result, nil
}

// GetMealChecklistNotifContext retrieves notification data for all active parties linked to a child, while requesterUserID identifies the actor and recipients are filtered in the notification service so the requester never receives their own update.
func (r *NotificationRepository) GetMealChecklistNotifContext(ctx context.Context, requesterUserID string, childID uuid.UUID, recipeID uuid.UUID) (*notification.MealChecklistNotifContext, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	// Query 1: ambil ID dan nama mother, serta nama anak.
	queryChild := `
		SELECT mp.user_id::text, c.full_name, COALESCE(u.full_name, 'Orang Tua')
		FROM children c
		JOIN mother_profiles mp ON mp.id = c.mother_profile_id
		JOIN users u            ON u.id = mp.user_id
		WHERE c.id = $1
			AND c.deleted_at IS NULL
	`
	var motherUserID, childName, motherName string
	err := r.pool.QueryRow(ctx, queryChild, childID).Scan(&motherUserID, &childName, &motherName)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}

	// Query 2: ambil nama pengirim dan role-nya terhadap child.
	queryRequester := `
		SELECT
			COALESCE(u.full_name, CASE
				WHEN mp.user_id IS NOT NULL THEN 'Orang Tua'
				ELSE 'Pengasuh'
			END),
			CASE
				WHEN mp.user_id IS NOT NULL THEN 'mother'
				ELSE 'caregiver'
			END
		FROM users u
		LEFT JOIN mother_profiles mp
			ON mp.user_id = u.id
			AND mp.id = (SELECT mother_profile_id FROM children WHERE id = $2)
		WHERE u.id = $1
	`
	var requesterName, requesterRole string
	err = r.pool.QueryRow(ctx, queryRequester, requesterUserID, childID).Scan(&requesterName, &requesterRole)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}

	// Query 3: ambil meal_time dari resep.
	queryRecipe := `
		SELECT COALESCE(meal_time::text, '')
		FROM recipes
		WHERE id = $1
	`
	var mealTime string
	err = r.pool.QueryRow(ctx, queryRecipe, recipeID).Scan(&mealTime)
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return nil, err
	}

	// Query 4: ambil semua user ID caregiver dengan engagement aktif.
	queryCaregivers := `
		SELECT u.id::text
		FROM caregiver_engagements ce
		JOIN caregiver_profiles cp ON cp.id = ce.caregiver_profile_id
		JOIN users u               ON u.id = cp.user_id
		WHERE ce.child_id = $1
			AND ce.deleted_at IS NULL
	`
	rows, err := r.pool.Query(ctx, queryCaregivers, childID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var caregiverUserIDs []string
	for rows.Next() {
		var uid string
		if err := rows.Scan(&uid); err != nil {
			return nil, err
		}
		caregiverUserIDs = append(caregiverUserIDs, uid)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}

	return &notification.MealChecklistNotifContext{
		RequesterName:    requesterName,
		RequesterRole:    requesterRole,
		MotherUserID:     motherUserID,
		MotherName:       motherName,
		ChildName:        childName,
		MealTimeLabel:    mealTimeToLabel(mealTime),
		CaregiverUserIDs: caregiverUserIDs,
	}, nil
}

// mealTimeToLabel converts a database meal_time string into an Indonesian label.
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
