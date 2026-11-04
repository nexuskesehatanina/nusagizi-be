package handlers

import (
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"strings"
	"time"

	"nusagizi_be/internal/models"
	"nusagizi_be/internal/models/medical"
	"nusagizi_be/internal/repository"
	"nusagizi_be/internal/services"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
)

type MedicalHandler struct {
	service *services.MedicalService
}

func NewMedicalHandler(service *services.MedicalService) *MedicalHandler {
	return &MedicalHandler{service: service}
}

// GetMedicalNotes (Endpoint: 56 & 57)
func (h *MedicalHandler) GetMedicalNotes(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	// Get status, child_name, and month from query params
	status := c.Query("status")
	childNameStr := c.Query("child_name")
	monthStr := c.Query("month")

	// Validate input status
	switch status {
	case "active", "history":
	default:
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "status must be active or history"}})
		return
	}

	var childName *string
	if childNameStr != "" {
		childName = &childNameStr
	}

	// Validate input month
	var month *int
	if monthStr != "" {
		m, err := strconv.Atoi(monthStr)
		if err != nil || m < 1 || m > 12 {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "month must be between 1 and 12"}})
			return
		}
		month = &m
	}

	notes, err := h.service.GetMedicalNotes(c.Request.Context(), requester.ID, status, childName, month)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have a mother profile"}})
		default:
			slog.Error("GetMedicalNotes failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	if notes == nil {
		notes = []medical.MedicalNoteResponse{}
	}
	c.JSON(http.StatusOK, notes)
}

// GetMedicalNoteDetail (Endpoint: 58)
func (h *MedicalHandler) GetMedicalNoteDetail(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	noteID, err := uuid.Parse(c.Param("medical_note_id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid medical_note_id format"}})
		return
	}

	note, err := h.service.GetMedicalNoteDetail(c.Request.Context(), requester.ID, noteID)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have permission to view this medical note"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "medical note not found"}})
		default:
			slog.Error("GetMedicalNoteDetail failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	c.JSON(http.StatusOK, note)
}

// CreateMedicalNote (Endpoint: 59)
func (h *MedicalHandler) CreateMedicalNote(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	var input medical.CreateMedicalNoteInput
	if err := c.ShouldBindJSON(&input); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": err.Error()}})
		return
	}

	// Validate child_id
	if input.ChildID == uuid.Nil {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "child_id cannot be empty"}})
		return
	}

	// Validate doctor_name (NOT NULL)
	if strings.TrimSpace(input.DoctorName) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "doctor_name cannot be empty"}})
		return
	}

	// Validate str_number (NOT NULL)
	if strings.TrimSpace(input.STRNumber) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "str_number cannot be empty"}})
		return
	}

	// Validate start_date (NOT NULL)
	if strings.TrimSpace(input.StartDate) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "start_date cannot be empty"}})
		return
	}
	if _, err := time.Parse(models.DateLayout, input.StartDate); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid start_date format, must be DD-MM-YYYY"}})
		return
	}

	// Validate end_date (NOT NULL)
	if strings.TrimSpace(input.EndDate) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "end_date cannot be empty"}})
		return
	}
	if _, err := time.Parse(models.DateLayout, input.EndDate); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid end_date format, must be DD-MM-YYYY"}})
		return
	}

	// Validate textures (NOT NULL, min 1)
	if len(input.Textures) == 0 {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "textures cannot be empty, at least one texture is required"}})
		return
	}
	for _, texture := range input.Textures {
		if strings.TrimSpace(texture) == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "texture values cannot be empty"}})
			return
		}
	}

	// Validate primary_intervention_goal (NOT NULL)
	if strings.TrimSpace(input.PrimaryInterventionGoal) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "primary_intervention_goal cannot be empty"}})
		return
	}

	// Validate evaluation_date (NOT NULL)
	if strings.TrimSpace(input.EvaluationDate) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "evaluation_date cannot be empty"}})
		return
	}
	if _, err := time.Parse(models.DateLayout, input.EvaluationDate); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid evaluation_date format, must be DD-MM-YYYY"}})
		return
	}

	// Validate evaluation_target (NOT NULL)
	if strings.TrimSpace(input.EvaluationTarget) == "" {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "evaluation_target cannot be empty"}})
		return
	}

	// Validate daily_nutrition_targets (WAJIB, must be 4 nutrients)
	if len(input.DailyNutritionTargets) == 0 {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "daily_nutrition_targets is required"}})
		return
	}
	if len(input.DailyNutritionTargets) != 4 {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "daily_nutrition_targets must contain exactly 4 nutrients (calorie, protein, fat, carbohydrate)"}})
		return
	}

	// Check for required nutrients and no duplicates
	requiredNutrients := map[medical.NutrientType]bool{
		medical.NutrientCalories:     false,
		medical.NutrientProtein:      false,
		medical.NutrientFat:          false,
		medical.NutrientCarbohydrate: false,
	}

	for _, tgt := range input.DailyNutritionTargets {
		if _, exists := requiredNutrients[tgt.Nutrient]; !exists {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid nutrient type"}})
			return
		}
		if requiredNutrients[tgt.Nutrient] {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "duplicate nutrient found"}})
			return
		}
		requiredNutrients[tgt.Nutrient] = true
	}


	noteID, err := h.service.CreateMedicalNote(c.Request.Context(), requester.ID, &input)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not own this child profile"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "child not found"}})
		default:
			slog.Error("CreateMedicalNote failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	c.JSON(http.StatusCreated, gin.H{"id": noteID})
}

