package services

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"nusagizi_be/internal/config"
	child_nutri "nusagizi_be/internal/models/child_nutrition"
	"nusagizi_be/internal/models/menu"
	"nusagizi_be/internal/repository"
	"nusagizi_be/internal/utils"

	"github.com/google/uuid"
)

type ChildNutritionService struct {
	repo          *repository.ChildNutritionRepository
	childRepo     *repository.ChildRepository
	motherRepo    *repository.MotherProfileRepository
	caregiverRepo *repository.CaregiverRepository
	medicalRepo   *repository.MedicalRepository
	cfg           *config.Config
	httpClient    *http.Client
	r2PublicURL   string
}

func NewChildNutritionService(
	cfg *config.Config,
	repo *repository.ChildNutritionRepository,
	childRepo *repository.ChildRepository,
	motherRepo *repository.MotherProfileRepository,
	caregiverRepo *repository.CaregiverRepository,
	medicalRepo *repository.MedicalRepository,
	r2PublicURL string,
) *ChildNutritionService {
	return &ChildNutritionService{
		cfg:           cfg,
		repo:          repo,
		childRepo:     childRepo,
		motherRepo:    motherRepo,
		caregiverRepo: caregiverRepo,
		medicalRepo:   medicalRepo,
		httpClient:    &http.Client{Timeout: 60 * time.Second},
		r2PublicURL:   r2PublicURL,
	}
}

// GetTodayNutritionReport (Endpoint: 29)
func (s *ChildNutritionService) GetTodayNutritionReport(ctx context.Context, userID string, childID uuid.UUID, reportDate time.Time) (*child_nutri.TodayNutritionReportResponse, error) {
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return nil, err
	}

	birthDate, err := s.childRepo.GetBirthDate(ctx, childID)
	if err != nil {
		return nil, err
	}
	ageMonths := utils.CalculateAgeInMonths(birthDate, reportDate)

	resp, err := s.repo.GetTodayNutritionReport(ctx, childID, reportDate)
	if err != nil {
		if !errors.Is(err, repository.ErrNotFound) {
			return nil, err
		}
		if ageMonths < 6 || ageMonths > 60 {
			message := "Menu hanya tersedia untuk anak berusia 6 sampai 60 bulan."
			return &child_nutri.TodayNutritionReportResponse{
				ReportDate:    reportDate.Format("2006-01-02"),
				AgeMonths:     ageMonths,
				MenuStatus:    "outside_menu_age_range",
				Message:       &message,
				CanRegenerate: false,
				ShoppingList:  []child_nutri.ShoppingListItem{},
			}, nil
		}
		return nil, err
	}

	resp.AgeMonths = ageMonths
	if resp.MenuStatus != "" && resp.MenuStatus != "menu_created" {
		resp.CanRegenerate = false
		return resp, nil
	}

	if resp.ID != nil {
		isReused, _ := s.repo.IsReportReused(ctx, *resp.ID)
		resp.CanRegenerate = !isReused
	}

	status := DetermineNutritionStatus(resp.Calories, resp.TargetCalories, resp.Protein, resp.TargetProtein, resp.Fat, resp.TargetFat, resp.Carbohydrate, resp.TargetCarbohydrate)
	resp.Status = &status

	if resp.Menu != nil {
		for i := range resp.Menu.Recipes {
			resp.Menu.Recipes[i].ImageURL = utils.ResolvePublicPhotoURL(s.r2PublicURL, resp.Menu.Recipes[i].ImageURL)
		}
	}
	return resp, nil
}

