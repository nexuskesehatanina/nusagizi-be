package repository

import (
	"context"
	"fmt"
	"time"

	"nusagizi_be/internal/models"
	"nusagizi_be/internal/models/medical"
	"nusagizi_be/internal/uuidutil"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

type MedicalRepository struct {
	pool *pgxpool.Pool
}

func NewMedicalRepository(pool *pgxpool.Pool) *MedicalRepository {
	return &MedicalRepository{pool: pool}
}

// GetMedicalNotes gets a list of medical notes (active or history) for a mother's children.
func (r *MedicalRepository) GetMedicalNotes(ctx context.Context, motherProfileID uuid.UUID, status string, childName *string, month *int) ([]medical.MedicalNoteResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	args := []any{motherProfileID}
	query := `
		SELECT
			m.id,
			c.full_name AS child_name,
			m.start_date,
			m.end_date,
			m.evaluation_target,
			m.created_at,
			(SELECT COUNT(*) FROM medical_restrictions WHERE medical_note_id = m.id
				AND type = 'prohibition') AS prohibition_count,
			(SELECT COUNT(*) FROM medical_restrictions WHERE medical_note_id = m.id
				AND type = 'spice') AS spice_count,
			(SELECT COUNT(*) FROM medical_restrictions WHERE medical_note_id = m.id
				AND type = 'cooking_method') AS cooking_method_count
		FROM medical_notes m
		JOIN children c ON m.child_id = c.id
		WHERE c.mother_profile_id = $1
	`

	switch status {
	case "active":
		query += ` AND m.end_date >= CURRENT_DATE`
	case "history":
		query += ` AND m.end_date < CURRENT_DATE`
	}

	if childName != nil {
		args = append(args, *childName)
		query += fmt.Sprintf(` AND c.full_name = $%d`, len(args))
	}

	if month != nil {
		args = append(args, *month)
		query += fmt.Sprintf(` AND EXTRACT(MONTH FROM m.start_date) = $%d`, len(args))
	}

	query += ` ORDER BY m.created_at DESC`

	rows, err := r.pool.Query(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var results []medical.MedicalNoteResponse
	for rows.Next() {
		var res medical.MedicalNoteResponse
		var startDate, endDate time.Time
		var prohibitionCount, spiceCount, cookingMethodCount int

		if err := rows.Scan(
			&res.ID, &res.ChildName, &startDate, &endDate, &res.EvaluationTarget,
			&res.CreatedAt, &prohibitionCount, &spiceCount, &cookingMethodCount,
		); err != nil {
			return nil, err
		}

		res.StartDate = startDate.Format(models.DateLayout)
		res.EndDate = endDate.Format(models.DateLayout)
		res.Restrictions = medical.MedicalRestrictionCounts{
			ProhibitionCount:   prohibitionCount,
			SpiceCount:         spiceCount,
			CookingMethodCount: cookingMethodCount,
		}
		results = append(results, res)
	}

	return results, rows.Err()
}

// GetChildIDByNoteID fetches the child_id associated with a medical note.
func (r *MedicalRepository) GetChildIDByNoteID(ctx context.Context, noteID uuid.UUID) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	var childID uuid.UUID
	query := `
		SELECT child_id 
		FROM medical_notes 
		WHERE id = $1`

	err := r.pool.QueryRow(ctx, query, noteID).Scan(&childID)
	if err != nil {
		if err == pgx.ErrNoRows {
			return uuid.Nil, fmt.Errorf("medical note not found")
		}
		return uuid.Nil, err
	}
	return childID, nil
}

// GetMedicalNoteDetail gets full details of a medical note.
func (r *MedicalRepository) GetMedicalNoteDetail(ctx context.Context, noteID uuid.UUID) (*medical.MedicalNoteDetailResponse, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	var detail medical.MedicalNoteDetailResponse
	var startDate, endDate, evaluationDate time.Time

	// Get medical note details
	queryNote := `
		SELECT
			m.id, c.full_name, m.doctor_name, m.str_number,
			m.start_date, m.end_date, m.max_sugar, m.max_sodium, m.max_liquid,
			m.primary_intervention_goal, m.evaluation_date, m.evaluation_target, m.created_at
		FROM medical_notes m
		JOIN children c ON m.child_id = c.id
		WHERE m.id = $1
	`
	err := r.pool.QueryRow(ctx, queryNote, noteID).Scan(
		&detail.ID, &detail.ChildName, &detail.DoctorName, &detail.STRNumber,
		&startDate, &endDate, &detail.MaxSugar, &detail.MaxSodium, &detail.MaxLiquid,
		&detail.PrimaryInterventionGoal, &evaluationDate, &detail.EvaluationTarget, &detail.CreatedAt,
	)
	if err != nil {
		if err == pgx.ErrNoRows {
			return nil, fmt.Errorf("record not found")
		}
		return nil, err
	}
	detail.StartDate = startDate.Format(models.DateLayout)
	detail.EndDate = endDate.Format(models.DateLayout)
	detail.EvaluationDate = evaluationDate.Format(models.DateLayout)

	// Get food textures
	queryTextures := `
		SELECT texture_name
		FROM food_textures
		WHERE medical_note_id = $1`

	rowsTextures, err := r.pool.Query(ctx, queryTextures, noteID)
	if err == nil {
		defer rowsTextures.Close()
		for rowsTextures.Next() {
			var textureName string
			if err := rowsTextures.Scan(&textureName); err == nil {
				detail.Textures = append(detail.Textures, textureName)
			}
		}
	}
	if detail.Textures == nil {
		detail.Textures = []string{}
	}

	// Get medical restrictions (Prohibitions, Spices, and Cooking Methods)
	queryRestrictions := `
		SELECT type, substance_name
		FROM medical_restrictions
		WHERE medical_note_id = $1`

	var prohibitions, spices, cookingMethods []string
	rowsRest, err := r.pool.Query(ctx, queryRestrictions, noteID)
	if err == nil {
		defer rowsRest.Close()
		for rowsRest.Next() {
			var rType, val string
			if err := rowsRest.Scan(&rType, &val); err == nil {
				switch rType {
				case "prohibition":
					prohibitions = append(prohibitions, val)
				case "spice":
					spices = append(spices, val)
				case "cooking_method":
					cookingMethods = append(cookingMethods, val)
				}
			}
		}
	}
	if prohibitions == nil {
		prohibitions = []string{}
	}
	if spices == nil {
		spices = []string{}
	}
	if cookingMethods == nil {
		cookingMethods = []string{}
	}

	detail.Restrictions = medical.MedicalRestrictions{
		Prohibitions:   prohibitions,
		Spices:         spices,
		CookingMethods: cookingMethods,
	}

	// Get priority items (split by type)
	queryPriority := `
		SELECT priority_type, item_name, quantity
		FROM priority_items
		WHERE medical_note_id = $1`

	rowsPriority, err := r.pool.Query(ctx, queryPriority, noteID)
	if err == nil {
		defer rowsPriority.Close()
		for rowsPriority.Next() {
			var pType string
			var item medical.PriorityItem
			if err := rowsPriority.Scan(&pType, &item.ItemName, &item.Quantity); err == nil {
				switch pType {
				case "ingredient":
					detail.PriorityIngredients = append(detail.PriorityIngredients, item)
				case "cooking_method":
					detail.PriorityCookingMethods = append(detail.PriorityCookingMethods, item)
				}
			}
		}
	}
	if detail.PriorityIngredients == nil {
		detail.PriorityIngredients = []medical.PriorityItem{}
	}
	if detail.PriorityCookingMethods == nil {
		detail.PriorityCookingMethods = []medical.PriorityItem{}
	}

	// Get daily nutrition targets
	queryTargets := `
		SELECT nutrient, quantity
		FROM daily_nutrition_targets
		WHERE medical_note_id = $1`

	rowsTgt, err := r.pool.Query(ctx, queryTargets, noteID)
	if err == nil {
		defer rowsTgt.Close()
		for rowsTgt.Next() {
			var tgt medical.DailyNutritionTarget
			if err := rowsTgt.Scan(&tgt.Nutrient, &tgt.Quantity); err == nil {
				detail.DailyNutritionTargets = append(detail.DailyNutritionTargets, tgt)
			}
		}
	}
	if detail.DailyNutritionTargets == nil {
		detail.DailyNutritionTargets = []medical.DailyNutritionTarget{}
	}

	return &detail, nil
}

// CreateMedicalNote creates a medical note with targets and restrictions.
func (r *MedicalRepository) CreateMedicalNote(ctx context.Context, input *medical.CreateMedicalNoteInput) (uuid.UUID, error) {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return uuid.Nil, err
	}
	defer tx.Rollback(ctx)

	// Parse dates
	startDate, err := time.Parse(models.DateLayout, input.StartDate)
	if err != nil {
		return uuid.Nil, err
	}
	endDate, err := time.Parse(models.DateLayout, input.EndDate)
	if err != nil {
		return uuid.Nil, err
	}
	evaluationDate, err := time.Parse(models.DateLayout, input.EvaluationDate)
	if err != nil {
		return uuid.Nil, err
	}

	// Insert medical note
	newID := uuid.New()
	queryInsertNote := `
		INSERT INTO medical_notes (
			id, child_id, doctor_name, str_number, start_date, end_date,
			max_sugar, max_sodium, max_liquid,
			primary_intervention_goal, evaluation_date, evaluation_target
		)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
	`
	_, err = tx.Exec(ctx, queryInsertNote,
		newID, input.ChildID, input.DoctorName, input.STRNumber, startDate, endDate,
		input.MaxSugar, input.MaxSodium, input.MaxLiquid,
		input.PrimaryInterventionGoal, evaluationDate, input.EvaluationTarget,
	)
	if err != nil {
		return uuid.Nil, err
	}

	// Insert food textures (REQUIRED, min 1)
	queryInsertTexture := `
		INSERT INTO food_textures (medical_note_id, texture_name)
		VALUES ($1, $2)
	`
	for _, texture := range input.Textures {
		_, err = tx.Exec(ctx, queryInsertTexture, newID, texture)
		if err != nil {
			return uuid.Nil, err
		}
	}

	// Insert daily nutrition targets (OPTIONAL)
	if len(input.DailyNutritionTargets) > 0 {
		queryInsertTarget := `
			INSERT INTO daily_nutrition_targets (medical_note_id, nutrient, quantity)
			VALUES ($1, $2, $3)
		`
		for _, tgt := range input.DailyNutritionTargets {
			_, err = tx.Exec(ctx, queryInsertTarget, newID, tgt.Nutrient, tgt.Quantity)
			if err != nil {
				return uuid.Nil, err
			}
		}
	}

	// Insert priority items (OPTIONAL)
	queryInsertPriority := `
		INSERT INTO priority_items (medical_note_id, priority_type, item_name, quantity)
		VALUES ($1, $2, $3, $4)
	`

	for _, item := range input.PriorityIngredients {
		_, err = tx.Exec(ctx, queryInsertPriority, newID, "ingredient", item.ItemName, item.Quantity)
		if err != nil {
			return uuid.Nil, err
		}
	}

	for _, item := range input.PriorityCookingMethods {
		_, err = tx.Exec(ctx, queryInsertPriority, newID, "cooking_method", item.ItemName, item.Quantity)
		if err != nil {
			return uuid.Nil, err
		}
	}

	// Insert medical restrictions (OPTIONAL)
	queryInsertRestriction := `
		INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
		VALUES ($1, $2, $3)
	`

	for _, p := range input.Restrictions.Prohibitions {
		_, err = tx.Exec(ctx, queryInsertRestriction, newID, "prohibition", p)
		if err != nil {
			return uuid.Nil, err
		}
	}
	for _, s := range input.Restrictions.Spices {
		_, err = tx.Exec(ctx, queryInsertRestriction, newID, "spice", s)
		if err != nil {
			return uuid.Nil, err
		}
	}
	for _, cm := range input.Restrictions.CookingMethods {
		_, err = tx.Exec(ctx, queryInsertRestriction, newID, "cooking_method", cm)
		if err != nil {
			return uuid.Nil, err
		}
	}

	if err := tx.Commit(ctx); err != nil {
		return uuid.Nil, err
	}

	return newID, nil
}

