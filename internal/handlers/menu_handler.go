package handlers

import (
	"context"
	"net/http"
	"strings"
	"time"

	"nusagizi_be/internal/models"
	"nusagizi_be/internal/services"
	"nusagizi_be/internal/utils"

	"github.com/gin-gonic/gin"
)

type MenuHandler struct {
	menuService  *services.MenuService
	notifService *services.NotificationService
}

func NewMenuHandler(menuService *services.MenuService, notifService *services.NotificationService) *MenuHandler {
	return &MenuHandler{
		menuService:  menuService,
		notifService: notifService,
	}
}

// GenerateFromChild (POST /menu/generate/from-child)
func (h *MenuHandler) GenerateFromChild(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Unauthorized: user not found in context"})
		return
	}

	// Server determines start_date in WIB
	startDate := utils.TodayWIB()

	result, err := h.menuService.GenerateFromChild(c.Request.Context(), requester.ID, startDate)

	// On generation success, notify linked caregivers only if success_count > 0, and return semantic status code.
	if err == nil {
		if result.Summary.SuccessCount > 0 && h.notifService != nil {
			uID := requester.ID
			go func() {
				ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
				defer cancel()
				_ = h.notifService.NotifyCaregiversWeeklyMenuGenerated(ctx, uID)
			}()
		}

		statusCode := http.StatusOK
		if result.Status == "created" {
			statusCode = http.StatusCreated
		}
		c.JSON(statusCode, result)
		return
	}

	status := http.StatusInternalServerError
	switch {
	case strings.Contains(err.Error(), "ai engine is currently unavailable"),
		strings.Contains(err.Error(), "ai engine returned an invalid response"),
		strings.Contains(err.Error(), "ai engine returned no menu data"):
		status = http.StatusBadGateway
	case strings.Contains(err.Error(), "mother profile not found"), strings.Contains(err.Error(), "no children found for this mother"):
		status = http.StatusNotFound
	}

	c.JSON(status, gin.H{"error": err.Error()})
}
