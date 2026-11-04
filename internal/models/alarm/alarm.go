package alarm

import (
	"time"

	"github.com/google/uuid"
)

type MotherMealAlarm struct {
	ID        uuid.UUID `json:"id" db:"id"`
	MotherID  uuid.UUID `json:"mother_id" db:"mother_id"`
	MealTime  string    `json:"meal_time" db:"meal_time"`
	IsActive  bool      `json:"is_active" db:"is_active"`
	CreatedAt time.Time `json:"created_at" db:"created_at"`
	UpdatedAt time.Time `json:"updated_at" db:"updated_at"`
}

type AlarmResponse struct {
	MealTime string `json:"meal_time"`
	Title    string `json:"title"`
	Time     string `json:"time"`
	IsActive bool   `json:"is_active"`
}