// UpdateMedicalNote uses replace-all logic for targets and restrictions.
func (r *MedicalRepository) UpdateMedicalNote(ctx context.Context, noteID uuid.UUID, input *medical.UpdateMedicalNoteInput) error {
	ctx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer tx.Rollback(ctx)

	// Parse dates
	var startDate, endDate, evaluationDate *time.Time
	if input.StartDate != nil {
		sd, err := time.Parse(models.DateLayout, *input.StartDate)
		if err != nil {
			return err
		}
		startDate = &sd
	}
	if input.EndDate != nil {
		ed, err := time.Parse(models.DateLayout, *input.EndDate)
		if err != nil {
			return err
		}
		endDate = &ed
	}
	if input.EvaluationDate != nil {
		evd, err := time.Parse(models.DateLayout, *input.EvaluationDate)
		if err != nil {
			return err
		}
		evaluationDate = &evd
	}

	// Update medical note
	queryUpdate := `
		UPDATE medical_notes
		SET
			doctor_name = COALESCE($1, doctor_name),
			str_number = COALESCE($2, str_number),
			start_date = COALESCE($3, start_date),
			end_date = COALESCE($4, end_date),
			max_sugar = COALESCE($5, max_sugar),
			max_sodium = COALESCE($6, max_sodium),
			max_liquid = COALESCE($7, max_liquid),
			primary_intervention_goal = COALESCE($8, primary_intervention_goal),
			evaluation_date = COALESCE($9, evaluation_date),
			evaluation_target = COALESCE($10, evaluation_target)
		WHERE id = $11
	`
	res, err := tx.Exec(ctx, queryUpdate,
		input.DoctorName, input.STRNumber, startDate, endDate,
		input.MaxSugar, input.MaxSodium, input.MaxLiquid,
		input.PrimaryInterventionGoal, evaluationDate, input.EvaluationTarget,
		noteID,
	)
	if err != nil {
		return err
	}
	if res.RowsAffected() == 0 {
		return fmt.Errorf("record not found")
	}

	// Update food textures (replace all if provided)
	if input.Textures != nil {
		queryDeleteTextures := `
			DELETE FROM food_textures
			WHERE medical_note_id = $1`

		_, err = tx.Exec(ctx, queryDeleteTextures, noteID)
		if err != nil {
			return err
		}

		queryInsertTexture := `
			INSERT INTO food_textures (medical_note_id, texture_name)
			VALUES ($1, $2)`

		for _, texture := range *input.Textures {
			_, err = tx.Exec(ctx, queryInsertTexture, noteID, texture)
			if err != nil {
				return err
			}
		}
	}

	// Update daily nutrition targets (replace all if provided)
	if input.DailyNutritionTargets != nil {
		queryDeleteTgt := `
			DELETE FROM daily_nutrition_targets
			WHERE medical_note_id = $1`

		_, err = tx.Exec(ctx, queryDeleteTgt, noteID)
		if err != nil {
			return err
		}

		queryInsertTgt := `
			INSERT INTO daily_nutrition_targets (medical_note_id, nutrient, quantity)
			VALUES ($1, $2, $3)`

		for _, tgt := range *input.DailyNutritionTargets {
			_, err = tx.Exec(ctx, queryInsertTgt, noteID, tgt.Nutrient, tgt.Quantity)
			if err != nil {
				return err
			}
		}
	}

	// Update priority ingredients (replace all if provided)
	if input.PriorityIngredients != nil {
		queryDeletePriorityIng := `
			DELETE FROM priority_items
			WHERE medical_note_id = $1 AND priority_type = 'ingredient'`

		_, err = tx.Exec(ctx, queryDeletePriorityIng, noteID)
		if err != nil {
			return err
		}

		// Only insert if array is not empty
		if len(*input.PriorityIngredients) > 0 {
			queryInsertPriority := `
				INSERT INTO priority_items (medical_note_id, priority_type, item_name, quantity)
				VALUES ($1, $2, $3, $4)`

			for _, item := range *input.PriorityIngredients {
				_, err = tx.Exec(ctx, queryInsertPriority, noteID, "ingredient", item.ItemName, item.Quantity)
				if err != nil {
					return err
				}
			}
		}
	}

	// Update priority cooking methods (replace all if provided)
	if input.PriorityCookingMethods != nil {
		queryDeletePriorityCook := `
			DELETE FROM priority_items
			WHERE medical_note_id = $1 AND priority_type = 'cooking_method'`

		_, err = tx.Exec(ctx, queryDeletePriorityCook, noteID)
		if err != nil {
			return err
		}

		// Only insert if array is not empty
		if len(*input.PriorityCookingMethods) > 0 {
			queryInsertPriority := `
				INSERT INTO priority_items (medical_note_id, priority_type, item_name, quantity)
				VALUES ($1, $2, $3, $4)`

			for _, item := range *input.PriorityCookingMethods {
				_, err = tx.Exec(ctx, queryInsertPriority, noteID, "cooking_method", item.ItemName, item.Quantity)
				if err != nil {
					return err
				}
			}
		}
	}

	// Update prohibitions (replace all if provided)
	if input.Restrictions != nil {
		queryDeleteProh := `
			DELETE FROM medical_restrictions
			WHERE medical_note_id = $1 AND type = 'prohibition'`

		_, err = tx.Exec(ctx, queryDeleteProh, noteID)
		if err != nil {
			return err
		}

		if len(input.Restrictions.Prohibitions) > 0 {
			queryInsertRest := `
				INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
				VALUES ($1, $2, $3)`

			for _, p := range input.Restrictions.Prohibitions {
				_, err = tx.Exec(ctx, queryInsertRest, noteID, "prohibition", p)
				if err != nil {
					return err
				}
			}
		}
	}

	// Update spices (replace all if provided)
	if input.Restrictions != nil {
		queryDeleteSpice := `
			DELETE FROM medical_restrictions
			WHERE medical_note_id = $1 AND type = 'spice'`

		_, err = tx.Exec(ctx, queryDeleteSpice, noteID)
		if err != nil {
			return err
		}

		if len(input.Restrictions.Spices) > 0 {
			queryInsertRest := `
				INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
				VALUES ($1, $2, $3)`

			for _, s := range input.Restrictions.Spices {
				_, err = tx.Exec(ctx, queryInsertRest, noteID, "spice", s)
				if err != nil {
					return err
				}
			}
		}
	}

	// Update cooking methods (replace all if provided)
	if input.Restrictions != nil {
		queryDeleteCook := `
			DELETE FROM medical_restrictions
			WHERE medical_note_id = $1 AND type = 'cooking_method'`

		_, err = tx.Exec(ctx, queryDeleteCook, noteID)
		if err != nil {
			return err
		}

		if len(input.Restrictions.CookingMethods) > 0 {
			queryInsertRest := `
				INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
				VALUES ($1, $2, $3)`

			for _, cm := range input.Restrictions.CookingMethods {
				_, err = tx.Exec(ctx, queryInsertRest, noteID, "cooking_method", cm)
				if err != nil {
					return err
				}
			}
		}
	}

	return tx.Commit(ctx)
}

