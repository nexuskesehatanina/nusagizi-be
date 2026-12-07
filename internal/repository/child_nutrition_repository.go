package repository

import (
	"context"
	"errors"
	"fmt"
	"math"
	child_nutri "nusagizi_be/internal/models/child_nutrition"
	"nusagizi_be/internal/models/menu"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type ChildNutritionRepository struct {
	pool *pgxpool.Pool
}

func NewChildNutritionRepository(pool *pgxpool.Pool) *ChildNutritionRepository {
	return &ChildNutritionRepository{pool: pool}
}

// CanSkipDay reports whether no active child from the same mother has consumed any portion on the requested date.
func (r *ChildNutritionRepository) CanSkipDay(ctx context.Context, childID uuid.UUID, reportDate time.Time) (bool, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	query := `
		SELECT NOT EXISTS (
			SELECT 1
			FROM children c
			JOIN child_nutrition_reports reports ON reports.child_id = c.id
			JOIN child_nutrition_recipes recipes ON recipes.child_nutrition_report_id = reports.id
			WHERE c.mother_profile_id = (
				SELECT mother_profile_id
				FROM children
				WHERE id = $1 AND deleted_at IS NULL
			)
				AND c.deleted_at IS NULL
				AND reports.report_date = $2
				AND recipes.portions_consumed > 0
		)
	`

	var canSkip bool
	err := r.pool.QueryRow(ctx, query, childID, reportDate.Format("2006-01-02")).Scan(&canSkip)
	if err != nil {
		return false, err
	}
	return canSkip, nil
}

// GetTodayNutritionReport fetches nutrition, menu, recipes, shopping, and items for a specific date using LEFT JOIN between child_menu_statuses and child_nutrition_reports.
func (r *ChildNutritionRepository) GetTodayNutritionReport(ctx context.Context, childID uuid.UUID, reportDate time.Time) (*child_nutri.TodayNutritionReportResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	var report child_nutri.TodayNutritionReportResponse
	dateStr := reportDate.Format("2006-01-02")
	report.ReportDate = dateStr

	query := `
		SELECT
			cms.status,
			cnr.id,
			cnr.calories,
			cnr.target_calories,
			cnr.protein,
			cnr.target_protein,
			cnr.fat,
			cnr.target_fat,
			cnr.carbohydrate,
			cnr.target_carbohydrate
		FROM child_menu_statuses cms
		LEFT JOIN child_nutrition_reports cnr
			ON cnr.child_id = cms.child_id
			AND cnr.report_date = cms.menu_date
		WHERE cms.child_id = $1 AND cms.menu_date = $2
	`
	var status string
	var reportID *uuid.UUID
	var calories, targetCalories, protein, targetProtein, fat, targetFat, carbohydrate, targetCarbohydrate *float64

	err := r.pool.QueryRow(ctx, query, childID, dateStr).Scan(
		&status,
		&reportID,
		&calories,
		&targetCalories,
		&protein,
		&targetProtein,
		&fat,
		&targetFat,
		&carbohydrate,
		&targetCarbohydrate,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}

	report.MenuStatus = status

	if status != "menu_created" {
		report.CanRegenerate = false
		report.ShoppingList = []child_nutri.ShoppingListItem{}
		var msg string
		switch status {
		case "need_catatan_dokter":
			msg = "Menu belum dibuat karena anak memerlukan catatan dokter."
		case "refer_urgent":
			msg = "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan."
		}

		if msg != "" {
			report.Message = &msg
		}
		return &report, nil
	}

	// For menu_created:
	if reportID != nil {
		report.ID = reportID
		if calories != nil {
			report.Calories = *calories
		}
		if targetCalories != nil {
			report.TargetCalories = *targetCalories
		}
		if protein != nil {
			report.Protein = *protein
		}
		if targetProtein != nil {
			report.TargetProtein = *targetProtein
		}
		if fat != nil {
			report.Fat = *fat
		}
		if targetFat != nil {
			report.TargetFat = *targetFat
		}
		if carbohydrate != nil {
			report.Carbohydrate = *carbohydrate
		}
		if targetCarbohydrate != nil {
			report.TargetCarbohydrate = *targetCarbohydrate
		}

		menuResp := &child_nutri.MenuResponse{
			ID: *reportID,
		}

		// Fetch Recipes from Junction
		queryRecipes := `
			SELECT r.id, r.name, r.meal_time, r.meal_texture, r.calories, r.protein, cnr.portions_consumed, r.is_bookmarked, r.image_url
			FROM recipes r
			JOIN child_nutrition_recipes cnr ON cnr.recipe_id = r.id
			WHERE cnr.child_nutrition_report_id = $1
			LIMIT 2
		`
		rows, err := r.pool.Query(ctx, queryRecipes, *reportID)
		if err == nil {
			defer rows.Close()
			for rows.Next() {
				var rec child_nutri.RecipeResponse
				if err := rows.Scan(&rec.ID, &rec.Name, &rec.MealTime, &rec.MealTexture, &rec.Calories, &rec.Protein, &rec.PortionsConsumed, &rec.IsBookmarked, &rec.ImageURL); err == nil {
					menuResp.Recipes = append(menuResp.Recipes, rec)
				}
			}
		}
		report.Menu = menuResp

		// Fetch Shopping List
		queryShopping := `
			SELECT
				i.id   AS ingredient_id,
				i.name AS ingredient_name,
				mi.unit
			FROM main_ingredients mi
			JOIN ingredients i ON i.id = mi.ingredient_id
			JOIN recipes r ON r.id = mi.recipe_id
			JOIN child_nutrition_recipes cnr ON cnr.recipe_id = r.id
			WHERE cnr.child_nutrition_report_id = $1
				AND mi.priority = 1
			ORDER BY i.name ASC
		`
		shoppingRows, err := r.pool.Query(ctx, queryShopping, *reportID)
		if err == nil {
			defer shoppingRows.Close()
			var rawList []child_nutri.ShoppingListItem
			for shoppingRows.Next() {
				var sr child_nutri.ShoppingListItem
				if err := shoppingRows.Scan(&sr.IngredientID, &sr.Name, &sr.Unit); err == nil {
					rawList = append(rawList, sr)
				}
			}
			report.ShoppingList = aggregateShoppingList(rawList)
		} else {
			report.ShoppingList = []child_nutri.ShoppingListItem{}
		}
	}

	if report.ShoppingList == nil {
		report.ShoppingList = []child_nutri.ShoppingListItem{}
	}

	return &report, nil
}

// GetReportMenuByID gets a specific report menu by its ID, ensuring it belongs to the child.
func (r *ChildNutritionRepository) GetReportMenuByID(ctx context.Context, childID, reportID uuid.UUID) (*child_nutri.MenuResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var menu child_nutri.MenuResponse
	queryMenu := `
		SELECT id, created_at, report_date
		FROM child_nutrition_reports
		WHERE id = $1 AND child_id = $2
	`
	err := r.pool.QueryRow(ctx, queryMenu, reportID, childID).Scan(&menu.ID, &menu.CreatedAt, &menu.ReportDate)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		return nil, err
	}

	// Fetch Recipes
	queryRecipes := `
		SELECT r.id, r.name, r.meal_time, r.meal_texture, r.calories, r.protein, cnr.portions_consumed, r.image_url
		FROM recipes r
		JOIN child_nutrition_recipes cnr ON cnr.recipe_id = r.id
		WHERE cnr.child_nutrition_report_id = $1
	`
	rows, err := r.pool.Query(ctx, queryRecipes, menu.ID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	for rows.Next() {
		var rec child_nutri.RecipeResponse
		if err := rows.Scan(&rec.ID, &rec.Name, &rec.MealTime, &rec.MealTexture, &rec.Calories, &rec.Protein, &rec.PortionsConsumed, &rec.ImageURL); err == nil {
			menu.Recipes = append(menu.Recipes, rec)
		}
	}

	return &menu, nil
}

// GetTodayMenuShopping gets the menu and aggregated shopping list for a specific date using LEFT JOIN between child_menu_statuses and child_nutrition_reports.
func (r *ChildNutritionRepository) GetTodayMenuShopping(ctx context.Context, childID uuid.UUID, targetDate time.Time) (*child_nutri.MenuShoppingResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var res child_nutri.MenuShoppingResponse
	res.ShoppingList = []child_nutri.ShoppingListItem{}
	dateStr := targetDate.Format("2006-01-02")

	query := `
		SELECT
			cms.status,
			cnr.id,
			cnr.created_at
		FROM child_menu_statuses cms
		LEFT JOIN child_nutrition_reports cnr
			ON cnr.child_id = cms.child_id
			AND cnr.report_date = cms.menu_date
		WHERE cms.child_id = $1 AND cms.menu_date = $2
	`
	var status string
	var reportID *uuid.UUID
	var createdAt *time.Time

	err := r.pool.QueryRow(ctx, query, childID, dateStr).Scan(&status, &reportID, &createdAt)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return &res, nil
		}
		return nil, err
	}

	res.MenuStatus = &status

	if status != "menu_created" {
		var msg string
		switch status {
		case "need_catatan_dokter":
			msg = "Menu belum dibuat karena anak memerlukan catatan dokter."
		case "refer_urgent":
			msg = "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan."
		}

		if msg != "" {
			res.Message = &msg
		}
		return &res, nil
	}

	// For menu_created:
	if reportID != nil {
		var rCreatedAt time.Time
		if createdAt != nil {
			rCreatedAt = *createdAt
		}
		menuResp := &child_nutri.MenuResponse{
			ID:        *reportID,
			CreatedAt: rCreatedAt,
		}

		// Fetch Recipes
		queryRecipes := `
			SELECT r.id, r.name, r.meal_time, r.meal_texture, r.calories, r.protein, cnr.portions_consumed, r.image_url
			FROM recipes r
			JOIN child_nutrition_recipes cnr ON cnr.recipe_id = r.id
			WHERE cnr.child_nutrition_report_id = $1
		`
		rows, err := r.pool.Query(ctx, queryRecipes, *reportID)
		if err == nil {
			defer rows.Close()
			for rows.Next() {
				var rec child_nutri.RecipeResponse
				if err := rows.Scan(&rec.ID, &rec.Name, &rec.MealTime, &rec.MealTexture, &rec.Calories, &rec.Protein, &rec.PortionsConsumed, &rec.ImageURL); err == nil {
					menuResp.Recipes = append(menuResp.Recipes, rec)
				}
			}
		}
		res.Menu = menuResp

		// Fetch Shopping List
		queryShopping := `
			SELECT
				i.id   AS ingredient_id,
				i.name AS ingredient_name,
				mi.unit
			FROM main_ingredients mi
			JOIN ingredients i ON i.id = mi.ingredient_id
			JOIN recipes r ON r.id = mi.recipe_id
			JOIN child_nutrition_recipes cnr ON cnr.recipe_id = mi.recipe_id
			WHERE cnr.child_nutrition_report_id = $1
				AND mi.priority = 1
			ORDER BY i.name ASC
		`
		shoppingRows, err := r.pool.Query(ctx, queryShopping, *reportID)
		if err == nil {
			defer shoppingRows.Close()
			var rawList []child_nutri.ShoppingListItem
			for shoppingRows.Next() {
				var sr child_nutri.ShoppingListItem
				if err := shoppingRows.Scan(&sr.IngredientID, &sr.Name, &sr.Unit); err == nil {
					rawList = append(rawList, sr)
				}
			}
			res.ShoppingList = aggregateShoppingList(rawList)
		}
	}

	if res.ShoppingList == nil {
		res.ShoppingList = []child_nutri.ShoppingListItem{}
	}

	return &res, nil
}

