package handlers

import (
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"nusagizi_be/internal/models"
	child_nutri "nusagizi_be/internal/models/child_nutrition"
	"nusagizi_be/internal/repository"
	"nusagizi_be/internal/services"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

type ChildNutritionHandler struct {
	service     *services.ChildNutritionService
	menuService *services.MenuService
	notifSvc    *services.NotificationService
}

func NewChildNutritionHandler(service *services.ChildNutritionService, menuService *services.MenuService, notifSvc *services.NotificationService) *ChildNutritionHandler {
	return &ChildNutritionHandler{service: service, menuService: menuService, notifSvc: notifSvc}
}

// GetDailyShopIngredients (Endpoint: 37)
func (h *ChildNutritionHandler) GetDailyShopIngredients(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	// Validate and parse date query parameter
	dateStr := c.Query("date")
	if dateStr == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "query parameter 'date' is required"}})
		return
	}
	targetDate, err := time.Parse("2006-01-02", dateStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid date format, must be YYYY-MM-DD"}})
		return
	}

	resp, err := h.service.GetDailyShopIngredients(c.Request.Context(), requester.ID, targetDate)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this resource"}})
			return
		}
		slog.Error("GetDailyShopIngredients failed", "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// GetTodayMenuShopping (Endpoint: 38)
func (h *ChildNutritionHandler) GetTodayMenuShopping(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	childIDStr := c.Param("child_id")
	childID, err := uuid.Parse(childIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid child_id format"}})
		return
	}

	// Require and parse the 'date' query parameter (YYYY-MM-DD)
	dateStr := c.Query("date")
	if dateStr == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "query parameter 'date' is required"}})
		return
	}
	targetDate, err := time.Parse("2006-01-02", dateStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid date format, expected YYYY-MM-DD"}})
		return
	}

	resp, err := h.service.GetTodayMenuShopping(c.Request.Context(), requester.ID, childID, targetDate)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this child"}})
			return
		}
		slog.Error("GetTodayMenuShopping failed", "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "internal server error"}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// GetTodayNutritionReport (Endpoint: 29)
func (h *ChildNutritionHandler) GetTodayNutritionReport(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	childIDStr := c.Param("child_id")
	childID, err := uuid.Parse(childIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid child_id format"}})
		return
	}

	// Require and parse the 'date' query parameter (YYYY-MM-DD)
	dateStr := c.Query("date")
	if dateStr == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "date query parameter is required"}})
		return
	}

	// Parse date query parameter
	today, err := time.Parse("2006-01-02", dateStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid date format, expected YYYY-MM-DD"}})
		return
	}

	resp, err := h.service.GetTodayNutritionReport(c.Request.Context(), requester.ID, childID, today)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this child"}})
			return
		}
		if errors.Is(err, repository.ErrNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "today's nutrition report not found"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// GetReportMenuByID (Endpoint: 40)
func (h *ChildNutritionHandler) GetReportMenuByID(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	childIDStr := c.Param("child_id")
	childID, err := uuid.Parse(childIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid child_id format"}})
		return
	}

	reportIDStr := c.Param("report_id")
	reportID, err := uuid.Parse(reportIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid report_id format"}})
		return
	}

	resp, err := h.service.GetReportMenuByID(c.Request.Context(), requester.ID, childID, reportID)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this child"}})
			return
		}
		if err.Error() == "not found" || strings.Contains(err.Error(), "no rows") || errors.Is(err, repository.ErrNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "nutrition report menu not found"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// UpdateRecipeCompleteStatus (Endpoint: 31)
func (h *ChildNutritionHandler) UpdateRecipeCompleteStatus(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	recipeIDStr := c.Param("recipe_id")
	recipeID, err := uuid.Parse(recipeIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid recipe_id format"}})
		return
	}

	// Get portions_consumed and report_date from request body
	var reqBody struct {
		PortionsConsumed float64 `json:"portions_consumed"`
		ReportDate       string  `json:"report_date" binding:"required"`
	}
	if err := c.ShouldBindJSON(&reqBody); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid request body"}})
		return
	}

	// Validate portions_consumed
	switch reqBody.PortionsConsumed {
	case 0, 0.33, 0.66, 1:
	default:
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "portions_consumed must be one of: 0, 0.33, 0.66, 1"}})
		return
	}

	// Parse report_date
	reportDate, err := time.Parse("2006-01-02", reqBody.ReportDate)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid report_date format, must be YYYY-MM-DD"}})
		return
	}

	childID, err := h.service.UpdateRecipeCompleteStatus(c.Request.Context(), requester.ID, recipeID, reqBody.PortionsConsumed, reportDate)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this recipe"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	h.notifSvc.NotifyMealChecklistUpdatedAsync(requester.ID, childID, recipeID)

	c.Status(http.StatusOK)
}

