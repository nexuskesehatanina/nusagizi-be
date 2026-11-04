package services

import (
	"context"
	"fmt"
	"log/slog"
	"time"

	"nusagizi_be/internal/models/medical"
	"nusagizi_be/internal/repository"

	"github.com/google/uuid"
)

type MedicalService struct {
	repo        *repository.MedicalRepository
	motherRepo  *repository.MotherProfileRepository
	childRepo   *repository.ChildRepository
	menuService *MenuService
}

func NewMedicalService(
	repo *repository.MedicalRepository,
	motherRepo *repository.MotherProfileRepository,
	childRepo *repository.ChildRepository,
	menuService *MenuService,
) *MedicalService {
	return &MedicalService{
		repo:        repo,
		motherRepo:  motherRepo,
		childRepo:   childRepo,
		menuService: menuService,
	}
}

// GetMedicalNotes (Endpoint: 56 & 57)
func (s *MedicalService) GetMedicalNotes(ctx context.Context, userID string, status string, childName *string, month *int) ([]medical.MedicalNoteResponse, error) {
	motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID)
	if err != nil {
		return nil, err
	}

	if status != "active" && status != "history" {
		return nil, fmt.Errorf("status must be active or history")
	}

	if month != nil && (*month < 1 || *month > 12) {
		return nil, fmt.Errorf("month must be between 1 and 12")
	}

	return s.repo.GetMedicalNotes(ctx, motherProfileID, status, childName, month)
}

// GetMedicalNoteDetail (Endpoint: 58)
func (s *MedicalService) GetMedicalNoteDetail(ctx context.Context, userID string, noteID uuid.UUID) (*medical.MedicalNoteDetailResponse, error) {
	childID, err := s.repo.GetChildIDByNoteID(ctx, noteID)
	if err != nil {
		return nil, err
	}
	if err := checkMotherOwnership(ctx, userID, childID, s.motherRepo, s.childRepo); err != nil {
		return nil, err
	}
	return s.repo.GetMedicalNoteDetail(ctx, noteID)
}

// CreateMedicalNote (Endpoint: 59)
func (s *MedicalService) CreateMedicalNote(ctx context.Context, userID string, input *medical.CreateMedicalNoteInput) (uuid.UUID, error) {
	if err := checkMotherOwnership(ctx, userID, input.ChildID, s.motherRepo, s.childRepo); err != nil {
		return uuid.Nil, err
	}

	noteID, err := s.repo.CreateMedicalNote(ctx, input)
	if err != nil {
		return uuid.Nil, err
	}

	// Hook: Trigger generate menu intervensi dokter secara asinkron dengan Retry & Backoff
	if s.menuService != nil {
		go func() {
			const maxRetries = 3
			backoff := 5 * time.Second

			for attempt := 1; attempt <= maxRetries; attempt++ {
				bgCtx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
				err := s.menuService.GenerateFromMedical(bgCtx, userID)
				cancel()

				if err == nil {
					slog.Info("menu successfully regenerated from medical note", "user_id", userID, "attempt", attempt)
					return
				}

				slog.Warn("generate from medical failed, retrying...", "attempt", attempt, "max", maxRetries, "error", err)

				if attempt < maxRetries {
					time.Sleep(backoff)
					backoff *= 2
				}
			}

			slog.Error("all retries exhausted for generate menu from medical note", "user_id", userID)
		}()
	}

	return noteID, nil
}

// UpdateMedicalNote (Endpoint: 60)
func (s *MedicalService) UpdateMedicalNote(ctx context.Context, userID string, noteID uuid.UUID, input *medical.UpdateMedicalNoteInput) error {
	childID, err := s.repo.GetChildIDByNoteID(ctx, noteID)
	if err != nil {
		return err
	}
	if err := checkMotherOwnership(ctx, userID, childID, s.motherRepo, s.childRepo); err != nil {
		return err
	}
	if err := s.repo.UpdateMedicalNote(ctx, noteID, input); err != nil {
		return err
	}

	// Hook: Trigger generate menu intervensi dokter secara asinkron dengan Retry & Backoff
	if s.menuService != nil {
		go func() {
			const maxRetries = 3
			backoff := 5 * time.Second

			for attempt := 1; attempt <= maxRetries; attempt++ {
				bgCtx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
				err := s.menuService.GenerateFromMedical(bgCtx, userID)
				cancel()

				if err == nil {
					slog.Info("menu successfully regenerated after medical note update", "user_id", userID, "note_id", noteID, "attempt", attempt)
					return
				}

				slog.Warn("generate from medical failed after update, retrying...", "attempt", attempt, "max", maxRetries, "error", err)

				if attempt < maxRetries {
					time.Sleep(backoff)
					backoff *= 2
				}
			}

			slog.Error("all retries exhausted for generate menu after medical note update", "user_id", userID, "note_id", noteID)
		}()
	}

	return nil
}

// DeleteMedicalNote (Endpoint: 61)
func (s *MedicalService) DeleteMedicalNote(ctx context.Context, userID string, noteID uuid.UUID) error {
	childID, err := s.repo.GetChildIDByNoteID(ctx, noteID)
	if err != nil {
		return err
	}
	if err := checkMotherOwnership(ctx, userID, childID, s.motherRepo, s.childRepo); err != nil {
		return err
	}
	return s.repo.DeleteMedicalNote(ctx, noteID)
}