// GetReportByChildAndDate gets the nutrition report ID and can check existence based on childID and reportDate.
func (r *ChildNutritionRepository) GetReportByChildAndDate(ctx context.Context, childID uuid.UUID, reportDate time.Time) (*child_nutri.TodayNutritionReportResponse, error) {
	var report child_nutri.TodayNutritionReportResponse
	query := `
		SELECT id, report_date 
		FROM child_nutrition_reports 
		WHERE child_id = $1 
			AND report_date = $2`

	var rDate time.Time
	var id uuid.UUID
	err := r.pool.QueryRow(ctx, query, childID, reportDate.Format("2006-01-02")).Scan(&id, &rDate)
	if err != nil {
		return nil, err
	}
	report.ID = &id
	report.ReportDate = rDate.Format("2006-01-02")
	return &report, nil
}

// IsReportReused checks if any recipe in the given report ID is also linked to another report (meaning it's shared/reused).
func (r *ChildNutritionRepository) IsReportReused(ctx context.Context, reportID uuid.UUID) (bool, error) {
	query := `
		SELECT EXISTS (
			SELECT 1 FROM child_nutrition_recipes cnr
			WHERE cnr.recipe_id IN (
				SELECT recipe_id FROM child_nutrition_recipes WHERE child_nutrition_report_id = $1
			)
			AND cnr.child_nutrition_report_id != $1
		)
	`
	var isReused bool
	err := r.pool.QueryRow(ctx, query, reportID).Scan(&isReused)
	return isReused, err
}

// GetChildIDByRecipeID helper to find child_id given a recipe_id
func (r *ChildNutritionRepository) GetChildIDByRecipeID(ctx context.Context, recipeID uuid.UUID) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var childID uuid.UUID
	query := `
		SELECT cnr.child_id 
		FROM child_nutrition_reports cnr
		JOIN child_nutrition_recipes cj ON cj.child_nutrition_report_id = cnr.id
		WHERE cj.recipe_id = $1
		LIMIT 1
	`
	err := r.pool.QueryRow(ctx, query, recipeID).Scan(&childID)
	if err != nil {
		if err == pgx.ErrNoRows {
			return uuid.Nil, fmt.Errorf("recipe not found or not linked to any child")
		}
		return uuid.Nil, err
	}
	return childID, nil
}

