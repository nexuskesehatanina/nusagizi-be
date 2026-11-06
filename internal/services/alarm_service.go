package services

import (
	"context"
	"fmt"

	"nusagizi_be/internal/models/alarm"
	"nusagizi_be/internal/repository"
)

type AlarmService struct {
	repo       *repository.AlarmRepository
	motherRepo *repository.MotherProfileRepository
}

func NewAlarmService(
	repo *repository.AlarmRepository,
	motherRepo *repository.MotherProfileRepository,
) *AlarmService {
	return &AlarmService{
		repo:       repo,
		motherRepo: motherRepo,
	}
}

// GetAlarms returns all 5 meal alarms for the authenticated mother user.
func (s *AlarmService) GetAlarms(ctx context.Context, authUserID string) ([]alarm.AlarmResponse, error) {
	motherProfileID, err := s.motherRepo.GetByUserID(ctx, authUserID)
	if err != nil {
		return nil, fmt.Errorf("%w: mother profile not found", repository.ErrForbidden)
	}
	return s.repo.GetAlarmsByMotherID(ctx, motherProfileID)
}

// ToggleAlarm toggles the is_active status of a meal alarm for the authenticated mother user.
func (s *AlarmService) ToggleAlarm(ctx context.Context, authUserID string, mealTime string) (*alarm.AlarmResponse, error) {
	motherProfileID, err := s.motherRepo.GetByUserID(ctx, authUserID)
	if err != nil {
		return nil, fmt.Errorf("%w: mother profile not found", repository.ErrForbidden)
	}
	return s.repo.ToggleAlarm(ctx, motherProfileID, mealTime)
}
