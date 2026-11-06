package notification

import (
	"time"

	"github.com/google/uuid"
)

type NotificationResponse struct {
	ID               uuid.UUID `json:"id"`
	Title            string    `json:"title"`
	Message          string    `json:"message"`
	NotificationType string    `json:"notification_type"`
	CreatedAt        time.Time `json:"created_at"`
}

type ReminderCandidate struct {
	UserID    string
	ChildID   string
	ChildName string
}

type CaregiverPhotoNotifContext struct {
	MotherUserID  string
	ChildName     string
	CaregiverName string
}

type MealChecklistNotifContext struct {
	RequesterName    string
	RequesterRole    string
	MotherUserID     string
	MotherName       string
	ChildName        string
	MealTimeLabel    string
	CaregiverUserIDs []string
}