// UpdateRecipeBookmarkStatus (Endpoint: 32)
func (h *ChildNutritionHandler) UpdateRecipeBookmarkStatus(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	recipeIDStr := c.Param("recipe_id")
	recipeID, err := uuid.Parse(recipeIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid recipe_id format"}})
		return
	}

	// Get is_bookmarked from request body
	var reqBody struct {
		IsBookmarked bool `json:"is_bookmarked"`
	}
	if err := c.ShouldBindJSON(&reqBody); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid request body"}})
		return
	}

	err = h.service.UpdateRecipeBookmarkStatus(c.Request.Context(), requester.ID, recipeID, reqBody.IsBookmarked)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this recipe"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.Status(http.StatusOK)
}

// GetRecipeDetail (Endpoint: 33)
func (h *ChildNutritionHandler) GetRecipeDetail(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	recipeIDStr := c.Param("recipe_id")
	recipeID, err := uuid.Parse(recipeIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid recipe_id format"}})
		return
	}

	resp, err := h.service.GetRecipeDetail(c.Request.Context(), requester.ID, recipeID)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this recipe"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// SwapMainIngredientPriority (Endpoint: 34)
func (h *ChildNutritionHandler) SwapMainIngredientPriority(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	var reqBody child_nutri.SwapPriorityRequest
	if err := c.ShouldBindJSON(&reqBody); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid request body format"}})
		return
	}
	if reqBody.ReportID == uuid.Nil || len(reqBody.Selections) == 0 {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "report_id and non-empty selections are required"}})
		return
	}

	seen := make(map[uuid.UUID]struct{}, len(reqBody.Selections))
	for _, selection := range reqBody.Selections {
		if selection.RecipeID == uuid.Nil || strings.TrimSpace(selection.Slot) == "" || selection.Priority <= 1 {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "each selection requires recipe_id, slot, and priority > 1"}})
			return
		}
		if _, exists := seen[selection.RecipeID]; exists {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "recipe_id must appear only once per request"}})
			return
		}
		seen[selection.RecipeID] = struct{}{}
	}

	if err := h.service.SwapMainIngredientPriority(c.Request.Context(), requester.ID, reqBody); err != nil {
		slog.WarnContext(c.Request.Context(), "[SwapMainIngredientPriority] request failed",
			"error", err,
			"report_id", reqBody.ReportID,
			"user_id", requester.ID,
		)
		switch {
		case errors.Is(err, repository.ErrForbidden):
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this report"}})
		case errors.Is(err, repository.ErrNotFound):
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "report, recipe, or alternative not found"}})
		case errors.Is(err, repository.ErrConflict):
			c.JSON(http.StatusConflict, gin.H{"error": gin.H{"code": "CONFLICT", "message": "report selection cannot be updated"}})
		case strings.Contains(err.Error(), "invalid selection"):
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid recipe selection"}})
		case strings.Contains(err.Error(), "ai engine"):
			c.JSON(http.StatusBadGateway, gin.H{"error": gin.H{"code": "UPSTREAM_ERROR", "message": "recipe guide recalculation failed"}})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "failed to update recipe selection"}})
		}
		return
	}

	c.Status(http.StatusOK)
}

