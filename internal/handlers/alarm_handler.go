package handlers

import (
	"errors"
	"log/slog"
	"net/http"

	"nusagizi_be/internal/models"
	"nusagizi_be/internal/models/alarm"
	"nusagizi_be/internal/repository"
	"nusagizi_be/internal/services"

	"github.com/gin-gonic/gin"
)

type AlarmHandler struct {
	service *services.AlarmService
}

func NewAlarmHandler(service *services.AlarmService) *AlarmHandler {
	return &AlarmHandler{service: service}
}

// GetAlarms (Endpoint: 68)
func (h *AlarmHandler) GetAlarms(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	alarms, err := h.service.GetAlarms(c.Request.Context(), requester.ID)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have a mother profile"}})
		default:
			slog.Error("GetAlarms failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	if alarms == nil {
		alarms = []alarm.AlarmResponse{}
	}
	c.JSON(http.StatusOK, alarms)
}

// ToggleAlarm (Endpoint: 69)
func (h *AlarmHandler) ToggleAlarm(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	mealTime := c.Param("meal_time")
	switch mealTime {
	case "breakfast", "morning_snack", "lunch", "afternoon_snack", "dinner":
	default:
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid meal_time parameter"}})
		return
	}

	updatedAlarm, err := h.service.ToggleAlarm(c.Request.Context(), requester.ID, mealTime)
	if err != nil {
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have a mother profile"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "meal alarm not found"}})
		default:
			slog.Error("ToggleAlarm failed", "error", err)
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		}
		return
	}

	c.JSON(http.StatusOK, updatedAlarm)
}