// UpdateRecipeCompleteStatus updates a recipe's completion status through portions consumed in junction table,
// and automatically updates the total daily macronutrients in the parent report table.
func (r *ChildNutritionRepository) UpdateRecipeCompleteStatus(ctx context.Context, recipeID uuid.UUID, reportID uuid.UUID, portionsConsumed float64) error {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx) // no-op if committed

	// Update recipe consumption in junction table
	queryUpdateJunction := `
		UPDATE child_nutrition_recipes
		SET portions_consumed = $1
		WHERE recipe_id = $2 AND child_nutrition_report_id = $3
	`
	tag, err := tx.Exec(ctx, queryUpdateJunction, portionsConsumed, recipeID, reportID)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return fmt.Errorf("recipe junction not found")
	}

	// Recalculate daily totals and update parent report table atomically
	queryUpdateReport := `
		WITH recipe_totals AS (
			SELECT
				COALESCE(SUM(r.calories * cnr.portions_consumed), 0)     AS total_calories,
				COALESCE(SUM(r.protein * cnr.portions_consumed), 0)      AS total_protein,
				COALESCE(SUM(r.fat * cnr.portions_consumed), 0)          AS total_fat,
				COALESCE(SUM(r.carbohydrate * cnr.portions_consumed), 0) AS total_carbohydrate
			FROM child_nutrition_recipes cnr
			JOIN recipes r ON r.id = cnr.recipe_id
			WHERE cnr.child_nutrition_report_id = $1
		)
		UPDATE child_nutrition_reports AS report
		SET
			calories     = recipe_totals.total_calories,
			protein      = recipe_totals.total_protein,
			fat          = recipe_totals.total_fat,
			carbohydrate = recipe_totals.total_carbohydrate
		FROM recipe_totals
		WHERE report.id = $1
		`
	if _, err := tx.Exec(ctx, queryUpdateReport, reportID); err != nil {
		return fmt.Errorf("failed to update daily nutrition totals: %w", err)
	}

	return tx.Commit(ctx)
}

// UpdateRecipeBookmarkStatus updates a recipe's bookmark status.
func (r *ChildNutritionRepository) UpdateRecipeBookmarkStatus(ctx context.Context, recipeID uuid.UUID, isBookmarked bool) error {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	queryUpdate := `
		UPDATE recipes 
		SET is_bookmarked = $1 
		WHERE id = $2
	`
	res, err := r.pool.Exec(ctx, queryUpdate, isBookmarked, recipeID)
	if err != nil {
		return err
	}
	if res.RowsAffected() == 0 {
		return fmt.Errorf("record not found")
	}
	return nil
}

// GetRecipeDetail fetches full recipe details, prioritizing priority=1 main ingredients.
func (r *ChildNutritionRepository) GetRecipeDetail(ctx context.Context, recipeID uuid.UUID) (*child_nutri.RecipeDetailResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	var detail child_nutri.RecipeDetailResponse

	// Fetch Recipe
	queryRecipe := `
		SELECT id, name, meal_time, meal_texture, cooking_time, description, calories, protein, fat, carbohydrate, is_bookmarked, image_url
		FROM recipes
		WHERE id = $1
	`
	err := r.pool.QueryRow(ctx, queryRecipe, recipeID).Scan(&detail.ID, &detail.Name, &detail.MealTime, &detail.MealTexture, &detail.CookingTime, &detail.Description, &detail.Calories, &detail.Protein, &detail.Fat, &detail.Carbohydrate, &detail.IsBookmarked, &detail.ImageURL)
	if err != nil {
		return nil, err
	}

	// Fetch main ingredients where priority = 1
	queryIngredients := `
		SELECT 
			m.id, 
			m.recipe_id,
			m.unit, 
			m.priority, 
			m.slot,
			i.id, 
			i.name, 
			i.image_url,
			i.category,
			i.price
		FROM main_ingredients m
		JOIN ingredients i ON m.ingredient_id = i.id
		WHERE m.recipe_id = $1 
			AND m.priority = 1
	`
	rows, err := r.pool.Query(ctx, queryIngredients, recipeID)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var m child_nutri.MainIngredientResponse
			if err := rows.Scan(
				&m.ID, &m.RecipeID, &m.Unit, &m.Priority, &m.Slot,
				&m.Ingredient.ID, &m.Ingredient.Name, &m.Ingredient.ImageURL, &m.Ingredient.Category, &m.Ingredient.Price,
			); err == nil {
				detail.MainIngredients = append(detail.MainIngredients, m)
			}
		}
	}

	// Fetch cooking steps
	querySteps := `
		SELECT id, recipe_id, step_number, instruction, image_url
		FROM cooking_steps
		WHERE recipe_id = $1
		ORDER BY step_number ASC
	`
	rowsSteps, err := r.pool.Query(ctx, querySteps, recipeID)
	if err == nil {
		defer rowsSteps.Close()
		for rowsSteps.Next() {
			var s child_nutri.CookingStep
			if err := rowsSteps.Scan(&s.ID, &s.RecipeID, &s.StepNumber, &s.Instruction, &s.ImageURL); err == nil {
				detail.CookingSteps = append(detail.CookingSteps, s)
			}
		}
	}

	// Fetch recipe spices
	querySpices := `
		SELECT id, name, unit
		FROM recipe_spices
		WHERE recipe_id = $1
	`
	rowsSpices, err := r.pool.Query(ctx, querySpices, recipeID)
	if err == nil {
		defer rowsSpices.Close()
		for rowsSpices.Next() {
			var sp child_nutri.RecipeSpice
			if err := rowsSpices.Scan(&sp.ID, &sp.Name, &sp.Unit); err == nil {
				detail.RecipeSpices = append(detail.RecipeSpices, sp)
			}
		}
	}

	return &detail, nil
}