// GetBookmarkedRecipes (Endpoint: 35)
func (h *ChildNutritionHandler) GetBookmarkedRecipes(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	childIDStr := c.Param("child_id")
	childID, err := uuid.Parse(childIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid child_id format"}})
		return
	}

	resp, err := h.service.GetBookmarkedRecipes(c.Request.Context(), requester.ID, childID)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this child"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// GetNutritionReportsByMonth (Endpoint: 36)
func (h *ChildNutritionHandler) GetNutritionReportsByMonth(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	childIDStr := c.Param("child_id")
	childID, err := uuid.Parse(childIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid child_id format"}})
		return
	}

	// Get month and year from query params
	monthStr := c.Query("month")
	yearStr := c.Query("year")

	// Parse month and year query params into integers
	var month, year int
	if _, err := fmt.Sscanf(monthStr, "%d", &month); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid month format"}})
		return
	}
	if _, err := fmt.Sscanf(yearStr, "%d", &year); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid year format"}})
		return
	}

	resp, err := h.service.GetNutritionReportsByMonth(c.Request.Context(), requester.ID, childID, month, year)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this child"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, resp)
}

// ReuseRecipe (Endpoint: 30)
func (h *ChildNutritionHandler) ReuseRecipe(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	childIDStr := c.Param("child_id")
	childID, err := uuid.Parse(childIDStr)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid child_id format"}})
		return
	}

	var input child_nutri.ReuseRecipeInputDTO
	if err := c.ShouldBindJSON(&input); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid request body"}})
		return
	}

	targetDate, err := time.Parse("2006-01-02", input.ReportDate)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid report_date format, must be YYYY-MM-DD"}})
		return
	}

	err = h.service.ReuseRecipe(c.Request.Context(), requester.ID, childID, input.SourceRecipeID, targetDate)
	if err != nil {
		if errors.Is(err, repository.ErrForbidden) {
			c.JSON(http.StatusForbidden, gin.H{"error": gin.H{"code": "FORBIDDEN", "message": "you do not have access to this child"}})
			return
		}
		if strings.Contains(err.Error(), "nutrition report not found") {
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": err.Error()}})
			return
		}
		if strings.Contains(err.Error(), "recipe does not belong to this child") || strings.Contains(err.Error(), "source recipe not found for child") {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "source recipe does not belong to this child"}})
			return
		}
		if strings.Contains(err.Error(), "source recipe must be from an earlier report") || strings.Contains(err.Error(), "source recipe meal_time mismatch") {
			c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": err.Error()}})
			return
		}
		if strings.Contains(err.Error(), "target report meal_time invariant violated") {
			c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": "target report meal slot data is inconsistent"}})
			return
		}
		if errors.Is(err, pgx.ErrNoRows) || strings.Contains(err.Error(), "failed to verify source recipe") || strings.Contains(err.Error(), "failed to get source recipe") {
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "source recipe not found"}})
			return
		}
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Recipe reused successfully"})
}

// SkipMenuToday (Endpoint: 41)
func (h *ChildNutritionHandler) SkipMenuToday(c *gin.Context) {
	v, exists := c.Get("user")
	requester, ok := v.(*models.User)
	if !exists || !ok {
		c.JSON(http.StatusUnauthorized, gin.H{"error": gin.H{"code": "UNAUTHORIZED", "message": "user not found in context"}})
		return
	}

	var req struct {
		TargetDate string `json:"target_date" binding:"required"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "target_date is required"}})
		return
	}

	targetDate, err := time.Parse("2006-01-02", req.TargetDate)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": gin.H{"code": "BAD_REQUEST", "message": "invalid date format, expected YYYY-MM-DD"}})
		return
	}

	affectedChildren, err := h.service.SkipMenuToday(c.Request.Context(), requester.ID, targetDate)
	if err != nil {
		if errors.Is(err, repository.ErrNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": gin.H{"code": "NOT_FOUND", "message": "mother has no active children"}})
			return
		}
		slog.Error("SkipMenuToday failed", "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": gin.H{"code": "INTERNAL_ERROR", "message": err.Error()}})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"status":            "success",
		"message":           "Menu hari ini berhasil dihapus dan menu berikutnya dimajukan",
		"affected_children": affectedChildren,
		"target_date":       req.TargetDate,
	})
}
