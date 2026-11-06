package medical

import (
	"time"

	"github.com/google/uuid"
)

type NutrientType string

const (
	NutrientCalories     NutrientType = "calorie"
	NutrientProtein      NutrientType = "protein"
	NutrientFat          NutrientType = "fat"
	NutrientCarbohydrate NutrientType = "carbohydrate"
)

type PriorityType string

const (
	PriorityIngredient    PriorityType = "ingredient"
	PriorityCookingMethod PriorityType = "cooking_method"
)

type MedicalRestrictions struct {
	Prohibitions   []string `json:"prohibitions"`
	Spices         []string `json:"spices"`
	CookingMethods []string `json:"cooking_methods"`
}

type MedicalRestrictionCounts struct {
	ProhibitionCount   int `json:"prohibition_count"`
	SpiceCount         int `json:"spice_count"`
	CookingMethodCount int `json:"cooking_method_count"`
}

type MedicalRestrictionsInput struct {
	Prohibitions   []string `json:"prohibitions"`
	Spices         []string `json:"spices"`
	CookingMethods []string `json:"cooking_methods"`
}

type MedicalNoteResponse struct {
	ID               uuid.UUID                `json:"id"`
	ChildName        string                   `json:"child_name"`
	StartDate        string                   `json:"start_date"`
	EndDate          string                   `json:"end_date"`
	EvaluationTarget string                   `json:"evaluation_target"`
	CreatedAt        time.Time                `json:"created_at"`
	Restrictions     MedicalRestrictionCounts `json:"restrictions"`
}


type DailyNutritionTarget struct {
	Nutrient NutrientType `json:"nutrient"`
	Quantity float64      `json:"quantity"`
}

type PriorityItem struct {
	ItemName string `json:"item_name"`
	Quantity int    `json:"quantity"`
}


type MedicalNoteDetailResponse struct {
	ID                      uuid.UUID              `json:"id"`
	ChildName               string                 `json:"child_name"`
	DoctorName              string                 `json:"doctor_name"`
	STRNumber               string                 `json:"str_number"`
	StartDate               string                 `json:"start_date"`
	EndDate                 string                 `json:"end_date"`
	Textures                []string               `json:"textures"`
	MaxSugar                *string                `json:"max_sugar"`
	MaxSodium               *string                `json:"max_sodium"`
	MaxLiquid               *int                   `json:"max_liquid"`
	PrimaryInterventionGoal string                 `json:"primary_intervention_goal"`
	EvaluationDate          string                 `json:"evaluation_date"`
	EvaluationTarget        string                 `json:"evaluation_target"`
	CreatedAt               time.Time              `json:"created_at"`
	Restrictions            MedicalRestrictions    `json:"restrictions"`
	PriorityIngredients     []PriorityItem         `json:"priority_ingredients"`
	PriorityCookingMethods  []PriorityItem         `json:"priority_cooking_methods"`
	DailyNutritionTargets   []DailyNutritionTarget `json:"daily_nutrition_targets"`
}


type CreateMedicalNoteInput struct {
	ChildID                 uuid.UUID              `json:"child_id"`
	DoctorName              string                 `json:"doctor_name"`
	STRNumber               string                 `json:"str_number"`
	StartDate               string                 `json:"start_date"`
	EndDate                 string                 `json:"end_date"`
	Textures                []string               `json:"textures"`
	MaxSugar                *string                `json:"max_sugar"`
	MaxSodium               *string                `json:"max_sodium"`
	MaxLiquid               *int                   `json:"max_liquid"`
	PrimaryInterventionGoal string                 `json:"primary_intervention_goal"`
	EvaluationDate          string                 `json:"evaluation_date"`
	EvaluationTarget        string                 `json:"evaluation_target"`
	DailyNutritionTargets   []DailyNutritionTarget `json:"daily_nutrition_targets"`
	PriorityIngredients     []PriorityItem         `json:"priority_ingredients"`
	PriorityCookingMethods  []PriorityItem         `json:"priority_cooking_methods"`
	Restrictions            MedicalRestrictionsInput `json:"restrictions"`
}

type UpdateMedicalNoteInput struct {
	DoctorName              *string                   `json:"doctor_name"`
	STRNumber               *string                   `json:"str_number"`
	StartDate               *string                   `json:"start_date"`
	EndDate                 *string                   `json:"end_date"`
	Textures                *[]string                 `json:"textures"`
	MaxSugar                *string                   `json:"max_sugar"`
	MaxSodium               *string                   `json:"max_sodium"`
	MaxLiquid               *int                      `json:"max_liquid"`
	PrimaryInterventionGoal *string                   `json:"primary_intervention_goal"`
	EvaluationDate          *string                   `json:"evaluation_date"`
	EvaluationTarget        *string                   `json:"evaluation_target"`
	DailyNutritionTargets   *[]DailyNutritionTarget   `json:"daily_nutrition_targets"`
	PriorityIngredients     *[]PriorityItem           `json:"priority_ingredients"`
	PriorityCookingMethods  *[]PriorityItem           `json:"priority_cooking_methods"`
	Restrictions            *MedicalRestrictionsInput `json:"restrictions"`
}