// SwapMainIngredientPriority applies selections only to the supplied report, using copy-on-write for shared recipes.
func (r *ChildNutritionRepository) SwapMainIngredientPriority(ctx context.Context, request child_nutri.SwapPriorityRequest, authorizedChildID uuid.UUID, guides map[uuid.UUID]menu.FoodEnginePanduanMasak) error {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)

	// Verify report existence and child authorization
	queryCheckReport := `
		SELECT child_id 
		FROM child_nutrition_reports 
		WHERE id = $1 
		FOR UPDATE
	`
	var childID uuid.UUID
	err = tx.QueryRow(ctx, queryCheckReport, request.ReportID).Scan(&childID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return fmt.Errorf("%w: report", ErrNotFound)
		}
		return err
	}
	if childID != authorizedChildID {
		return fmt.Errorf("%w: report child mismatch", ErrForbidden)
	}

	queryTargetRecipe := `
		SELECT r.id, cnr.portions_consumed
		FROM child_nutrition_recipes cnr
		JOIN recipes r ON r.id = cnr.recipe_id
		WHERE cnr.child_nutrition_report_id = $1 AND r.id = $2
		FOR UPDATE OF cnr, r
	`

	queryCheckPriority := `
		SELECT priority
		FROM main_ingredients
		WHERE recipe_id = $1 AND slot = $2 AND priority = $3
		FOR UPDATE
	`

	queryCheckShared := `
		SELECT EXISTS (
			SELECT 1 
			FROM child_nutrition_recipes 
			WHERE recipe_id = $1 AND child_nutrition_report_id != $2
		)
	`

	queryCloneRecipe := `
		INSERT INTO recipes (
			name, meal_time, meal_texture, calories, protein, carbohydrate, fat, 
			description, image_url, cooking_time, is_bookmarked
		)
		SELECT 
			name, meal_time, meal_texture, calories, protein, carbohydrate, fat, 
			description, image_url, cooking_time, false
		FROM recipes 
		WHERE id = $1 
		RETURNING id
	`

	queryCloneIngredients := `
		INSERT INTO main_ingredients (
			recipe_id, ingredient_id, unit, priority, slot, gram_mentah, gram_matang
		)
		SELECT $1, ingredient_id, unit, priority, slot, gram_mentah, gram_matang
		FROM main_ingredients 
		WHERE recipe_id = $2
	`

	queryCloneSteps := `
		INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url)
		SELECT $1, step_number, instruction, image_url
		FROM cooking_steps 
		WHERE recipe_id = $2
	`

	queryCloneSpices := `
		INSERT INTO recipe_spices (recipe_id, name, unit)
		SELECT $1, name, unit
		FROM recipe_spices 
		WHERE recipe_id = $2
	`

	queryRelinkJunction := `
		UPDATE child_nutrition_recipes 
		SET recipe_id = $1 
		WHERE child_nutrition_report_id = $2 AND recipe_id = $3
	`

	queryShiftPriorities := `
		UPDATE main_ingredients 
		SET priority = priority + 10000 
		WHERE recipe_id = $1 AND slot = $2
	`

	queryApplyNewPriority := `
		UPDATE main_ingredients 
		SET priority = CASE 
			WHEN priority = $3 + 10000 THEN 1 
			WHEN priority < $3 + 10000 THEN priority - 9999 
			ELSE priority - 10000 
		END 
		WHERE recipe_id = $1 AND slot = $2
	`

	queryUpdateRecipe := `
		UPDATE recipes 
		SET name = $1, meal_texture = $2, cooking_time = $3 
		WHERE id = $4
	`

	queryDeleteSteps := `DELETE FROM cooking_steps WHERE recipe_id = $1`
	queryInsertStep := `
		INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) 
		VALUES ($1, $2, $3, '')
	`

	queryDeleteSpices := `DELETE FROM recipe_spices WHERE recipe_id = $1`
	queryInsertSpice := `
		INSERT INTO recipe_spices (recipe_id, name, unit) 
		VALUES ($1, $2, $3)
	`

	for _, selection := range request.Selections {
		var targetRecipeID uuid.UUID
		var portions float64

		err = tx.QueryRow(ctx, queryTargetRecipe, request.ReportID, selection.RecipeID).Scan(&targetRecipeID, &portions)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return fmt.Errorf("%w: recipe is not part of report", ErrNotFound)
			}
			return err
		}
		if portions > 0 {
			return fmt.Errorf("%w: recipe already consumed", ErrConflict)
		}

		guide, ok := guides[selection.RecipeID]
		if !ok {
			return fmt.Errorf("%w: missing recalculated guide for recipe %s", ErrConflict, selection.RecipeID)
		}
		if strings.TrimSpace(guide.Tekstur) == "" || strings.TrimSpace(guide.ResepNama) == "" || strings.TrimSpace(guide.WaktuMasak) == "" || len(guide.Langkah) == 0 {
			return fmt.Errorf("%w: invalid guide: missing required fields", ErrConflict)
		}
		for _, step := range guide.Langkah {
			if strings.TrimSpace(step) == "" {
				return fmt.Errorf("%w: invalid guide: empty cooking step", ErrConflict)
			}
		}
		for _, spice := range guide.Bumbu {
			if strings.TrimSpace(spice.Nama) == "" || strings.TrimSpace(spice.Satuan) == "" {
				return fmt.Errorf("%w: invalid guide: invalid spice", ErrConflict)
			}
		}

		var oldPriority int
		err = tx.QueryRow(ctx, queryCheckPriority, targetRecipeID, selection.Slot, selection.Priority).Scan(&oldPriority)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return fmt.Errorf("%w: alternative priority", ErrNotFound)
			}
			return err
		}
		if oldPriority <= 1 {
			return fmt.Errorf("%w: selected priority must be > 1", ErrConflict)
		}

		var shared bool
		if err := tx.QueryRow(ctx, queryCheckShared, targetRecipeID, request.ReportID).Scan(&shared); err != nil {
			return err
		}
		if shared {
			var cloneID uuid.UUID
			err = tx.QueryRow(ctx, queryCloneRecipe, targetRecipeID).Scan(&cloneID)
			if err != nil {
				return err
			}
			if _, err = tx.Exec(ctx, queryCloneIngredients, cloneID, targetRecipeID); err != nil {
				return err
			}
			if _, err = tx.Exec(ctx, queryCloneSteps, cloneID, targetRecipeID); err != nil {
				return err
			}
			if _, err = tx.Exec(ctx, queryCloneSpices, cloneID, targetRecipeID); err != nil {
				return err
			}

			result, err := tx.Exec(ctx, queryRelinkJunction, cloneID, request.ReportID, targetRecipeID)
			if err != nil {
				return err
			}
			if result.RowsAffected() != 1 {
				return fmt.Errorf("%w: report recipe relink changed unexpected row count", ErrConflict)
			}
			targetRecipeID = cloneID
		}

		// Temporarily move priorities out of the normal range to avoid unique ingredient constraint collisions.
		if _, err := tx.Exec(ctx, queryShiftPriorities, targetRecipeID, selection.Slot); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, queryApplyNewPriority, targetRecipeID, selection.Slot, selection.Priority); err != nil {
			return err
		}

		if _, err := tx.Exec(ctx, queryUpdateRecipe, guide.ResepNama, guide.Tekstur, guide.WaktuMasak, targetRecipeID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, queryDeleteSteps, targetRecipeID); err != nil {
			return err
		}
		for i, step := range guide.Langkah {
			if _, err := tx.Exec(ctx, queryInsertStep, targetRecipeID, i+1, step); err != nil {
				return err
			}
		}
		if _, err := tx.Exec(ctx, queryDeleteSpices, targetRecipeID); err != nil {
			return err
		}
		for _, spice := range guide.Bumbu {
			if _, err := tx.Exec(ctx, queryInsertSpice, targetRecipeID, spice.Nama, spice.Satuan); err != nil {
				return err
			}
		}
	}

	return tx.Commit(ctx)
}

// GetChildIDByReportID resolves the child that owns a nutrition report.
func (r *ChildNutritionRepository) GetChildIDByReportID(ctx context.Context, reportID uuid.UUID) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var childID uuid.UUID
	query := `
		SELECT child_id 
		FROM child_nutrition_reports 
		WHERE id = $1
	`
	err := r.pool.QueryRow(ctx, query, reportID).Scan(&childID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return uuid.Nil, fmt.Errorf("%w: report", ErrNotFound)
		}
		return uuid.Nil, err
	}
	return childID, nil
}