// DeleteMedicalNote hard deletes a note.
func (r *MedicalRepository) DeleteMedicalNote(ctx context.Context, noteID uuid.UUID) error {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	queryDelete := `
		DELETE FROM medical_notes 
		WHERE id = $1`

	res, err := r.pool.Exec(ctx, queryDelete, noteID)
	if err != nil {
		return err
	}
	if res.RowsAffected() == 0 {
		return fmt.Errorf("record not found")
	}
	return nil
}

// FetchActiveMedicalNotesByChildIDs returns the latest active medical note detail for each given child ID.
func (r *MedicalRepository) FetchActiveMedicalNotesByChildIDs(ctx context.Context, childIDs []uuid.UUID) (map[uuid.UUID]*medical.MedicalNoteDetailResponse, error) {
	result := make(map[uuid.UUID]*medical.MedicalNoteDetailResponse)
	if len(childIDs) == 0 {
		return result, nil
	}

	const query = `
		SELECT DISTINCT ON (child_id)
			child_id,
			id
		FROM medical_notes
		WHERE child_id = ANY($1::uuid[])
			AND end_date >= CURRENT_DATE
		ORDER BY child_id, created_at DESC, id DESC`

	rows, err := r.pool.Query(ctx, query, uuidutil.ToStrings(childIDs))
	if err != nil {
		return nil, fmt.Errorf("failed to query active medical notes: %w", err)
	}
	defer rows.Close()

	var pairs []struct {
		childID uuid.UUID
		noteID  uuid.UUID
	}
	for rows.Next() {
		var p struct {
			childID uuid.UUID
			noteID  uuid.UUID
		}
		if err := rows.Scan(&p.childID, &p.noteID); err != nil {
			return nil, fmt.Errorf("failed to scan active medical note: %w", err)
		}
		pairs = append(pairs, p)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}

	for _, p := range pairs {
		detail, err := r.GetMedicalNoteDetail(ctx, p.noteID)
		if err != nil {
			return nil, fmt.Errorf("failed to get medical note detail for note %s: %w", p.noteID, err)
		}
		result[p.childID] = detail
	}

	return result, nil
}