// GetReportMenuByID (Endpoint: 40)
func (s *ChildNutritionService) GetReportMenuByID(ctx context.Context, userID string, childID uuid.UUID, reportID uuid.UUID) (*child_nutri.MenuResponse, error) {
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return nil, err
	}
	resp, err := s.repo.GetReportMenuByID(ctx, childID, reportID)
	if err != nil {
		return nil, err
	}
	canSkipDay, err := s.repo.CanSkipDay(ctx, childID, resp.ReportDate)
	if err != nil {
		return nil, err
	}
	resp.CanSkipDay = &canSkipDay
	for i := range resp.Recipes {
		resp.Recipes[i].ImageURL = utils.ResolvePublicPhotoURL(s.r2PublicURL, resp.Recipes[i].ImageURL)
	}
	return resp, nil
}

// UpdateRecipeCompleteStatus (Endpoint: 31)
func (s *ChildNutritionService) UpdateRecipeCompleteStatus(ctx context.Context, userID string, recipeID uuid.UUID, portionsConsumed float64, reportDate time.Time) (uuid.UUID, error) {
	childID, err := s.repo.GetChildIDByRecipeID(ctx, recipeID)
	if err != nil {
		return uuid.Nil, err
	}
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return uuid.Nil, err
	}

	todayReport, err := s.repo.GetReportByChildAndDate(ctx, childID, reportDate)
	if err != nil {
		return uuid.Nil, fmt.Errorf("failed to get nutrition report for the specified date: %w", err)
	}
	if todayReport.ID == nil {
		return uuid.Nil, fmt.Errorf("no nutrition report available for date %s", reportDate.Format("2006-01-02"))
	}

	if err := s.repo.UpdateRecipeCompleteStatus(ctx, recipeID, *todayReport.ID, portionsConsumed); err != nil {
		return uuid.Nil, err
	}

	return childID, nil
}

// UpdateRecipeBookmarkStatus (Endpoint: 32)
func (s *ChildNutritionService) UpdateRecipeBookmarkStatus(ctx context.Context, userID string, recipeID uuid.UUID, isBookmarked bool) error {
	childID, err := s.repo.GetChildIDByRecipeID(ctx, recipeID)
	if err != nil {
		return err
	}
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return err
	}
	return s.repo.UpdateRecipeBookmarkStatus(ctx, recipeID, isBookmarked)
}

// GetRecipeDetail (Endpoint: 33)
func (s *ChildNutritionService) GetRecipeDetail(ctx context.Context, userID string, recipeID uuid.UUID) (*child_nutri.RecipeDetailResponse, error) {
	childID, err := s.repo.GetChildIDByRecipeID(ctx, recipeID)
	if err != nil {
		return nil, err
	}
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return nil, err
	}
	resp, err := s.repo.GetRecipeDetail(ctx, recipeID)
	if err != nil {
		return nil, err
	}

	resp.ImageURL = utils.ResolvePublicPhotoURL(s.r2PublicURL, resp.ImageURL)
	for i := range resp.MainIngredients {
		resp.MainIngredients[i].Ingredient.ImageURL = utils.ResolvePublicPhotoURL(s.r2PublicURL, resp.MainIngredients[i].Ingredient.ImageURL)
	}
	for i := range resp.CookingSteps {
		if resolved := utils.ResolvePublicPhotoURL(s.r2PublicURL, &resp.CookingSteps[i].ImageURL); resolved != nil {
			resp.CookingSteps[i].ImageURL = *resolved
		}
	}
	return resp, nil
}

// SwapMainIngredientPriority applies report-scoped ingredient choices and recalculates their cooking guides.
func (s *ChildNutritionService) SwapMainIngredientPriority(ctx context.Context, userID string, request child_nutri.SwapPriorityRequest) error {
	childID, err := s.repo.GetChildIDByReportID(ctx, request.ReportID)
	if err != nil {
		return err
	}
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return err
	}

	guides, err := s.recalculateGuidesForSelections(ctx, childID, request.ReportID, request.Selections)
	if err != nil {
		return err
	}
	return s.repo.SwapMainIngredientPriority(ctx, request, childID, guides)
}