// GetRecipeRecalculationTarget loads trusted data required for AI recalculation.
func (r *ChildNutritionRepository) GetRecipeRecalculationTarget(ctx context.Context, reportID, recipeID uuid.UUID, slot string, priority int) (*child_nutri.RecipeRecalculationTarget, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	query := `
		SELECT 
			cnrpt.child_id, 
			cnrpt.report_date, 
			cnr.portions_consumed,
			mi.ingredient_id, 
			mi.gram_mentah, 
			mi.gram_matang
		FROM child_nutrition_recipes cnr
		JOIN child_nutrition_reports cnrpt ON cnrpt.id = cnr.child_nutrition_report_id
		JOIN main_ingredients mi ON mi.recipe_id = cnr.recipe_id AND mi.slot = $3 AND mi.priority = $4
		WHERE cnr.child_nutrition_report_id = $1 AND cnr.recipe_id = $2
	`

	var target child_nutri.RecipeRecalculationTarget
	err := r.pool.QueryRow(ctx, query, reportID, recipeID, slot, priority).Scan(
		&target.ChildID,
		&target.ReportDate,
		&target.PortionsConsumed,
		&target.IngredientID,
		&target.GramMentah,
		&target.GramMatang,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, fmt.Errorf("%w: report recipe or alternative", ErrNotFound)
		}
		return nil, err
	}

	if target.GramMentah == nil || target.GramMatang == nil {
		return nil, fmt.Errorf("%w: alternative gram values missing", ErrConflict)
	}

	return &target, nil
}

// BuildRecipeRecalculationItem loads a report-scoped recipe and assembles the source session expected by the AI engine.
func (r *ChildNutritionRepository) BuildRecipeRecalculationItem(ctx context.Context, reportID uuid.UUID, selection child_nutri.SwapPrioritySelection, target *child_nutri.RecipeRecalculationTarget, requestID string) (menu.RecalculateRecipeItem, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	// Recalculate AI currently supports only the five main ingredient slots.
	switch selection.Slot {
	case "karbo", "protein", "protein_tambahan", "sayur", "lemak":
	default:
		return menu.RecalculateRecipeItem{}, fmt.Errorf("%w: unsupported recalculate slot %q", ErrConflict, selection.Slot)
	}

	const recipeQuery = `
		SELECT rec.calories
		FROM recipes rec
		JOIN child_nutrition_recipes cnr ON cnr.recipe_id = rec.id
		WHERE cnr.child_nutrition_report_id = $1 AND rec.id = $2
	`
	var sessionEnergy float64
	if err := r.pool.QueryRow(ctx, recipeQuery, reportID, selection.RecipeID).Scan(&sessionEnergy); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return menu.RecalculateRecipeItem{}, fmt.Errorf("%w: report recipe", ErrNotFound)
		}
		return menu.RecalculateRecipeItem{}, err
	}

	const ingredientsQuery = `
		SELECT mi.slot, mi.ingredient_id, i.name, mi.gram_mentah, mi.gram_matang, mi.unit, COALESCE(i.price, '')
		FROM main_ingredients mi
		JOIN ingredients i ON i.id = mi.ingredient_id
		WHERE mi.recipe_id = $1 AND mi.priority = 1
		ORDER BY mi.slot
	`
	rows, err := r.pool.Query(ctx, ingredientsQuery, selection.RecipeID)
	if err != nil {
		return menu.RecalculateRecipeItem{}, err
	}
	defer rows.Close()

	var ingredients []menu.FoodEngineBahan
	for rows.Next() {
		var ingredient menu.FoodEngineBahan
		var rawGram, cookedGram *float64
		if err := rows.Scan(&ingredient.Slot, &ingredient.Kode, &ingredient.Nama,
			&rawGram, &cookedGram, &ingredient.Satuan, &ingredient.Harga); err != nil {
			return menu.RecalculateRecipeItem{}, err
		}
		if rawGram != nil {
			ingredient.GramMentah = *rawGram
		}
		if cookedGram != nil {
			ingredient.GramMatang = *cookedGram
		}
		ingredients = append(ingredients, ingredient)
	}
	if err := rows.Err(); err != nil {
		return menu.RecalculateRecipeItem{}, err
	}
	if len(ingredients) == 0 {
		return menu.RecalculateRecipeItem{}, fmt.Errorf("%w: recipe ingredients missing", ErrConflict)
	}

	energyTarget := sessionEnergy
	if energyTarget <= 0 {
		energyTarget = 200.0
	}

	return menu.RecalculateRecipeItem{
		RequestID: requestID,
		Sesi: menu.RecalculateSesiInput{
			Bahan: ingredients,
			Makro: map[string]menu.FoodEngineMakroItem{
				"energi": {Target: energyTarget},
			},
		},
		TanggalSesi:         target.ReportDate.Format("2006-01-02"),
		Slot:                selection.Slot,
		KodePengganti:       target.IngredientID,
		GramMentahPengganti: *target.GramMentah,
		GramMatangPengganti: *target.GramMatang,
	}, nil
}

