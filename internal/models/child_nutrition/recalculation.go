package models

import (
	"github.com/google/uuid"
	"time"
)

// RecipeRecalculationTarget contains report-scoped data validated for recipe recalculation.
type RecipeRecalculationTarget struct {
	ChildID          uuid.UUID
	ReportDate       time.Time
	PortionsConsumed float64
	IngredientID     string
	GramMentah       *float64
	GramMatang       *float64
	RecipeID         uuid.UUID
	MealTime         string
	RecipeName       string
	MealTexture      string
	CookingTime      string
	Calories         float64
	Protein          float64
	Fat              float64
	Carbohydrate     float64
	Items            []RecipeRecalculationIngredient
}

// RecipeRecalculationIngredient represents one stored recipe ingredient or alternative.
type RecipeRecalculationIngredient struct {
	Slot         string
	IngredientID string
	Name         string
	Unit         string
	Priority     int
	GramMentah   *float64
	GramMatang   *float64
	Category     string
	Price        string
}