// GetBookmarkedRecipes (Endpoint: 35)
func (s *ChildNutritionService) GetBookmarkedRecipes(ctx context.Context, userID string, childID uuid.UUID) ([]child_nutri.RecipeResponse, error) {
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return nil, err
	}
	resp, err := s.repo.GetBookmarkedRecipes(ctx, childID)
	if err != nil {
		return nil, err
	}
	for i := range resp {
		resp[i].ImageURL = utils.ResolvePublicPhotoURL(s.r2PublicURL, resp[i].ImageURL)
	}
	return resp, nil
}

// GetNutritionReportsByMonth (Endpoint: 36)
func (s *ChildNutritionService) GetNutritionReportsByMonth(ctx context.Context, userID string, childID uuid.UUID, month int, year int) ([]child_nutri.NutritionReportSummaryResponse, error) {
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return nil, err
	}
	if month < 1 || month > 12 {
		return nil, fmt.Errorf("invalid month")
	}
	if year < 2000 {
		return nil, fmt.Errorf("invalid year")
	}
	loc, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		loc = time.FixedZone("WIB", 7*3600)
	}
	todayDateStr := time.Now().In(loc).Format("2006-01-02")

	results, err := s.repo.GetNutritionReportsByMonth(ctx, childID, month, year, todayDateStr)
	if err != nil {
		return nil, err
	}
	for i := range results {
		res := &results[i]
		res.Status = DetermineNutritionStatus(res.Calories, res.TargetCalories, res.Protein, res.TargetProtein, res.Fat, res.TargetFat, res.Carbohydrate, res.TargetCarbohydrate)
	}
	return results, nil
}

// GetDailyShopIngredients (Endpoint: 37)
func (s *ChildNutritionService) GetDailyShopIngredients(ctx context.Context, userID string, targetDate time.Time) ([]child_nutri.DailyShopReport, error) {
	// Try mother profile first
	if motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID); err == nil {
		return s.repo.GetDailyShopByMother(ctx, motherProfileID, targetDate)
	}

	// If not mother, try caregiver profile
	if caregiverProfileID, err := s.caregiverRepo.GetByUserID(ctx, userID); err == nil {
		return s.repo.GetDailyShopByCaregiver(ctx, caregiverProfileID, targetDate)
	}

	// If neither, return error
	return nil, fmt.Errorf("%w: user has no access (must be mother or caregiver)", repository.ErrForbidden)
}

// GetTodayMenuShopping (Endpoint: 38)
func (s *ChildNutritionService) GetTodayMenuShopping(ctx context.Context, userID string, childID uuid.UUID, targetDate time.Time) (*child_nutri.MenuShoppingResponse, error) {
	if err := checkChildAccess(ctx, userID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return nil, err
	}

	birthDate, err := s.childRepo.GetBirthDate(ctx, childID)
	if err != nil {
		return nil, err
	}
	ageMonths := utils.CalculateAgeInMonths(birthDate, targetDate)

	resp, err := s.repo.GetTodayMenuShopping(ctx, childID, targetDate)
	if err != nil {
		return nil, err
	}
	resp.AgeMonths = ageMonths

	if resp.MenuStatus == nil && (ageMonths < 6 || ageMonths > 60) {
		status := "outside_menu_age_range"
		message := "Menu hanya tersedia untuk anak berusia 6 sampai 60 bulan."
		resp.MenuStatus = &status
		resp.Message = &message
	}

	return resp, nil
}

