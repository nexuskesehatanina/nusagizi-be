package repository

import (
	"context"
	"errors"
	"time"

	"nusagizi_be/internal/models/alarm"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type AlarmRepository struct {
	pool *pgxpool.Pool
}

type mealAlarmDefinition struct {
	title string
	time  string
}

var mealAlarmDefinitions = map[string]mealAlarmDefinition{
	"breakfast":       {title: "Sarapan", time: "07.00 - 08.00"},
	"morning_snack":   {title: "Selingan Siang", time: "10.00 - 11.00"},
	"lunch":           {title: "Makan Siang", time: "12.00 - 13.00"},
	"afternoon_snack": {title: "Selingan Sore", time: "15.00 - 16.00"},
	"dinner":          {title: "Makan Malam", time: "18.00 - 19.00"},
}

func NewAlarmRepository(pool *pgxpool.Pool) *AlarmRepository {
	return &AlarmRepository{pool: pool}
}

// GetAlarmsByMotherID retrieves all five meal alarms for a mother in schedule order.
func (r *AlarmRepository) GetAlarmsByMotherID(ctx context.Context, motherID uuid.UUID) ([]alarm.AlarmResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	const query = `
		SELECT meal_time::text, is_active
		FROM mother_meal_alarms
		WHERE mother_id = $1
		ORDER BY CASE meal_time
			WHEN 'breakfast' THEN 1
			WHEN 'morning_snack' THEN 2
			WHEN 'lunch' THEN 3
			WHEN 'afternoon_snack' THEN 4
			WHEN 'dinner' THEN 5
		END`

	rows, err := r.pool.Query(ctx, query, motherID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	results := make([]alarm.AlarmResponse, 0, 5)
	for rows.Next() {
		var mealTime string
		var isActive bool
		if err := rows.Scan(&mealTime, &isActive); err != nil {
			return nil, err
		}
		definition, ok := mealAlarmDefinitions[mealTime]
		if !ok {
			continue
		}
		results = append(results, alarm.AlarmResponse{
			MealTime: mealTime,
			Title:    definition.title,
			Time:     definition.time,
			IsActive: isActive,
		})
	}
	return results, rows.Err()
}

// ToggleAlarm toggles one meal alarm identified by its meal_time enum value.
func (r *AlarmRepository) ToggleAlarm(ctx context.Context, motherID uuid.UUID, mealTime string) (*alarm.AlarmResponse, error) {
	definition, valid := mealAlarmDefinitions[mealTime]
	if !valid {
		return nil, ErrNotFound
	}

	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	const query = `
		UPDATE mother_meal_alarms
		SET is_active = NOT is_active, updated_at = now()
		WHERE mother_id = $1 AND meal_time = $2::meal_time_type
		RETURNING is_active`

	var isActive bool
	if err := r.pool.QueryRow(ctx, query, motherID, mealTime).Scan(&isActive); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}

	return &alarm.AlarmResponse{
		MealTime: mealTime,
		Title:    definition.title,
		Time:     definition.time,
		IsActive: isActive,
	}, nil
}