// GetBookmarkedRecipes returns all bookmarked recipes for a specific child.
func (r *ChildNutritionRepository) GetBookmarkedRecipes(ctx context.Context, childID uuid.UUID) ([]child_nutri.RecipeResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	// Query across multiple days via the junction table for this specific child
	query := `
		SELECT DISTINCT
			r.id, 
			r.name, 
			r.meal_time, 
			r.meal_texture, 
			r.calories, 
			r.protein, 
			r.is_bookmarked,
			r.image_url
		FROM recipes r
		JOIN child_nutrition_recipes cj ON r.id = cj.recipe_id
		JOIN child_nutrition_reports cnr ON cj.child_nutrition_report_id = cnr.id
		WHERE cnr.child_id = $1 
			AND r.is_bookmarked = true
		ORDER BY r.name ASC
	`
	rows, err := r.pool.Query(ctx, query, childID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var recipes []child_nutri.RecipeResponse
	for rows.Next() {
		var rec child_nutri.RecipeResponse
		if err := rows.Scan(&rec.ID, &rec.Name, &rec.MealTime, &rec.MealTexture, &rec.Calories, &rec.Protein, &rec.IsBookmarked, &rec.ImageURL); err == nil {
			recipes = append(recipes, rec)
		}
	}
	return recipes, nil
}

// GetNutritionReportsByMonth aggregates monthly data up to beforeDate (YYYY-MM-DD).
func (r *ChildNutritionRepository) GetNutritionReportsByMonth(ctx context.Context, childID uuid.UUID, month, year int, beforeDate string) ([]child_nutri.NutritionReportSummaryResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	query := `
		SELECT 
			r.id, 
			r.created_at, 
			r.report_date,
			r.calories, 
			r.target_calories,
			r.protein, 
			r.target_protein,
			r.fat, 
			r.target_fat,
			r.carbohydrate, 
			r.target_carbohydrate,
			COALESCE(
				ARRAY_AGG(rec.meal_time) FILTER (WHERE cnr.portions_consumed > 0), 
				'{}'
			) as meal_times
		FROM child_nutrition_reports r
		LEFT JOIN child_nutrition_recipes cnr ON cnr.child_nutrition_report_id = r.id
		LEFT JOIN recipes rec ON rec.id = cnr.recipe_id
		WHERE 
			r.child_id = $1 
			AND EXTRACT(MONTH FROM r.report_date)::int = $2::int
			AND EXTRACT(YEAR FROM r.report_date)::int = $3::int
			AND r.report_date < $4::date
		GROUP BY r.id
		ORDER BY r.report_date ASC
	`
	rows, err := r.pool.Query(ctx, query, childID, month, year, beforeDate)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	results := make([]child_nutri.NutritionReportSummaryResponse, 0)
	for rows.Next() {
		var res child_nutri.NutritionReportSummaryResponse
		var rDate time.Time
		if err := rows.Scan(
			&res.ID, &res.CreatedAt, &rDate,
			&res.Calories, &res.TargetCalories,
			&res.Protein, &res.TargetProtein,
			&res.Fat, &res.TargetFat,
			&res.Carbohydrate, &res.TargetCarbohydrate,
			&res.MealTimes,
		); err == nil {
			res.ReportDate = rDate.Format("2006-01-02")
			results = append(results, res)
		}
	}
	return results, nil
}

// GetDailyShopByMother fetches daily shop ingredients for all children of a mother.
func (r *ChildNutritionRepository) GetDailyShopByMother(ctx context.Context, motherProfileID uuid.UUID, targetDate time.Time) ([]child_nutri.DailyShopReport, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	query := `
		SELECT
			cnr.id AS report_id,
			c.full_name,
			mi.recipe_id,
			mi.slot,
			mi.unit,
			mi.priority,
			i.name AS ingredient_name
		FROM children c
		JOIN child_nutrition_reports cnr ON cnr.child_id = c.id
		JOIN child_nutrition_recipes cjr ON cjr.child_nutrition_report_id = cnr.id
		JOIN recipes r ON r.id = cjr.recipe_id
		JOIN main_ingredients mi ON mi.recipe_id = r.id
		JOIN ingredients i ON i.id = mi.ingredient_id
		WHERE c.mother_profile_id = $1
			AND cnr.report_date = $2
			AND c.deleted_at IS NULL
		ORDER BY cnr.id, c.full_name, mi.recipe_id, mi.slot, mi.priority ASC
	`
	rows, err := r.pool.Query(ctx, query, motherProfileID, targetDate)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	flatRows := make([]FlatIngredientRow, 0)
	for rows.Next() {
		var row FlatIngredientRow
		if err := rows.Scan(&row.ReportID, &row.ChildName, &row.RecipeID, &row.Slot, &row.Unit, &row.Priority, &row.IngredientName); err != nil {
			return nil, fmt.Errorf("scan daily shop row: %w", err)
		}
		flatRows = append(flatRows, row)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("iterate daily shop rows: %w", err)
	}

	return groupDailyShopIngredients(flatRows)
}

// GetDailyShopByCaregiver fetches daily shop ingredients for children engaged by a caregiver.
func (r *ChildNutritionRepository) GetDailyShopByCaregiver(ctx context.Context, caregiverProfileID uuid.UUID, targetDate time.Time) ([]child_nutri.DailyShopReport, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()

	query := `
		SELECT
			cnr.id AS report_id,
			c.full_name,
			mi.recipe_id,
			mi.slot,
			mi.unit,
			mi.priority,
			i.name AS ingredient_name
		FROM children c
		JOIN caregiver_engagements ce ON ce.child_id = c.id
		JOIN child_nutrition_reports cnr ON cnr.child_id = c.id
		JOIN child_nutrition_recipes cjr ON cjr.child_nutrition_report_id = cnr.id
		JOIN recipes r ON r.id = cjr.recipe_id
		JOIN main_ingredients mi ON mi.recipe_id = r.id
		JOIN ingredients i ON i.id = mi.ingredient_id
		WHERE ce.caregiver_profile_id = $1
			AND ce.deleted_at IS NULL
			AND cnr.report_date = $2
			AND c.deleted_at IS NULL
		ORDER BY cnr.id, c.full_name, mi.recipe_id, mi.slot, mi.priority ASC
	`
	rows, err := r.pool.Query(ctx, query, caregiverProfileID, targetDate)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	flatRows := make([]FlatIngredientRow, 0)
	for rows.Next() {
		var row FlatIngredientRow
		if err := rows.Scan(&row.ReportID, &row.ChildName, &row.RecipeID, &row.Slot, &row.Unit, &row.Priority, &row.IngredientName); err != nil {
			return nil, fmt.Errorf("scan daily shop row: %w", err)
		}
		flatRows = append(flatRows, row)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("iterate daily shop rows: %w", err)
	}

	return groupDailyShopIngredients(flatRows)
}

// GetRecipeMealTime gets the meal time of a given recipe.
func (r *ChildNutritionRepository) GetRecipeMealTime(ctx context.Context, recipeID uuid.UUID) (string, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	const query = `
		SELECT meal_time 
		FROM recipes WHERE id = $1`
	var mealTime string
	err := r.pool.QueryRow(ctx, query, recipeID).Scan(&mealTime)
	return mealTime, err
}

// ReuseRecipeTx creates a report-specific recipe snapshot and replaces the target meal slot atomically.
func (r *ChildNutritionRepository) ReuseRecipeTx(ctx context.Context, targetReportID uuid.UUID, sourceRecipeID uuid.UUID, expectedChildID uuid.UUID, targetDate time.Time, targetMealTime string) error {
	ctx, cancel := context.WithTimeout(ctx, 15*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)

	const getTargetReportQuery = `
		SELECT child_id, report_date
		FROM child_nutrition_reports
		WHERE id = $1
		FOR UPDATE
	`

	var childID uuid.UUID
	var reportDate time.Time
	err = tx.QueryRow(ctx, getTargetReportQuery, targetReportID).Scan(&childID, &reportDate)
	if err != nil {
		return err
	}
	if childID != expectedChildID {
		return fmt.Errorf("%w: target report child mismatch", ErrForbidden)
	}

	const getSourceRecipeQuery = `
		SELECT r.meal_time, MAX(source_report.report_date)
		FROM recipes r
		JOIN child_nutrition_recipes source_link ON source_link.recipe_id = r.id
		JOIN child_nutrition_reports source_report ON source_report.id = source_link.child_nutrition_report_id
		WHERE r.id = $1 AND source_report.child_id = $2
		GROUP BY r.id, r.meal_time
	`

	var sourceMealTime string
	var sourceReportDate time.Time
	err = tx.QueryRow(ctx, getSourceRecipeQuery, sourceRecipeID, childID).Scan(&sourceMealTime, &sourceReportDate)
	if errors.Is(err, pgx.ErrNoRows) {
		return fmt.Errorf("source recipe not found for child")
	}
	if err != nil {
		return err
	}
	if !sourceReportDate.Before(reportDate) || !sourceReportDate.Before(targetDate) {
		return fmt.Errorf("source recipe must be from an earlier report")
	}
	if sourceMealTime != targetMealTime {
		return fmt.Errorf("source recipe meal_time mismatch")
	}

	const countTargetRecipesQuery = `
		SELECT COUNT(*)
		FROM child_nutrition_recipes cnr
		JOIN recipes r ON r.id = cnr.recipe_id
		WHERE cnr.child_nutrition_report_id = $1
			AND r.meal_time = $2
	`
	var targetRecipeCount int
	err = tx.QueryRow(ctx, countTargetRecipesQuery, targetReportID, targetMealTime).Scan(&targetRecipeCount)
	if err != nil {
		return err
	}
	if targetRecipeCount != 1 {
		return fmt.Errorf("target report meal_time invariant violated: expected exactly one recipe, found %d", targetRecipeCount)
	}

	const getOldRecipeQuery = `
		SELECT r.id
		FROM child_nutrition_recipes cnr
		JOIN recipes r ON r.id = cnr.recipe_id
		WHERE cnr.child_nutrition_report_id = $1
			AND r.meal_time = $2
		FOR UPDATE OF cnr, r
	`
	var oldRecipeID uuid.UUID
	err = tx.QueryRow(ctx, getOldRecipeQuery, targetReportID, targetMealTime).Scan(&oldRecipeID)
	if err != nil {
		return err
	}

	const cloneRecipeQuery = `
		INSERT INTO recipes (
			name, meal_time, meal_texture, calories, protein, carbohydrate, fat,
			description, image_url, cooking_time, is_bookmarked
		)
		SELECT name, meal_time, meal_texture, calories, protein, carbohydrate, fat,
			description, image_url, cooking_time, FALSE
		FROM recipes
		WHERE id = $1
		RETURNING id
	`
	var snapshotRecipeID uuid.UUID
	err = tx.QueryRow(ctx, cloneRecipeQuery, sourceRecipeID).Scan(&snapshotRecipeID)
	if err != nil {
		return err
	}

	const cloneMainIngredientsQuery = `
		INSERT INTO main_ingredients (
			recipe_id, ingredient_id, unit, priority, slot, gram_mentah, gram_matang
		)
		SELECT $1, ingredient_id, unit, priority, slot, gram_mentah, gram_matang
		FROM main_ingredients
		WHERE recipe_id = $2
	`
	if _, err = tx.Exec(ctx, cloneMainIngredientsQuery, snapshotRecipeID, sourceRecipeID); err != nil {
		return err
	}

	const cloneCookingStepsQuery = `
		INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url)
		SELECT $1, step_number, instruction, image_url
		FROM cooking_steps
		WHERE recipe_id = $2
	`
	if _, err = tx.Exec(ctx, cloneCookingStepsQuery, snapshotRecipeID, sourceRecipeID); err != nil {
		return err
	}

	const cloneRecipeSpicesQuery = `
		INSERT INTO recipe_spices (recipe_id, name, unit)
		SELECT $1, name, unit
		FROM recipe_spices
		WHERE recipe_id = $2
	`
	if _, err = tx.Exec(ctx, cloneRecipeSpicesQuery, snapshotRecipeID, sourceRecipeID); err != nil {
		return err
	}

	const deleteTargetRecipeLinkQuery = `
		DELETE FROM child_nutrition_recipes
		WHERE child_nutrition_report_id = $1 AND recipe_id = $2
	`
	if _, err = tx.Exec(ctx, deleteTargetRecipeLinkQuery, targetReportID, oldRecipeID); err != nil {
		return err
	}

	const insertSnapshotRecipeLinkQuery = `
		INSERT INTO child_nutrition_recipes (
			child_nutrition_report_id, recipe_id, portions_consumed
		)
		VALUES ($1, $2, 0)
	`
	if _, err = tx.Exec(ctx, insertSnapshotRecipeLinkQuery, targetReportID, snapshotRecipeID); err != nil {
		return err
	}

	const deleteOrphanRecipeQuery = `
		DELETE FROM recipes
		WHERE id = $1
			AND NOT EXISTS (
				SELECT 1
				FROM child_nutrition_recipes
				WHERE recipe_id = $1
			)
	`
	if _, err = tx.Exec(ctx, deleteOrphanRecipeQuery, oldRecipeID); err != nil {
		return err
	}

	const recalculateTargetReportQuery = `
		WITH recipe_totals AS (
			SELECT
				SUM(r.calories * cnr.portions_consumed) AS calories,
				SUM(r.protein * cnr.portions_consumed) AS protein,
				SUM(r.fat * cnr.portions_consumed) AS fat,
				SUM(r.carbohydrate * cnr.portions_consumed) AS carbohydrate
			FROM child_nutrition_recipes cnr
			JOIN recipes r ON r.id = cnr.recipe_id
			WHERE cnr.child_nutrition_report_id = $1
		)
		UPDATE child_nutrition_reports AS report
		SET calories = recipe_totals.calories,
			protein = recipe_totals.protein,
			fat = recipe_totals.fat,
			carbohydrate = recipe_totals.carbohydrate
		FROM recipe_totals
		WHERE report.id = $1
	`
	if _, err = tx.Exec(ctx, recalculateTargetReportQuery, targetReportID); err != nil {
		return fmt.Errorf("failed to recalculate target report totals: %w", err)
	}

	return tx.Commit(ctx)
}

// SkipMenuAndShift deletes all menu records for target date and shifts future menus backward by 1 day
func (r *ChildNutritionRepository) SkipMenuAndShift(ctx context.Context, childIDs []string, targetDate time.Time) error {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	dateStr := targetDate.Format("2006-01-02")

	// Start transaction
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("failed to begin transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	// Step 1: Collect recipe IDs that will become orphans
	recipeIDsQuery := `
		SELECT DISTINCT cnr.recipe_id
		FROM child_nutrition_recipes cnr
		JOIN child_nutrition_reports rep ON rep.id = cnr.child_nutrition_report_id
		WHERE rep.child_id = ANY($1::uuid[])
			AND rep.report_date = $2
	`
	rows, err := tx.Query(ctx, recipeIDsQuery, childIDs, dateStr)
	if err != nil {
		return fmt.Errorf("failed to query recipe IDs: %w", err)
	}
	defer rows.Close()

	var recipeIDs []string
	for rows.Next() {
		var recipeID uuid.UUID
		if err := rows.Scan(&recipeID); err != nil {
			return fmt.Errorf("failed to scan recipe ID: %w", err)
		}
		recipeIDs = append(recipeIDs, recipeID.String())
	}
	if err := rows.Err(); err != nil {
		return fmt.Errorf("failed while iterating recipe IDs: %w", err)
	}

	// Step 2: Delete child_nutrition_reports (cascade deletes child_nutrition_recipes)
	deleteReportsQuery := `
		DELETE FROM child_nutrition_reports
		WHERE child_id = ANY($1::uuid[])
			AND report_date = $2
	`
	if _, err := tx.Exec(ctx, deleteReportsQuery, childIDs, dateStr); err != nil {
		return fmt.Errorf("failed to delete nutrition reports: %w", err)
	}

	// Step 3: Delete orphan recipes (cascade deletes main_ingredients and recipe_spices)
	if len(recipeIDs) > 0 {
		deleteRecipesQuery := `
			DELETE FROM recipes
			WHERE id = ANY($1::uuid[])
		`
		if _, err := tx.Exec(ctx, deleteRecipesQuery, recipeIDs); err != nil {
			return fmt.Errorf("failed to delete orphan recipes: %w", err)
		}
	}

	// Step 4: Delete menu statuses for target date
	deleteStatusesQuery := `
		DELETE FROM child_menu_statuses
		WHERE child_id = ANY($1::uuid[])
			AND menu_date = $2
	`
	if _, err := tx.Exec(ctx, deleteStatusesQuery, childIDs, dateStr); err != nil {
		return fmt.Errorf("failed to delete menu statuses: %w", err)
	}

	// Steps 5-6: Shift dates in ascending order so each destination is vacant
	// before updating the next date. Bulk UPDATE does not guarantee row order.
	futureDatesQuery := `
		SELECT report_date AS menu_date FROM child_nutrition_reports
		WHERE child_id = ANY($1::uuid[]) AND report_date > $2::date
		UNION
		SELECT menu_date FROM child_menu_statuses
		WHERE child_id = ANY($1::uuid[]) AND menu_date > $2::date
		ORDER BY menu_date ASC
	`
	dateRows, err := tx.Query(ctx, futureDatesQuery, childIDs, dateStr)
	if err != nil {
		return fmt.Errorf("failed to query future menu dates: %w", err)
	}
	var futureDates []time.Time
	for dateRows.Next() {
		var date time.Time
		if err := dateRows.Scan(&date); err != nil {
			dateRows.Close()
			return fmt.Errorf("failed to scan future menu date: %w", err)
		}
		futureDates = append(futureDates, date)
	}
	dateRows.Close()
	if err := dateRows.Err(); err != nil {
		return fmt.Errorf("failed while iterating future menu dates: %w", err)
	}

	shiftReportsQuery := `
		UPDATE child_nutrition_reports
		SET report_date = report_date - INTERVAL '1 day'
		WHERE child_id = ANY($1::uuid[])
			AND report_date = $2::date
	`
	shiftStatusesQuery := `
		UPDATE child_menu_statuses
		SET menu_date = menu_date - INTERVAL '1 day'
		WHERE child_id = ANY($1::uuid[])
			AND menu_date = $2::date
	`

	for _, date := range futureDates {
		originalDate := date.Format("2006-01-02")
		if _, err := tx.Exec(ctx, shiftReportsQuery, childIDs, originalDate); err != nil {
			return fmt.Errorf("failed to shift nutrition reports: %w", err)
		}
		if _, err := tx.Exec(ctx, shiftStatusesQuery, childIDs, originalDate); err != nil {
			return fmt.Errorf("failed to shift menu statuses: %w", err)
		}
	}

	// Commit transaction
	if err := tx.Commit(ctx); err != nil {
		return fmt.Errorf("failed to commit transaction: %w", err)
	}

	return nil
}

// ================================== HELPER FUNCTION ===================================
var unitRegex = regexp.MustCompile(`(?i)^([\d.]+)\s*([a-z]+(?:\s+[a-z]+)*)(?:\s*\(\s*([\d.]+)\s*([a-z]+)\s*\))?$`)

// Optional parenthesised part is returned as zeros/empty string when absent.
func parseComplexUnit(s string) (float64, string, float64, string, bool) {
	// parseComplexUnit parses "1.6 sdm (16g)" → (1.6, "sdm", 16, "g", true)
	// or "16g"                                → (16,  "g",   0,  "",  true).
	m := unitRegex.FindStringSubmatch(strings.TrimSpace(s))
	if len(m) == 0 {
		return 0, "", 0, "", false
	}
	v1, _ := strconv.ParseFloat(m[1], 64)
	v2, _ := strconv.ParseFloat(m[3], 64) // safe: ParseFloat("") returns 0
	return v1, m[2], v2, m[4], true
}

// aggregateShoppingList groups items by IngredientID and sums their units if they have matching measurements.
func aggregateShoppingList(items []child_nutri.ShoppingListItem) []child_nutri.ShoppingListItem {
	mainMap := make(map[string]*child_nutri.ShoppingListItem)
	var orderedKeys []string

	for _, item := range items {
		if ext, exists := mainMap[item.IngredientID]; !exists {
			// First time seeing this ingredient — register it and remember insertion order
			orderedKeys = append(orderedKeys, item.IngredientID)
			clone := item // copy value to avoid capturing loop variable by reference
			mainMap[item.IngredientID] = &clone
		} else {
			va1, ua1, vb1, ub1, ok1 := parseComplexUnit(ext.Unit)
			va2, ua2, vb2, ub2, ok2 := parseComplexUnit(item.Unit)

			// Only sum when both units are parseable and their labels match exactly
			if ok1 && ok2 && ua1 == ua2 && ub1 == ub2 {
				sumA := math.Round((va1+va2)*100) / 100
				sumB := math.Round((vb1+vb2)*100) / 100
				if ub1 != "" { // e.g. "1.6 sdm (16g)" + "1.6 sdm (16g)" → "3.2 sdm (32g)"
					ext.Unit = fmt.Sprintf("%g %s (%g%s)", sumA, ua1, sumB, ub1)
				} else { // e.g. "16g" + "16g" → "32 g"
					ext.Unit = fmt.Sprintf("%g %s", sumA, ua1)
				}
			}
		}
	}

	result := make([]child_nutri.ShoppingListItem, 0, len(orderedKeys))
	for _, k := range orderedKeys {
		result = append(result, *mainMap[k])
	}
	return result
}

// FlatIngredientRow is used internally to scan join results before grouping.
type FlatIngredientRow struct {
	ReportID       uuid.UUID
	ChildName      string
	RecipeID       uuid.UUID
	Slot           string
	Unit           string
	Priority       int
	IngredientName string
}

// groupDailyShopIngredients groups flat rows by report, then by recipe and slot.
func groupDailyShopIngredients(rows []FlatIngredientRow) ([]child_nutri.DailyShopReport, error) {
	type ingredientKey struct {
		reportID uuid.UUID
		recipeID uuid.UUID
		slot     string
	}
	type ingredientLocation struct {
		reportIndex     int
		ingredientIndex int
	}

	reports := make([]child_nutri.DailyShopReport, 0)
	reportIndexes := make(map[uuid.UUID]int)
	ingredients := make(map[ingredientKey]ingredientLocation)

	for _, row := range rows {
		reportIndex, exists := reportIndexes[row.ReportID]
		if !exists {
			reportIndex = len(reports)
			reportIndexes[row.ReportID] = reportIndex
			reports = append(reports, child_nutri.DailyShopReport{
				ReportID:     row.ReportID,
				ChildName:    row.ChildName,
				ShoppingList: make([]child_nutri.DailyShopIngredient, 0),
			})
		}

		key := ingredientKey{reportID: row.ReportID, recipeID: row.RecipeID, slot: row.Slot}
		if row.Priority == 1 {
			if _, exists := ingredients[key]; exists {
				return nil, fmt.Errorf("daily shop invariant violated: duplicate priority 1 for report %s, recipe %s, slot %q", row.ReportID, row.RecipeID, row.Slot)
			}

			shoppingList := &reports[reportIndex].ShoppingList
			ingredientIndex := len(*shoppingList)
			*shoppingList = append(*shoppingList, child_nutri.DailyShopIngredient{
				Name:        row.IngredientName,
				Unit:        row.Unit,
				Priority:    row.Priority,
				Slot:        row.Slot,
				RecipeID:    row.RecipeID,
				Substitutes: make([]child_nutri.DailyShopSubstitute, 0),
			})
			ingredients[key] = ingredientLocation{reportIndex: reportIndex, ingredientIndex: ingredientIndex}
			continue
		}

		location, exists := ingredients[key]
		if !exists {
			return nil, fmt.Errorf("daily shop invariant violated: missing priority 1 for report %s, recipe %s, slot %q", row.ReportID, row.RecipeID, row.Slot)
		}
		ingredient := &reports[location.reportIndex].ShoppingList[location.ingredientIndex]
		ingredient.Substitutes = append(ingredient.Substitutes, child_nutri.DailyShopSubstitute{
			Name:     row.IngredientName,
			Unit:     row.Unit,
			Priority: row.Priority,
		})
	}

	return reports, nil
}