// ReuseRecipe (Endpoint: 30)
func (s *ChildNutritionService) ReuseRecipe(ctx context.Context, requesterID string, childID uuid.UUID, sourceRecipeID uuid.UUID, targetDate time.Time) error {
	if err := checkChildAccess(ctx, requesterID, childID, s.motherRepo, s.caregiverRepo, s.childRepo); err != nil {
		return err
	}

	// Get target CNR
	targetCNR, err := s.repo.GetReportByChildAndDate(ctx, childID, targetDate)
	if err != nil {
		return fmt.Errorf("failed to get target nutrition report: %w", err)
	}
	if targetCNR == nil {
		return errors.New("nutrition report not found for the specified date")
	}

	// Ensure the source recipe actually belongs to the target child
	sourceChildID, err := s.repo.GetChildIDByRecipeID(ctx, sourceRecipeID)
	if err != nil {
		return fmt.Errorf("failed to verify source recipe: %w", err)
	}
	if sourceChildID != childID {
		return errors.New("invalid source recipe: recipe does not belong to this child")
	}

	// Get source recipe meal_time
	targetMealTime, err := s.repo.GetRecipeMealTime(ctx, sourceRecipeID)
	if err != nil {
		return fmt.Errorf("failed to get source recipe meal time: %w", err)
	}

	if targetCNR.ID == nil {
		return errors.New("nutrition report not found for the specified date")
	}

	// Execute Repo Tx
	return s.repo.ReuseRecipeTx(ctx, *targetCNR.ID, sourceRecipeID, childID, targetDate, targetMealTime)
}

// recalculateGuidesForSelections builds trusted AI batch inputs from report-scoped database data.
func (s *ChildNutritionService) recalculateGuidesForSelections(ctx context.Context, childID, reportID uuid.UUID, selections []child_nutri.SwapPrioritySelection) (map[uuid.UUID]menu.FoodEnginePanduanMasak, error) {
	if len(selections) == 0 {
		return nil, fmt.Errorf("invalid selection: empty selections")
	}

	child, doctorNote, err := s.resolveChildAIProfile(ctx, childID)
	if err != nil {
		return nil, err
	}

	guides := make(map[uuid.UUID]menu.FoodEnginePanduanMasak, len(selections))
	items := make([]menu.RecalculateRecipeItem, 0, 5)
	requestToRecipe := make(map[string]uuid.UUID, 5)

	flush := func() error {
		if len(items) == 0 {
			return nil
		}
		results, err := s.callRecalculateRecipesAIEndpoint(ctx, items)
		if err != nil {
			return err
		}
		resultByID := make(map[string]menu.RecalculateRecipeItemResult, len(results))
		for _, result := range results {
			if _, exists := requestToRecipe[result.RequestID]; !exists {
				return fmt.Errorf("ai engine returned unknown request_id")
			}
			if _, exists := resultByID[result.RequestID]; exists {
				return fmt.Errorf("ai engine returned duplicate request_id")
			}
			if (result.PanduanMasak == nil) == (strings.TrimSpace(result.Error) == "") {
				return fmt.Errorf("ai engine returned invalid item result")
			}
			resultByID[result.RequestID] = result
		}
		if len(resultByID) != len(requestToRecipe) {
			return fmt.Errorf("ai engine omitted batch result")
		}
		for id, recipeID := range requestToRecipe {
			result := resultByID[id]
			if result.Error != "" {
				return fmt.Errorf("ai engine domain error for request %s", id)
			}
			guide := result.PanduanMasak
			if guide == nil || strings.TrimSpace(guide.Tekstur) == "" || strings.TrimSpace(guide.ResepNama) == "" || strings.TrimSpace(guide.WaktuMasak) == "" {
				return errors.New("ai engine invalid guide: required guide fields are empty")
			}
			if len(guide.Langkah) == 0 {
				return errors.New("ai engine invalid guide: guide has no cooking steps")
			}
			for _, step := range guide.Langkah {
				if strings.TrimSpace(step) == "" {
					return errors.New("ai engine invalid guide: guide contains empty cooking step")
				}
			}
			for _, spice := range guide.Bumbu {
				if strings.TrimSpace(spice.Nama) == "" || strings.TrimSpace(spice.Satuan) == "" {
					return errors.New("ai engine invalid guide: guide contains invalid spice")
				}
			}
			guides[recipeID] = *guide
		}
		items = items[:0]
		clear(requestToRecipe)
		return nil
	}

	for _, selection := range selections {
		target, err := s.repo.GetRecipeRecalculationTarget(ctx, reportID, selection.RecipeID, selection.Slot, selection.Priority)
		if err != nil {
			return nil, err
		}
		if target.ChildID != childID {
			return nil, fmt.Errorf("%w: report child mismatch", repository.ErrForbidden)
		}
		if target.PortionsConsumed > 0 {
			return nil, fmt.Errorf("%w: recipe already consumed", repository.ErrConflict)
		}
		requestID := uuid.NewString()
		item, err := s.repo.BuildRecipeRecalculationItem(ctx, reportID, selection, target, requestID)
		if err != nil {
			return nil, err
		}
		item.Anak = *child
		item.CatatanDokter = doctorNote
		items = append(items, item)
		requestToRecipe[requestID] = selection.RecipeID
		if len(items) == 5 {
			if err := flush(); err != nil {
				return nil, err
			}
		}
	}
	if err := flush(); err != nil {
		return nil, err
	}
	return guides, nil
}

