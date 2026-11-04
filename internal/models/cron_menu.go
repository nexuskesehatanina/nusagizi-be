package models

import (
	"time"

	"github.com/google/uuid"
)

// MotherProfileForMenuCron represents a mother profile record for the menu generation cron job.
type MotherProfileForMenuCron struct {
	ID                   uuid.UUID  `json:"id" db:"id"`
	UserID               string     `json:"user_id" db:"user_id"`
	LastMenuGenerateDate *time.Time `json:"last_menu_generate_date" db:"last_menu_generate_date"`
}
