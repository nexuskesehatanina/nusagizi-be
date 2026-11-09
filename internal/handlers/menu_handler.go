package handlers

import (
	"net/http"
	"strings"
	"time"

	"nusagizi_be/internal/models"
	"nusagizi_be/internal/services"
	"nusagizi_be/internal/utils"

	"github.com/gin-gonic/gin"
)

type MenuHandler struct {
	menuService *services.MenuService
}

func NewMenuHandler(menuService *services.MenuService) *MenuHandler {
	return &MenuHandler{
		menuService: menuService,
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

	// Default start_date in WIB, but allow client to explicitly provide start_date
	startDate := utils.TodayWIB()
	var req struct {
		StartDate string `json:"start_date"`
	}
	if err := c.ShouldBindJSON(&req); err == nil && strings.TrimSpace(req.StartDate) != "" {
		if parsed, err := time.Parse("02-01-2006", strings.TrimSpace(req.StartDate)); err == nil {
			startDate = parsed
		} else if parsed, err := time.Parse("2006-01-02", strings.TrimSpace(req.StartDate)); err == nil {
			startDate = parsed
		}
	}

	result, err := h.menuService.GenerateFromChild(c.Request.Context(), requester.ID, startDate, true)

	if err == nil {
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