// resolveChildAIProfile fetches the AI engine child profile and active doctor note for a single child for the AI Payload.
func (s *ChildNutritionService) resolveChildAIProfile(ctx context.Context, childID uuid.UUID) (*menu.FoodEnginePayloadChild, *menu.FoodEngineCatatanDokterInput, error) {
	motherProfileID, err := s.childRepo.GetMotherProfileID(ctx, childID)
	if err != nil {
		return nil, nil, fmt.Errorf("ai engine child profile lookup: %w", err)
	}
	children, err := s.getChildrenDataForMenu(ctx, motherProfileID)
	if err != nil {
		return nil, nil, fmt.Errorf("ai engine child profile: %w", err)
	}
	var child *menu.FoodEnginePayloadChild
	for i := range children {
		if children[i].ID == childID.String() {
			child = &children[i]
			break
		}
	}
	if child == nil {
		return nil, nil, fmt.Errorf("ai engine child profile not found")
	}
	activeNotes, err := s.medicalRepo.FetchActiveMedicalNotesByChildIDs(ctx, []uuid.UUID{childID})
	if err != nil {
		return nil, nil, fmt.Errorf("ai engine medical notes: %w", err)
	}
	var doctorNote *menu.FoodEngineCatatanDokterInput
	if note := activeNotes[childID]; note != nil {
		v := utils.MapMedicalDetailToAIInput(note)
		doctorNote = &v
	}
	return child, doctorNote, nil
}