// UpdateMedicalNote (Endpoint: 60)
func (h *MedicalHandler) UpdateMedicalNote(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	noteID, err := uuid.Parse(c.Param("medical_note_id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid medical_note_id format"}})
		return
	}

	var input medical.UpdateMedicalNoteInput
	if err := c.ShouldBindJSON(&input); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": err.Error()}})
		return
	}

	// Validate doctor_name
	if input.DoctorName != nil && strings.TrimSpace(*input.DoctorName) == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "doctor_name cannot be empty"}})
		return
	}

	// Validate str_number
	if input.STRNumber != nil && strings.TrimSpace(*input.STRNumber) == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "str_number cannot be empty"}})
		return
	}

	// Validate start_date
	if input.StartDate != nil {
		if strings.TrimSpace(*input.StartDate) == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "start_date cannot be empty"}})
			return
		}
		if _, err := time.Parse(models.DateLayout, *input.StartDate); err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid start_date format, must be DD-MM-YYYY"}})
			return
		}
	}

	// Validate end_date
	if input.EndDate != nil {
		if strings.TrimSpace(*input.EndDate) == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "end_date cannot be empty"}})
			return
		}
		if _, err := time.Parse(models.DateLayout, *input.EndDate); err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid end_date format, must be DD-MM-YYYY"}})
			return
		}
	}

	/// Validate textures
	if input.Textures != nil {
		if len(*input.Textures) == 0 {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "textures cannot be empty array, at least one texture is required"}})
			return
		}
		for _, texture := range *input.Textures {
			if strings.TrimSpace(texture) == "" {
				c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "texture values cannot be empty"}})
				return
			}
		}
	}


	// Validate primary_intervention_goal
	if input.PrimaryInterventionGoal != nil && strings.TrimSpace(*input.PrimaryInterventionGoal) == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "primary_intervention_goal cannot be empty"}})
		return
	}

	// Validate evaluation_date
	if input.EvaluationDate != nil {
		if strings.TrimSpace(*input.EvaluationDate) == "" {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "evaluation_date cannot be empty"}})
			return
		}
		if _, err := time.Parse(models.DateLayout, *input.EvaluationDate); err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid evaluation_date format, must be DD-MM-YYYY"}})
			return
		}
	}

	// Validate evaluation_target
	if input.EvaluationTarget != nil && strings.TrimSpace(*input.EvaluationTarget) == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "evaluation_target cannot be empty"}})
		return
	}

	// Validate daily_nutrition_targets (WAJIB, must be 4 nutrients)
	if input.DailyNutritionTargets == nil {
		c.JSON(http.StatusUnprocessableEntity, gin.H{"error": gin.H{"code": "VALIDATION_ERROR", "message": "daily_nutrition_targets is required"}})
		return
	}
	if len(*input.DailyNutritionTargets) != 4 {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "daily_nutrition_targets must contain exactly 4 nutrients (calorie, protein, fat, carbohydrate)"}})
		return
	}

	// Check for required nutrients and no duplicates
	requiredNutrients := map[medical.NutrientType]bool{
		medical.NutrientCalories:     false,
		medical.NutrientProtein:      false,
		medical.NutrientFat:          false,
		medical.NutrientCarbohydrate: false,
	}

	for _, tgt := range *input.DailyNutritionTargets {
		if _, exists := requiredNutrients[tgt.Nutrient]; !exists {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid nutrient type"}})
			return
		}
		if requiredNutrients[tgt.Nutrient] {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "duplicate nutrient found"}})
			return
		}
		requiredNutrients[tgt.Nutrient] = true
	}


	err = h.service.UpdateMedicalNote(c.Request.Context(), requester.ID, noteID, &input)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have permission to edit this note"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "medical note not found"}})
		default:
			slog.Error("UpdateMedicalNote failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	c.Status(http.StatusOK)
}

// DeleteMedicalNote (Endpoint: 61)
func (h *MedicalHandler) DeleteMedicalNote(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	noteID, err := uuid.Parse(c.Param("medical_note_id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid medical_note_id format"}})
		return
	}

	err = h.service.DeleteMedicalNote(c.Request.Context(), requester.ID, noteID)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have permission to delete this note"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "medical note not found"}})
		default:
			slog.Error("DeleteMedicalNote failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	c.Status(http.StatusOK)
}
