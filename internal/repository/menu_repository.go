package repository

import (
	"context"
	"fmt"
	"strings"
	"time"

	"nusagizi_be/internal/models/menu"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type MenuRepository struct {
	pool *pgxpool.Pool
}

func NewMenuRepository(pool *pgxpool.Pool) *MenuRepository {
	return &MenuRepository{pool: pool}
}

// ReplaceTodayMenu performs a complete "delete then insert" of a child's daily menu in one atomic database transaction.
// If the child already has a menu for today, it deletes the old menu and inserts the new AI-generated one.
// The transaction guarantees that if any insertion fails midway, the entire process rolls back, ensuring the old menu is not accidentally lost and no partial data is saved.
func (r *MenuRepository) ReplaceTodayMenu(
	ctx context.Context,
	childID uuid.UUID,
	today time.Time,
	targetCalories, targetProtein, targetFat, targetCarbo float64,
	menuData menu.FoodEngineMenu,
) error {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("failed to begin transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	// Get old CNR ID for orphan cleanup
	var existingCNR_ID uuid.UUID
	err = tx.QueryRow(ctx, `
		SELECT id FROM child_nutrition_reports 
		WHERE child_id = $1 AND report_date = $2`,
		childID, today.Format("2006-01-02")).Scan(&existingCNR_ID)

	if err == nil && existingCNR_ID != uuid.Nil {
		// Collect old recipe IDs
		var oldRecipeIDs []uuid.UUID

		const selectRecipeQuery = `
			SELECT recipe_id 
			FROM child_nutrition_recipes 
			WHERE child_nutrition_report_id = $1`

		rows, _ := tx.Query(ctx, selectRecipeQuery, existingCNR_ID)
		for rows.Next() {
			var id uuid.UUID
			if rows.Scan(&id) == nil {
				oldRecipeIDs = append(oldRecipeIDs, id)
			}
		}
		rows.Close()

		// Delete existing menu for today (CASCADE automatically removes relations in junction)
		const deleteQuery = `
			DELETE FROM child_nutrition_reports 
			WHERE id = $1`
		if _, err := tx.Exec(ctx, deleteQuery, existingCNR_ID); err != nil {
			return fmt.Errorf("failed to delete existing menu: %w", err)
		}

		// Delete Orphan Recipes
		if len(oldRecipeIDs) > 0 {
			var recipeIDStrs []string
			for _, id := range oldRecipeIDs {
				recipeIDStrs = append(recipeIDStrs, id.String())
			}
			const deleteOrphans = `
				DELETE FROM recipes 
				WHERE id = ANY($1::uuid[]) 
					AND NOT EXISTS (
						SELECT 1 
						FROM child_nutrition_recipes 
						WHERE recipe_id = recipes.id
					)`
			if _, err := tx.Exec(ctx, deleteOrphans, recipeIDStrs); err != nil {
				return fmt.Errorf("failed to delete orphan recipes: %w", err)
			}
		}
	} else if err != pgx.ErrNoRows {
		return fmt.Errorf("failed to check existing menu: %w", err)
	}

	// Insert new nutrition report
	const reportQuery = `
		INSERT INTO child_nutrition_reports
		(child_id, report_date, target_calories, target_protein, target_fat, target_carbohydrate, calories, protein, fat, carbohydrate)
		VALUES ($1, $2, $3, $4, $5, $6, 0, 0, 0, 0) RETURNING id`

	var reportID uuid.UUID
	if err := tx.QueryRow(ctx, reportQuery, childID, today.Format("2006-01-02"), targetCalories, targetProtein, targetFat, targetCarbo).Scan(&reportID); err != nil {
		return fmt.Errorf("failed to insert nutrition report: %w", err)
	}

	// Insert recipes (breakfast, lunch, dinner)
	for mealTime, sesi := range menuData.Sesi {
		if err := r.insertSlotRecipe(ctx, tx, reportID, mealTime, sesi); err != nil {
			return err
		}
	}

	// Insert recipes (morning_snack, afternoon_snack)
	for mealTime, selingan := range menuData.Selingan {
		if err := r.insertSelinganSlot(ctx, tx, reportID, mealTime, selingan); err != nil {
			return err
		}
	}

	// Upsert status 'menu_created' in child_menu_statuses atomically
	const upsertStatusQuery = `
		INSERT INTO child_menu_statuses (child_id, menu_date, status)
		VALUES ($1, $2, 'menu_created')
		ON CONFLICT (child_id, menu_date)
		DO UPDATE SET status = EXCLUDED.status, updated_at = now()`
	if _, err := tx.Exec(ctx, upsertStatusQuery, childID, today.Format("2006-01-02")); err != nil {
		return fmt.Errorf("failed to upsert child_menu_statuses: %w", err)
	}

	if err := tx.Commit(ctx); err != nil {
		return fmt.Errorf("failed to commit transaction: %w", err)
	}
	return nil
}

// deleteSlotRecipe deterministically deletes a recipe for a meal_time slot from child_nutrition_recipes, then from recipes.
func (r *MenuRepository) deleteSlotRecipe(ctx context.Context, tx pgx.Tx, reportID uuid.UUID, mealTime string) error {
	var oldRecipeID uuid.UUID
	err := tx.QueryRow(ctx, `
		SELECT cnr.recipe_id
		FROM child_nutrition_recipes cnr
		JOIN recipes r ON cnr.recipe_id = r.id
		WHERE cnr.child_nutrition_report_id = $1 AND r.meal_time = $2
	`, reportID, mealTime).Scan(&oldRecipeID)

	if err != nil {
		if err == pgx.ErrNoRows {
			return nil // No recipe in this slot, nothing to delete
		}
		return fmt.Errorf("failed to find old recipe for slot %s: %w", mealTime, err)
	}

	// Delete junction first (prevents foreign key violation)
	if _, err := tx.Exec(ctx, `
		DELETE FROM child_nutrition_recipes
		WHERE child_nutrition_report_id = $1 AND recipe_id = $2
	`, reportID, oldRecipeID); err != nil {
		return fmt.Errorf("failed to delete junction for recipe %s: %w", oldRecipeID, err)
	}

	// Delete recipe (cascades to main_ingredients, cooking_steps, recipe_spices)
	if _, err := tx.Exec(ctx, `DELETE FROM recipes WHERE id = $1`, oldRecipeID); err != nil {
		return fmt.Errorf("failed to delete recipe %s: %w", oldRecipeID, err)
	}

	return nil
}

// insertSlotRecipe inserts a new main meal recipe into the database and links it to the report.
func (r *MenuRepository) insertSlotRecipe(ctx context.Context, tx pgx.Tx, reportID uuid.UUID, mealTime string, sesi menu.FoodEngineSesi) error {
	dbMealTime := mapMealTime(mealTime)
	waktuMasak := sesi.PanduanMasak.WaktuMasak
	cal, pro, fat, car := 0.0, 0.0, 0.0, 0.0
	if m, ok := sesi.Makro["energi"]; ok {
		cal = m.Dapat
	}
	if m, ok := sesi.Makro["protein"]; ok {
		pro = m.Dapat
	}
	if m, ok := sesi.Makro["lemak"]; ok {
		fat = m.Dapat
	}
	if m, ok := sesi.Makro["karbo"]; ok {
		car = m.Dapat
	}

	const recipeQuery = `
		INSERT INTO recipes
		(name, description, meal_time, meal_texture, cooking_time, calories, protein, fat, carbohydrate, is_bookmarked, image_url)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, false, $10) RETURNING id`

	imageURL := getDefaultRecipeImage(sesi.PanduanMasak.ResepNama)

	var recipeID uuid.UUID
	err := tx.QueryRow(ctx, recipeQuery,
		sesi.PanduanMasak.ResepNama, sesi.PanduanMasak.Catatan, dbMealTime, sesi.PanduanMasak.Tekstur, waktuMasak,
		cal, pro, fat, car, imageURL,
	).Scan(&recipeID)
	if err != nil {
		return fmt.Errorf("failed to insert recipe %s: %w", mealTime, err)
	}

	// Insert junction
	if _, err := tx.Exec(ctx, `INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES ($1, $2, 0)`, reportID, recipeID); err != nil {
		return fmt.Errorf("failed to insert junction for %s: %w", mealTime, err)
	}

	return insertRecipeDetails(ctx, tx, recipeID, sesi.Bahan, sesi.PanduanMasak)
}

// insertSelinganSlot inserts a snack recipe into the database and links it to the report.
func (r *MenuRepository) insertSelinganSlot(ctx context.Context, tx pgx.Tx, reportID uuid.UUID, mealTime string, selingan menu.FoodEngineSelingan) error {
	dbMealTime := mapMealTime(mealTime)
	desc := ""
	if len(selingan.Pesan) > 0 {
		desc = selingan.Pesan[0]
	}

	const selinganRecipeQuery = `
		INSERT INTO recipes
		(name, description, meal_time, meal_texture, cooking_time, calories, protein, fat, carbohydrate, is_bookmarked, image_url)
		VALUES ($1, $2, $3, '', '', $4, $5, $6, $7, false, $8) RETURNING id`

	imageURL := getDefaultRecipeImage(selingan.Resep.Nama)

	var recipeID uuid.UUID
	err := tx.QueryRow(ctx, selinganRecipeQuery,
		selingan.Resep.Nama, desc, dbMealTime,
		selingan.Makro.Energi, selingan.Makro.Protein, selingan.Makro.Lemak, selingan.Makro.Karbo, imageURL,
	).Scan(&recipeID)
	if err != nil {
		return fmt.Errorf("failed to insert recipe selingan %s: %w", mealTime, err)
	}

	if _, err := tx.Exec(ctx, `INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES ($1, $2, 0)`, reportID, recipeID); err != nil {
		return fmt.Errorf("failed to insert junction selingan for %s: %w", mealTime, err)
	}

	return insertSelinganDetails(ctx, tx, recipeID, selingan.Bahan, selingan.Resep.Langkah)
}

// SelectiveReplaceMenu saves a child's menu for a specific date using Selective Replace:
//   - If no menu exists for this date, it performs a complete fresh insertion.
//   - If a menu already exists, it updates the target macros and replaces only unconsumed meal slots (portions_consumed == 0), leaving consumed meal slots (portions_consumed > 0) untouched.
func (r *MenuRepository) SelectiveReplaceMenu(
	ctx context.Context,
	childID uuid.UUID,
	date time.Time,
	targetCalories, targetProtein, targetFat, targetCarbo float64,
	menuData menu.FoodEngineMenu,
) error {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("failed to begin transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	var existingCNR_ID uuid.UUID
	err = tx.QueryRow(ctx, `
		SELECT id FROM child_nutrition_reports 
		WHERE child_id = $1 AND report_date = $2`,
		childID, date.Format("2006-01-02")).Scan(&existingCNR_ID)

	if err != nil && err != pgx.ErrNoRows {
		return fmt.Errorf("failed to check existing menu: %w", err)
	}

	// Case 1: No report exists yet for this date -> Full Insert
	if err == pgx.ErrNoRows || existingCNR_ID == uuid.Nil {
		const reportQuery = `
			INSERT INTO child_nutrition_reports
			(child_id, report_date, target_calories, target_protein, target_fat, target_carbohydrate, calories, protein, fat, carbohydrate)
			VALUES ($1, $2, $3, $4, $5, $6, 0, 0, 0, 0) RETURNING id`

		var reportID uuid.UUID
		if err := tx.QueryRow(ctx, reportQuery, childID, date.Format("2006-01-02"), targetCalories, targetProtein, targetFat, targetCarbo).Scan(&reportID); err != nil {
			return fmt.Errorf("failed to insert nutrition report: %w", err)
		}

		for mealTime, sesi := range menuData.Sesi {
			if err := r.insertSlotRecipe(ctx, tx, reportID, mealTime, sesi); err != nil {
				return err
			}
		}
		for mealTime, selingan := range menuData.Selingan {
			if err := r.insertSelinganSlot(ctx, tx, reportID, mealTime, selingan); err != nil {
				return err
			}
		}

		// Upsert status 'menu_created' in child_menu_statuses atomically
		const upsertStatusQuery = `
			INSERT INTO child_menu_statuses (child_id, menu_date, status)
			VALUES ($1, $2, 'menu_created')
			ON CONFLICT (child_id, menu_date)
			DO UPDATE SET status = EXCLUDED.status, updated_at = now()`
		if _, err := tx.Exec(ctx, upsertStatusQuery, childID, date.Format("2006-01-02")); err != nil {
			return fmt.Errorf("failed to upsert child_menu_statuses: %w", err)
		}

		return tx.Commit(ctx)
	}

	// Case 2: Report exists -> Selective Replace
	// Step 2: Update target macros directly from the new AI engine response
	const updateTargetQuery = `
		UPDATE child_nutrition_reports
		SET target_calories = $1, target_protein = $2,
			target_fat = $3, target_carbohydrate = $4
		WHERE id = $5`
	if _, err := tx.Exec(ctx, updateTargetQuery, targetCalories, targetProtein, targetFat, targetCarbo, existingCNR_ID); err != nil {
		return fmt.Errorf("failed to update target macros: %w", err)
	}

	// Step 3: Identify consumed meal slots (portions_consumed > 0)
	const queryConsumed = `
		SELECT r.meal_time
		FROM child_nutrition_recipes cnr
		JOIN recipes r ON cnr.recipe_id = r.id
		WHERE cnr.child_nutrition_report_id = $1 AND cnr.portions_consumed > 0`
	rows, err := tx.Query(ctx, queryConsumed, existingCNR_ID)
	if err != nil {
		return fmt.Errorf("failed to query consumed slots: %w", err)
	}
	consumedSlots := make(map[string]bool)
	for rows.Next() {
		var mt string
		if err := rows.Scan(&mt); err == nil {
			consumedSlots[mt] = true
		}
	}
	rows.Close()

	// Step 4: Selective replace per slot (tepat 5 sesi)
	for mealTime, sesi := range menuData.Sesi {
		dbMealTime := mapMealTime(mealTime)
		if consumedSlots[dbMealTime] {
			continue // Already consumed
		}
		if err := r.deleteSlotRecipe(ctx, tx, existingCNR_ID, dbMealTime); err != nil {
			return err
		}
		if err := r.insertSlotRecipe(ctx, tx, existingCNR_ID, mealTime, sesi); err != nil {
			return err
		}
	}

	for mealTime, selingan := range menuData.Selingan {
		dbMealTime := mapMealTime(mealTime)
		if consumedSlots[dbMealTime] {
			continue // Already consumed
		}
		if err := r.deleteSlotRecipe(ctx, tx, existingCNR_ID, dbMealTime); err != nil {
			return err
		}
		if err := r.insertSelinganSlot(ctx, tx, existingCNR_ID, mealTime, selingan); err != nil {
			return err
		}
	}

	// Upsert status 'menu_created' in child_menu_statuses atomically
	const upsertStatusQuery = `
		INSERT INTO child_menu_statuses (child_id, menu_date, status)
		VALUES ($1, $2, 'menu_created')
		ON CONFLICT (child_id, menu_date)
		DO UPDATE SET status = EXCLUDED.status, updated_at = now()`
	if _, err := tx.Exec(ctx, upsertStatusQuery, childID, date.Format("2006-01-02")); err != nil {
		return fmt.Errorf("failed to upsert child_menu_statuses: %w", err)
	}

	return tx.Commit(ctx)
}

// SaveChildMenuBlockerStatus updates or inserts a child's blocker status for a specific date,
// and removes any existing stale nutrition report and its recipes for that date in an atomic transaction.
func (r *MenuRepository) SaveChildMenuBlockerStatus(ctx context.Context, childID uuid.UUID, date time.Time, status string) error {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("failed to begin transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	dateStr := date.Format("2006-01-02")

	// Delete any existing stale CNR and orphan recipes for this child & date
	var existingCNR_ID uuid.UUID
	err = tx.QueryRow(ctx, `SELECT id FROM child_nutrition_reports WHERE child_id = $1 AND report_date = $2`, childID, dateStr).Scan(&existingCNR_ID)
	if err == nil && existingCNR_ID != uuid.Nil {
		var oldRecipeIDs []uuid.UUID
		rows, _ := tx.Query(ctx, `SELECT recipe_id FROM child_nutrition_recipes WHERE child_nutrition_report_id = $1`, existingCNR_ID)
		for rows.Next() {
			var id uuid.UUID
			if rows.Scan(&id) == nil {
				oldRecipeIDs = append(oldRecipeIDs, id)
			}
		}
		rows.Close()

		if _, err := tx.Exec(ctx, `DELETE FROM child_nutrition_reports WHERE id = $1`, existingCNR_ID); err != nil {
			return fmt.Errorf("failed to delete stale report: %w", err)
		}

		if len(oldRecipeIDs) > 0 {
			var recipeIDStrs []string
			for _, id := range oldRecipeIDs {
				recipeIDStrs = append(recipeIDStrs, id.String())
			}
			const deleteOrphans = `
				DELETE FROM recipes 
				WHERE id = ANY($1::uuid[]) 
					AND NOT EXISTS (
						SELECT 1 
						FROM child_nutrition_recipes 
						WHERE recipe_id = recipes.id
					)`
			_, _ = tx.Exec(ctx, deleteOrphans, recipeIDStrs)
		}
	}

	// Upsert status into child_menu_statuses
	const upsertQuery = `
		INSERT INTO child_menu_statuses (child_id, menu_date, status)
		VALUES ($1, $2, $3)
		ON CONFLICT (child_id, menu_date)
		DO UPDATE SET status = EXCLUDED.status, updated_at = now()`
	if _, err := tx.Exec(ctx, upsertQuery, childID, dateStr, status); err != nil {
		return fmt.Errorf("failed to upsert blocker status: %w", err)
	}

	return tx.Commit(ctx)
}

// SaveMultiDayBlockerStatus saves blocker status for multiple children across a date range (e.g. 7 days),
// deleting any stale reports for those dates, all inside a single database transaction.
func (r *MenuRepository) SaveMultiDayBlockerStatus(ctx context.Context, childStatuses map[uuid.UUID]string, startDate time.Time, totalDays int) error {
	ctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()

	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("failed to begin transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	for offset := 0; offset < totalDays; offset++ {
		targetDate := startDate.AddDate(0, 0, offset)
		dateStr := targetDate.Format("2006-01-02")

		for childID, status := range childStatuses {
			// Delete stale CNR if exists
			var existingCNR_ID uuid.UUID
			err := tx.QueryRow(ctx, `SELECT id FROM child_nutrition_reports WHERE child_id = $1 AND report_date = $2`, childID, dateStr).Scan(&existingCNR_ID)
			if err == nil && existingCNR_ID != uuid.Nil {
				var oldRecipeIDs []uuid.UUID
				rows, _ := tx.Query(ctx, `SELECT recipe_id FROM child_nutrition_recipes WHERE child_nutrition_report_id = $1`, existingCNR_ID)
				for rows.Next() {
					var id uuid.UUID
					if rows.Scan(&id) == nil {
						oldRecipeIDs = append(oldRecipeIDs, id)
					}
				}
				rows.Close()

				_, _ = tx.Exec(ctx, `DELETE FROM child_nutrition_reports WHERE id = $1`, existingCNR_ID)
				if len(oldRecipeIDs) > 0 {
					var recipeIDStrs []string
					for _, id := range oldRecipeIDs {
						recipeIDStrs = append(recipeIDStrs, id.String())
					}
					const deleteOrphans = `
						DELETE FROM recipes 
						WHERE id = ANY($1::uuid[]) 
							AND NOT EXISTS (
								SELECT 1 
								FROM child_nutrition_recipes 
								WHERE recipe_id = recipes.id
							)`
					_, _ = tx.Exec(ctx, deleteOrphans, recipeIDStrs)
				}
			}

			// Upsert status
			const upsertQuery = `
				INSERT INTO child_menu_statuses (child_id, menu_date, status)
				VALUES ($1, $2, $3)
				ON CONFLICT (child_id, menu_date)
				DO UPDATE SET status = EXCLUDED.status, updated_at = now()`
			if _, err := tx.Exec(ctx, upsertQuery, childID, dateStr, status); err != nil {
				return fmt.Errorf("failed to upsert multi-day blocker status for child %s on %s: %w", childID, dateStr, err)
			}
		}
	}

	return tx.Commit(ctx)
}

// insertRecipeDetails inserts the "sesi" ingredients and their substitutes for a recipe.
func insertRecipeDetails(ctx context.Context, tx pgx.Tx, recipeID uuid.UUID, bahan []menu.FoodEngineBahan, panduan menu.FoodEnginePanduanMasak) error {
	const queryPriority = `
		INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang)
		VALUES ($1, $2, $3, $4, $5, $6, $7)`

	seenIngredientIDs := make(map[string]struct{})
	for _, b := range bahan {
		priority := 1
		if _, seen := seenIngredientIDs[b.Kode]; !seen {
			if _, err := tx.Exec(ctx, queryPriority, recipeID, b.Kode, b.Satuan, b.Slot, priority, b.GramMentah, b.GramMatang); err != nil {
				return fmt.Errorf("failed to insert main ingredient %s: %w", b.Kode, err)
			}
			seenIngredientIDs[b.Kode] = struct{}{}
			priority++
		}

		for _, p := range b.Substitutes {
			if _, seen := seenIngredientIDs[p.Kode]; seen {
				continue
			}
			if _, err := tx.Exec(ctx, queryPriority, recipeID, p.Kode, p.Satuan, b.Slot, priority, p.GramMentah, p.GramMatang); err != nil {
				return fmt.Errorf("failed to insert substitute ingredient %s: %w", p.Kode, err)
			}
			seenIngredientIDs[p.Kode] = struct{}{}
			priority++
		}
	}
	const stepQuery = `
		INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url)
		VALUES ($1, $2, $3, '')`

	for i, langkah := range panduan.Langkah {
		if _, err := tx.Exec(ctx, stepQuery, recipeID, i+1, langkah); err != nil {
			return fmt.Errorf("failed to insert cooking step %d: %w", i+1, err)
		}
	}

	const spiceQuery = `
		INSERT INTO recipe_spices (recipe_id, name, unit)
		VALUES ($1, $2, $3)`

	for _, bumbu := range panduan.Bumbu {
		if _, err := tx.Exec(ctx, spiceQuery, recipeID, bumbu.Nama, bumbu.Satuan); err != nil {
			return fmt.Errorf("failed to insert recipe spice %s: %w", bumbu.Nama, err)
		}
	}
	return nil
}

// insertSelinganDetails inserts the "selingan" ingredients and their substitutes for a recipe.
func insertSelinganDetails(ctx context.Context, tx pgx.Tx, recipeID uuid.UUID, bahan []menu.FoodEngineBahan, langkah []string) error {
	const queryPriority = `
		INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang)
		VALUES ($1, $2, $3, $4, $5, $6, $7)`

	seenIngredientIDs := make(map[string]struct{})
	for _, b := range bahan {
		priority := 1
		if _, seen := seenIngredientIDs[b.Kode]; !seen {
			if _, err := tx.Exec(ctx, queryPriority, recipeID, b.Kode, b.Satuan, b.Slot, priority, b.GramMentah, b.GramMatang); err != nil {
				return fmt.Errorf("failed to insert main ingredient %s: %w", b.Kode, err)
			}
			seenIngredientIDs[b.Kode] = struct{}{}
			priority++
		}

		for _, p := range b.Substitutes {
			if _, seen := seenIngredientIDs[p.Kode]; seen {
				continue
			}
			if _, err := tx.Exec(ctx, queryPriority, recipeID, p.Kode, p.Satuan, b.Slot, priority, p.GramMentah, p.GramMatang); err != nil {
				return fmt.Errorf("failed to insert substitute ingredient %s: %w", p.Kode, err)
			}
			seenIngredientIDs[p.Kode] = struct{}{}
			priority++
		}
	}
	const stepQuery = `
		INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url)
		VALUES ($1, $2, $3, '')`

	for i, l := range langkah {
		if _, err := tx.Exec(ctx, stepQuery, recipeID, i+1, l); err != nil {
			return fmt.Errorf("failed to insert selingan cooking step %d: %w", i+1, err)
		}
	}
	return nil
}

// UpsertChildMenuStatus inserts or updates the menu status of a child for a given date.
func (r *MenuRepository) UpsertChildMenuStatus(ctx context.Context, childID uuid.UUID, menuDate time.Time, status string) error {
	const query = `
		INSERT INTO child_menu_statuses (child_id, menu_date, status)
		VALUES ($1, $2, $3)
		ON CONFLICT (child_id, menu_date)
		DO UPDATE SET status = EXCLUDED.status, updated_at = now()`
	_, err := r.pool.Exec(ctx, query, childID, menuDate.Format("2006-01-02"), status)
	if err != nil {
		return fmt.Errorf("failed to upsert child_menu_statuses: %w", err)
	}
	return nil
}

// ================================== HELPER FUNCTION ===================================
// getDefaultRecipeImage provides a default image based on the recipe name's keywords.
func getDefaultRecipeImage(recipeName string) string {
	nameLower := strings.ToLower(recipeName)
	if strings.Contains(nameLower, "nasi") {
		return "recipes/nasi-gurih.png"
	}
	if strings.Contains(nameLower, "camilan") {
		return "recipes/bola-bola.png"
	}
	if strings.Contains(nameLower, "sup") {
		return "recipes/sup.png"
	}
	return "recipes/tumis.png"
}

// mapMealTime maps the AI response meal time keys to the database ENUM values.
func mapMealTime(aiKey string) string {
	switch aiKey {
	case "pagi", "sarapan":
		return "breakfast"
	case "siang":
		return "lunch"
	case "malam":
		return "dinner"
	case "selingan_1":
		return "morning_snack"
	case "selingan_2":
		return "afternoon_snack"
	default:
		return aiKey
	}
}