func (s *ChildNutritionService) callRecalculateRecipesAIEndpoint(ctx context.Context, items []menu.RecalculateRecipeItem) ([]menu.RecalculateRecipeItemResult, error) {
	payload, err := json.Marshal(menu.RecalculateRecipesRequest{Resep: items})
	if err != nil {
		return nil, fmt.Errorf("ai engine: marshal request: %w", err)
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.cfg.AIServiceBaseURL+"/api/v1/menu/recalculate-recipe", bytes.NewReader(payload))
	if err != nil {
		return nil, fmt.Errorf("ai engine: create request: %w", err)
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	req.Header.Set("X-Request-ID", uuid.NewString())
	resp, err := s.httpClient.Do(req)
	if err != nil {
		return nil, fmt.Errorf("ai engine unavailable: %w", err)
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, fmt.Errorf("ai engine invalid response: %w", err)
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return nil, fmt.Errorf("ai engine upstream status %d", resp.StatusCode)
	}
	var decoded menu.RecalculateRecipesResponse
	if err := json.Unmarshal(body, &decoded); err != nil {
		return nil, fmt.Errorf("ai engine malformed response: %w", err)
	}
	return decoded.Hasil, nil
}

// getChildrenDataForMenu constructs pure physical child profiles for the AI payload.
func (s *ChildNutritionService) getChildrenDataForMenu(ctx context.Context, motherProfileID uuid.UUID) ([]menu.FoodEnginePayloadChild, error) {
	children, err := s.childRepo.FetchChildren(ctx, motherProfileID)
	if err != nil {
		return nil, err
	}
	if len(children) == 0 {
		return nil, nil
	}

	childIDs := make([]uuid.UUID, len(children))
	for i, c := range children {
		childIDs[i] = c.ID
	}

	allergiesByChild, err := s.childRepo.FetchAllergies(ctx, childIDs)
	if err != nil {
		return nil, err
	}

	growthByChild, err := s.childRepo.FetchGrowthHistory(ctx, childIDs)
	if err != nil {
		return nil, err
	}

	payload := make([]menu.FoodEnginePayloadChild, 0, len(children))
	for _, c := range children {
		usiaBulan := utils.CalculateAgeInMonths(c.BirthDate, time.Now())

		sex := strings.ToLower(c.Sex)
		if sex == "male" || sex == "boy" || sex == "boys" || sex == "l" {
			sex = "boys"
		} else {
			sex = "girls"
		}

		childPayload := menu.FoodEnginePayloadChild{
			ID:              c.ID.String(),
			Sex:             sex,
			UsiaBulan:       usiaBulan,
			PreferensiHarga: "seimbang",
			Alergi:          allergiesByChild[c.ID],
			RiwayatBerat:    [][]any{},
			Kondisi:         []menu.FoodEnginePayloadKondisi{},
		}

		if childPayload.Alergi == nil {
			childPayload.Alergi = []string{}
		}

		if growth, ok := growthByChild[c.ID]; ok && len(growth) > 0 {
			latest := growth[0]
			childPayload.BeratKg = latest.WeightKg
			childPayload.PanjangCm = latest.HeightCm
			childPayload.LingkarKepalaCm = latest.HeadCircCm

			history := make([][]any, len(growth))
			for i, g := range growth {
				history[i] = []any{utils.CalculateAgeInMonths(c.BirthDate, g.MeasurementDate), g.WeightKg}
			}
			childPayload.RiwayatBerat = history
		}

		payload = append(payload, childPayload)
	}

	return payload, nil
}

// SkipMenuToday deletes all menu records for target_date and shifts future menus backward by 1 day for all children of the mother
func (s *ChildNutritionService) SkipMenuToday(ctx context.Context, userID string, targetDate time.Time) (int, error) {
	// Get mother profile ID
	motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID)
	if err != nil {
		return 0, err
	}

	// Get all active children
	children, err := s.childRepo.FetchChildren(ctx, motherProfileID)
	if err != nil {
		return 0, err
	}

	if len(children) == 0 {
		return 0, repository.ErrNotFound
	}

	// Extract child IDs
	childIDs := make([]string, len(children))
	for i, child := range children {
		childIDs[i] = child.ID.String()
	}

	// Execute skip operation in transaction
	if err := s.repo.SkipMenuAndShift(ctx, childIDs, targetDate); err != nil {
		return 0, fmt.Errorf("failed to skip menu: %w", err)
	}

	return len(children), nil
}

// ================================== HELPER FUNCTION ===================================
// DetermineNutritionStatus evaluates macro targets and returns a descriptive status.
// (4 macros >= 90% target = Normal, 3 = Kurang Optimal, 2 = Berisiko, <=1 = Sangat Buruk)
func DetermineNutritionStatus(calories, targetCalories, protein, targetProtein, fat, targetFat, carbohydrate, targetCarbohydrate float64) string {
	count := 0
	if targetCalories > 0 && calories >= 0.9*targetCalories {
		count++
	}
	if targetProtein > 0 && protein >= 0.9*targetProtein {
		count++
	}
	if targetFat > 0 && fat >= 0.9*targetFat {
		count++
	}
	if targetCarbohydrate > 0 && carbohydrate >= 0.9*targetCarbohydrate {
		count++
	}

	switch count {
	case 4:
		return "Normal"
	case 3:
		return "Kurang Optimal"
	case 2:
		return "Berisiko"
	default:
		return "Sangat Buruk"
	}
}
