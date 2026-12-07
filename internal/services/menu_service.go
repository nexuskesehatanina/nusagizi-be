package services

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"nusagizi_be/internal/config"
	"nusagizi_be/internal/models"
	"nusagizi_be/internal/models/medical"
	"nusagizi_be/internal/models/menu"
	"nusagizi_be/internal/repository"
	"nusagizi_be/internal/utils"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

type MenuService struct {
	cfg            *config.Config
	menuRepo       *repository.MenuRepository
	motherRepo     *repository.MotherProfileRepository
	childRepo      *repository.ChildRepository
	childNutriRepo *repository.ChildNutritionRepository
	medicalRepo    *repository.MedicalRepository
	notifSvc       *NotificationService
	httpClient     *http.Client
}

func NewMenuService(
	cfg *config.Config,
	menuRepo *repository.MenuRepository,
	motherRepo *repository.MotherProfileRepository,
	childRepo *repository.ChildRepository,
	childNutriRepo *repository.ChildNutritionRepository,
	medicalRepo *repository.MedicalRepository,
	notifSvc *NotificationService,
) *MenuService {
	return &MenuService{
		cfg:            cfg,
		menuRepo:       menuRepo,
		motherRepo:     motherRepo,
		childRepo:      childRepo,
		childNutriRepo: childNutriRepo,
		medicalRepo:    medicalRepo,
		notifSvc:       notifSvc,
		httpClient:     &http.Client{Timeout: 60 * time.Second},
	}
}

// GenerateFromChild (POST /menu/generate/from-child & POST /children) generates and saves weekly menu for all children of a mother
// Set notify=false for silent generation (no notifications, used during child profile creation).
func (s *MenuService) GenerateFromChild(ctx context.Context, userID string, startDate time.Time, notify bool) (*menu.GenerateMenuResult, error) {
	generationID := uuid.New().String()
	slog.InfoContext(ctx, "menu generation started", "generation_id", generationID, "user_id", userID, "start_date", startDate.Format("2006-01-02"), "notify", notify)

	motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, fmt.Errorf("mother profile not found: %w", err)
		}
		return nil, fmt.Errorf("failed to get mother profile: %w", err)
	}

	children, childInfoMap, err := s.getChildrenDataForMenu(ctx, motherProfileID)
	if err != nil {
		return nil, fmt.Errorf("failed to build children data: %w", err)
	}
	children = filterEligibleMenuChildren(children)
	if len(children) == 0 {
		return nil, errors.New("no eligible children found for menu generation; AI engine supports ages 6-60 months")
	}

	childIDs := make([]uuid.UUID, 0, len(children))
	for _, c := range children {
		if id, err := uuid.Parse(c.ID); err == nil {
			childIDs = append(childIDs, id)
		}
	}

	activeNotes, err := s.medicalRepo.FetchActiveMedicalNotesByChildIDs(ctx, childIDs)
	if err != nil {
		slog.WarnContext(ctx, "failed to fetch active medical notes, continuing without them", "error", err)
	}

	payloadBytes, err := s.buildEnvelopePayload(children, startDate, activeNotes)
	if err != nil {
		return nil, fmt.Errorf("failed to build envelope payload: %w", err)
	}

	const maxLoggedPayloadBytes = 12000
	loggedPayload := string(payloadBytes)
	if len(loggedPayload) > maxLoggedPayloadBytes {
		loggedPayload = loggedPayload[:maxLoggedPayloadBytes] + "...[truncated]"
	}
	slog.InfoContext(ctx, "sending menu generation payload to AI engine",
		"generation_id", generationID,
		"user_id", userID,
		"payload", loggedPayload,
	)

	aiResponse, err := s.callGenerateMenuAIEndpoint(ctx, payloadBytes)
	if err != nil {
		slog.ErrorContext(ctx, "menu generation AI request failed", "generation_id", generationID, "user_id", userID, "error", err)
		return nil, err
	}

	// Skenario All-Blocked (tidak ada hari[])
	if len(aiResponse.Hari) == 0 {
		if aiResponse.Catatan == nil || (len(aiResponse.Catatan.AnakPerluCatatanDokter) == 0 && len(aiResponse.Catatan.AnakDirujuk) == 0) {
			err := errors.New("ai engine returned no menu data")
			responseBody := aiResponse.RawBody
			const maxLoggedResponseBytes = 4000
			if len(responseBody) > maxLoggedResponseBytes {
				responseBody = responseBody[:maxLoggedResponseBytes] + "...[truncated]"
			}
			slog.ErrorContext(ctx, "menu generation received empty AI response without blockers",
				"generation_id", generationID,
				"user_id", userID,
				"http_status", aiResponse.HTTPStatus,
				"response_body", responseBody,
			)
			return nil, err
		}

		slog.InfoContext(ctx, "menu generation all children blocked", "generation_id", generationID, "user_id", userID)
		totalDays := aiResponse.Meta.TotalHari
		if totalDays <= 0 {
			totalDays = 7
		}

		childStatuses := make(map[uuid.UUID]string)
		var blockedDetails []menu.GenerateMenuBlockedChild
		var needDoctorChildNames []string
		var referUrgentChildNames []string

		nameToChild := make(map[string]models.ChildInfo)
		for _, info := range childInfoMap {
			nameToChild[strings.ToLower(strings.TrimSpace(info.Nama))] = info
		}

		// Process catatan dokter blocker
		for _, rawID := range aiResponse.Catatan.AnakPerluCatatanDokter {
			var childID uuid.UUID
			var childName string
			if parsed, err := uuid.Parse(rawID); err == nil {
				childID = parsed
				if info, ok := childInfoMap[parsed]; ok {
					childName = info.Nama
				}
			} else {
				if info, ok := nameToChild[strings.ToLower(strings.TrimSpace(rawID))]; ok {
					childID = info.ID
					childName = info.Nama
				}
			}
			if childID != uuid.Nil {
				childStatuses[childID] = "need_catatan_dokter"
				if childName == "" {
					childName = rawID
				}
				needDoctorChildNames = append(needDoctorChildNames, childName)
				blockedDetails = append(blockedDetails, menu.GenerateMenuBlockedChild{
					ChildID:   childID.String(),
					ChildName: childName,
					Status:    "need_catatan_dokter",
					Message:   "Menu belum dibuat karena anak memerlukan catatan dokter.",
				})
			}
		}

		// Process rujukan darurat blocker
		for _, dirujuk := range aiResponse.Catatan.AnakDirujuk {
			var childID uuid.UUID
			var childName string
			if parsed, err := uuid.Parse(dirujuk.ID); err == nil {
				childID = parsed
				if info, ok := childInfoMap[parsed]; ok {
					childName = info.Nama
				}
			} else {
				if info, ok := nameToChild[strings.ToLower(strings.TrimSpace(dirujuk.ID))]; ok {
					childID = info.ID
					childName = info.Nama
				}
			}
			if childID != uuid.Nil {
				childStatuses[childID] = "refer_urgent"
				if childName == "" {
					childName = dirujuk.ID
				}
				referUrgentChildNames = append(referUrgentChildNames, childName)
				blockedDetails = append(blockedDetails, menu.GenerateMenuBlockedChild{
					ChildID:   childID.String(),
					ChildName: childName,
					Status:    "refer_urgent",
					Message:   "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan.",
				})
			}
		}

		// Save all blocker statuses across totalDays atomically
		if err := s.menuRepo.SaveMultiDayBlockerStatus(ctx, childStatuses, startDate, totalDays); err != nil {
			return nil, fmt.Errorf("failed to save multi-day blocker status: %w", err)
		}

		if notify {
			// Send notifications only to caregivers linked to each blocked child.
			s.notifSvc.NotifyBlockedChildrenAsync(userID, blockedDetails)
		}

		if err := s.motherRepo.UpdateLastMenuGenerateDate(ctx, motherProfileID, startDate); err != nil {
			slog.ErrorContext(ctx, "failed to update last_menu_generate_date", "mother_profile_id", motherProfileID, "error", err)
		}

		return &menu.GenerateMenuResult{
			Status:  "all_blocked",
			Message: "Seluruh anak memerlukan tindakan medis sebelum menu dapat dibuat.",
			Summary: menu.GenerateMenuSummary{
				TotalChildren: len(children),
				SuccessCount:  0,
				BlockedCount:  len(blockedDetails),
			},
			Details: menu.GenerateMenuDetails{
				MenuCreated: []menu.GenerateMenuCreatedChild{},
				Blocked:     blockedDetails,
			},
		}, nil
	}

	// Validate non-empty menu response
	if err := validateMenuResponse(aiResponse); err != nil {
		slog.ErrorContext(ctx, "menu generation AI response validation failed", "generation_id", generationID, "user_id", userID, "days", len(aiResponse.Hari), "error", err)
		return nil, err
	}

	var responseChildren int
	for _, day := range aiResponse.Hari {
		responseChildren += len(day.Anak)
	}
	slog.InfoContext(ctx, "menu generation AI response received", "generation_id", generationID, "user_id", userID, "days", len(aiResponse.Hari), "child_day_entries", responseChildren)

	result, err := s.saveMenuResponse(ctx, startDate, aiResponse, true, generationID, userID, childInfoMap, activeNotes, len(children), notify)
	if err != nil {
		return nil, err
	}

	if err := s.motherRepo.UpdateLastMenuGenerateDate(ctx, motherProfileID, startDate); err != nil {
		slog.ErrorContext(ctx, "failed to update last_menu_generate_date", "mother_profile_id", motherProfileID, "error", err)
	}

	return result, nil
}

// GenerateFromMedical (POST /menu/generate/from-medical) generates a 7-day menu for all children of the mother
func (s *MenuService) GenerateFromMedical(ctx context.Context, userID string) error {
	startDate := utils.TodayWIB()

	motherProfileID, err := s.motherRepo.GetByUserID(ctx, userID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return fmt.Errorf("mother profile not found: %w", err)
		}
		return fmt.Errorf("failed to get mother profile: %w", err)
	}

	children, childInfoMap, err := s.getChildrenDataForMenu(ctx, motherProfileID)
	if err != nil {
		return fmt.Errorf("failed to build children data: %w", err)
	}
	children = filterEligibleMenuChildren(children)
	if len(children) == 0 {
		return errors.New("no eligible children found for menu generation; AI engine supports ages 6-60 months")
	}

	childIDs := make([]uuid.UUID, 0, len(children))
	for _, c := range children {
		if id, err := uuid.Parse(c.ID); err == nil {
			childIDs = append(childIDs, id)
		}
	}

	activeNotes, err := s.medicalRepo.FetchActiveMedicalNotesByChildIDs(ctx, childIDs)
	if err != nil {
		slog.WarnContext(ctx, "failed to fetch active medical notes, continuing without them", "error", err)
	}

	payloadBytes, err := s.buildEnvelopePayload(children, startDate, activeNotes)
	if err != nil {
		return fmt.Errorf("failed to build envelope payload: %w", err)
	}

	aiResponse, err := s.callGenerateMenuAIEndpoint(ctx, payloadBytes)
	if err != nil {
		return err
	}

	// Handle All-Blocked on GenerateFromMedical without returning error
	if len(aiResponse.Hari) == 0 {
		if aiResponse.Catatan == nil || (len(aiResponse.Catatan.AnakPerluCatatanDokter) == 0 && len(aiResponse.Catatan.AnakDirujuk) == 0) {
			return errors.New("ai engine returned no menu data")
		}

		totalDays := aiResponse.Meta.TotalHari
		if totalDays <= 0 {
			totalDays = 7
		}
		childStatuses := make(map[uuid.UUID]string)
		nameToChild := make(map[string]models.ChildInfo)
		for _, info := range childInfoMap {
			nameToChild[strings.ToLower(strings.TrimSpace(info.Nama))] = info
		}

		for _, rawID := range aiResponse.Catatan.AnakPerluCatatanDokter {
			if parsed, err := uuid.Parse(rawID); err == nil {
				childStatuses[parsed] = "need_catatan_dokter"
			} else if info, ok := nameToChild[strings.ToLower(strings.TrimSpace(rawID))]; ok {
				childStatuses[info.ID] = "need_catatan_dokter"
			}
		}

		for _, dirujuk := range aiResponse.Catatan.AnakDirujuk {
			if parsed, err := uuid.Parse(dirujuk.ID); err == nil {
				childStatuses[parsed] = "refer_urgent"
			} else if info, ok := nameToChild[strings.ToLower(strings.TrimSpace(dirujuk.ID))]; ok {
				childStatuses[info.ID] = "refer_urgent"
			}
		}

		if err := s.menuRepo.SaveMultiDayBlockerStatus(ctx, childStatuses, startDate, totalDays); err != nil {
			return fmt.Errorf("failed to save multi-day blocker status: %w", err)
		}

		if err := s.motherRepo.UpdateLastMenuGenerateDate(ctx, motherProfileID, startDate); err != nil {
			slog.ErrorContext(ctx, "failed to update last_menu_generate_date", "mother_profile_id", motherProfileID, "error", err)
		}
		return nil
	}

	if err := validateMenuResponse(aiResponse); err != nil {
		return err
	}

	if _, err := s.saveMenuResponse(ctx, startDate, aiResponse, true, uuid.New().String(), userID, childInfoMap, activeNotes, len(children), true); err != nil {
		return err
	}

	if err := s.motherRepo.UpdateLastMenuGenerateDate(ctx, motherProfileID, startDate); err != nil {
		slog.ErrorContext(ctx, "failed to update last_menu_generate_date", "mother_profile_id", motherProfileID, "error", err)
	}

	return nil
}

// buildEnvelopePayload constructs the Side-by-Side Envelope {tanggal_mulai, anak, catatan_dokter}
func (s *MenuService) buildEnvelopePayload(children []menu.FoodEnginePayloadChild, startDate time.Time, activeNotes map[uuid.UUID]*medical.MedicalNoteDetailResponse) ([]byte, error) {
	catatanMap := make(map[string]menu.FoodEngineCatatanDokterInput)
	for _, c := range children {
		if c.UsiaBulan < 6 || c.UsiaBulan > 60 {
			return nil, fmt.Errorf("child %s has usia_bulan %d; AI engine supports ages 6-60 months", c.ID, c.UsiaBulan)
		}
		cid, _ := uuid.Parse(c.ID)
		if noteDetail, ok := activeNotes[cid]; ok && noteDetail != nil {
			catatanMap[c.ID] = utils.MapMedicalDetailToAIInput(noteDetail)
		}
	}

	reqPayload := menu.GenerateMenuRequest{
		TanggalMulai:  startDate.Format("2006-01-02"),
		Anak:          children,
		CatatanDokter: catatanMap,
	}

	return json.Marshal(reqPayload)
}

// callGenerateMenuAIEndpoint sends payload to AI engine and returns the decoded response.
func (s *MenuService) callGenerateMenuAIEndpoint(ctx context.Context, payloadBytes []byte) (*menu.FoodEngineResponse, error) {
	url := s.cfg.AIServiceBaseURL + "/api/v1/menu/generate"

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, url, bytes.NewReader(payloadBytes))
	if err != nil {
		return nil, fmt.Errorf("failed to create request: %w", err)
	}

	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	req.Header.Set("X-Request-ID", uuid.New().String())

	resp, err := s.httpClient.Do(req)
	if err != nil {
		return nil, fmt.Errorf("ai engine is currently unavailable: %w", err)
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, fmt.Errorf("ai engine returned an invalid response: failed to read body: %w", err)
	}

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return nil, fmt.Errorf("ai engine is currently unavailable: status %d: %s", resp.StatusCode, string(body))
	}

	var aiResponse menu.FoodEngineResponse
	if err := json.Unmarshal(body, &aiResponse); err != nil {
		return nil, fmt.Errorf("ai engine returned an invalid response: %w", err)
	}
	aiResponse.HTTPStatus = resp.StatusCode
	aiResponse.RawBody = string(body)
	return &aiResponse, nil
}

// getChildrenDataForMenu constructs pure physical child profiles for the AI payload and returns a map of child infos.
func (s *MenuService) getChildrenDataForMenu(ctx context.Context, motherProfileID uuid.UUID) ([]menu.FoodEnginePayloadChild, map[uuid.UUID]models.ChildInfo, error) {
	children, err := s.childRepo.FetchChildren(ctx, motherProfileID)
	if err != nil {
		return nil, nil, err
	}
	if len(children) == 0 {
		return nil, nil, nil
	}

	childInfoMap := make(map[uuid.UUID]models.ChildInfo, len(children))
	childIDs := make([]uuid.UUID, len(children))
	for i, c := range children {
		childIDs[i] = c.ID
		childInfoMap[c.ID] = c
	}

	allergiesByChild, err := s.childRepo.FetchAllergies(ctx, childIDs)
	if err != nil {
		return nil, nil, err
	}

	growthByChild, err := s.childRepo.FetchGrowthHistory(ctx, childIDs)
	if err != nil {
		return nil, nil, err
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
			PreferensiHarga: "seimbang", // temporary hardcode
			Alergi:          allergiesByChild[c.ID],
			RiwayatBerat:    [][]any{},
			Kondisi:         []menu.FoodEnginePayloadKondisi{},
		}

		if childPayload.Alergi == nil {
			childPayload.Alergi = []string{}
		}

		// Attach latest physical measurements and format weight history graph as [AgeInMonths, WeightKg]
		if growth, ok := growthByChild[c.ID]; ok && len(growth) > 0 {
			// Latest measurement is first in the slice (newest)
			latest := growth[0]
			childPayload.BeratKg = latest.WeightKg
			childPayload.PanjangCm = latest.HeightCm
			childPayload.LingkarKepalaCm = latest.HeadCircCm

			// Convert each measurement into a [AgeInMonths, WeightKg] point for the growth curve
			history := make([][]any, len(growth))
			for i, g := range growth {
				history[i] = []any{utils.CalculateAgeInMonths(c.BirthDate, g.MeasurementDate), g.WeightKg}
			}
			childPayload.RiwayatBerat = history
		}

		payload = append(payload, childPayload)
	}

	return payload, childInfoMap, nil
}

// saveMenuResponse is a shared helper to iterate days/children, handle notifications, clinical blockers, and reused report checks.
// saveMenuResponse is a shared helper to iterate days/children, handle notifications, clinical blockers, and reused report checks.
func (s *MenuService) saveMenuResponse(
	ctx context.Context,
	startDate time.Time,
	aiResponse *menu.FoodEngineResponse,
	selective bool,
	generationID string,
	userID string,
	childInfoMap map[uuid.UUID]models.ChildInfo,
	activeNotes map[uuid.UUID]*medical.MedicalNoteDetailResponse,
	totalChildren int,
	notify bool,
) (*menu.GenerateMenuResult, error) {
	var errs []error
	daysAttempted, entriesAttempted, saved, skipped, failed := 0, 0, 0, 0, 0

	nameToChild := make(map[string]models.ChildInfo, len(childInfoMap))
	for _, info := range childInfoMap {
		nameToChild[strings.ToLower(strings.TrimSpace(info.Nama))] = info
	}

	successChildMap := make(map[uuid.UUID]string)
	blockedChildMap := make(map[uuid.UUID]string) // childID -> status
	seenBlockedChildNames := make(map[string]struct{})
	seenReferUrgentChildNames := make(map[string]struct{})
	var needDoctorChildNames []string
	var referUrgentChildNames []string

	for _, hariPayload := range aiResponse.Hari {
		daysAttempted++
		dayOffset := hariPayload.Meta.HariKe - 1
		targetDate := startDate.AddDate(0, 0, dayOffset)

		dayBlockedByUUID := make(map[uuid.UUID]string)
		dayBlockedByName := make(map[string]string)

		// 1. Process AnakPerluCatatanDokter in day's Catatan
		for _, raw := range hariPayload.Catatan.AnakPerluCatatanDokter {
			nameKey := strings.ToLower(strings.TrimSpace(raw))
			dayBlockedByName[nameKey] = "need_catatan_dokter"
			var childID uuid.UUID
			var childName string
			if id, err := uuid.Parse(raw); err == nil {
				childID = id
				dayBlockedByUUID[id] = "need_catatan_dokter"
				if info, ok := childInfoMap[id]; ok {
					childName = info.Nama
				}
			} else if info, ok := nameToChild[nameKey]; ok {
				childID = info.ID
				dayBlockedByUUID[info.ID] = "need_catatan_dokter"
				childName = info.Nama
			}

			if childID != uuid.Nil {
				blockedChildMap[childID] = "need_catatan_dokter"
				if err := s.menuRepo.SaveChildMenuBlockerStatus(ctx, childID, targetDate, "need_catatan_dokter"); err != nil {
					slog.ErrorContext(ctx, "failed to save day blocker status", "child_id", childID, "date", targetDate, "error", err)
				}
				if childName == "" {
					childName = raw
				}
				if _, seen := seenBlockedChildNames[nameKey]; !seen {
					seenBlockedChildNames[nameKey] = struct{}{}
					needDoctorChildNames = append(needDoctorChildNames, childName)
				}
			}
		}

		// 2. Process AnakDirujuk in day's Catatan
		for _, dirujuk := range hariPayload.Catatan.AnakDirujuk {
			nameKey := strings.ToLower(strings.TrimSpace(dirujuk.ID))
			dayBlockedByName[nameKey] = "refer_urgent"
			var childID uuid.UUID
			var childName string
			if id, err := uuid.Parse(dirujuk.ID); err == nil {
				childID = id
				dayBlockedByUUID[id] = "refer_urgent"
				if info, ok := childInfoMap[id]; ok {
					childName = info.Nama
				}
			} else if info, ok := nameToChild[nameKey]; ok {
				childID = info.ID
				dayBlockedByUUID[info.ID] = "refer_urgent"
				childName = info.Nama
			}

			if childID != uuid.Nil {
				blockedChildMap[childID] = "refer_urgent"
				if err := s.menuRepo.SaveChildMenuBlockerStatus(ctx, childID, targetDate, "refer_urgent"); err != nil {
					slog.ErrorContext(ctx, "failed to save day blocker status", "child_id", childID, "date", targetDate, "error", err)
				}
				if childName == "" {
					childName = dirujuk.ID
				}
				if _, seen := seenReferUrgentChildNames[nameKey]; !seen {
					seenReferUrgentChildNames[nameKey] = struct{}{}
					referUrgentChildNames = append(referUrgentChildNames, childName)
				}
			}
		}

		// 3. Process Anak in day's menu
		for _, child := range hariPayload.Anak {
			entriesAttempted++
			childID, err := uuid.Parse(child.ID)
			if err != nil {
				failed++
				slog.ErrorContext(ctx, "menu save entry failed: invalid child ID", "generation_id", generationID, "user_id", userID, "day", hariPayload.Meta.HariKe, "report_date", targetDate.Format("2006-01-02"), "child_id", child.ID, "error", err)
				errs = append(errs, fmt.Errorf("invalid child uuid %s from ai engine: %w", child.ID, err))
				continue
			}

			childNormName := strings.ToLower(strings.TrimSpace(child.Nama))

			// Check blocker
			blockerStatus := ""
			if st, ok := dayBlockedByUUID[childID]; ok {
				blockerStatus = st
			} else if st, ok := dayBlockedByName[childNormName]; ok {
				blockerStatus = st
			}

			if blockerStatus == "" && (len(child.Menu.Sesi) == 0 && len(child.Menu.Selingan) == 0) {
				blockerStatus = "need_catatan_dokter"
			}

			if blockerStatus != "" {
				skipped++
				blockedChildMap[childID] = blockerStatus
				_ = s.menuRepo.SaveChildMenuBlockerStatus(ctx, childID, targetDate, blockerStatus)
				slog.WarnContext(ctx, "menu save entry clinically blocked", "generation_id", generationID, "user_id", userID, "child_id", childID, "child_name", child.Nama, "day", hariPayload.Meta.HariKe, "report_date", targetDate.Format("2006-01-02"), "status", blockerStatus)
				continue
			}

			// Check reused report
			existingCNR, err := s.childNutriRepo.GetReportByChildAndDate(ctx, childID, targetDate)
			if err == nil && existingCNR != nil && existingCNR.ID != nil {
				isReused, err := s.childNutriRepo.IsReportReused(ctx, *existingCNR.ID)
				if err == nil && isReused {
					slog.WarnContext(ctx, "Skipping menu replacement for child due to reused report", "child_id", childID, "date", targetDate.Format("2006-01-02"))
					successChildMap[childID] = child.Nama
					continue
				}
			}

			// Determine nutrition target via Priority 1 (Active Doctor Note) or Priority 2 (AKG 2019)
			var birthDate time.Time
			if info, ok := childInfoMap[childID]; ok {
				birthDate = info.BirthDate
			}
			calories, protein, fat, carbo := utils.ResolveDailyNutritionTarget(activeNotes[childID], birthDate, targetDate)

			var saveErr error
			if selective {
				saveErr = s.menuRepo.SelectiveReplaceMenu(ctx, childID, targetDate, calories, protein, fat, carbo, child.Menu)
			} else {
				saveErr = s.menuRepo.ReplaceTodayMenu(ctx, childID, targetDate, calories, protein, fat, carbo, child.Menu)
			}
			if saveErr != nil {
				failed++
				slog.ErrorContext(ctx, "menu save entry failed", "generation_id", generationID, "user_id", userID, "child_id", childID, "child_name", child.Nama, "day", hariPayload.Meta.HariKe, "report_date", targetDate.Format("2006-01-02"), "error", saveErr)
				errs = append(errs, fmt.Errorf("child %s: failed to save new menu: %w", child.ID, saveErr))
			} else {
				saved++
				successChildMap[childID] = child.Nama
				slog.InfoContext(ctx, "menu save entry succeeded", "generation_id", generationID, "user_id", userID, "child_id", childID, "child_name", child.Nama, "day", hariPayload.Meta.HariKe, "report_date", targetDate.Format("2006-01-02"))
			}
		}
	}
	if notify {
		// Send notifications only to caregivers linked to each blocked child.
		if len(blockedChildMap) > 0 {
			blockedNotifications := make([]menu.GenerateMenuBlockedChild, 0, len(blockedChildMap))
			for childID, status := range blockedChildMap {
				childName := childID.String()
				if info, ok := childInfoMap[childID]; ok {
					childName = info.Nama
				}
				blockedNotifications = append(blockedNotifications, menu.GenerateMenuBlockedChild{
					ChildID: childID.String(), ChildName: childName, Status: status,
				})
			}
			s.notifSvc.NotifyBlockedChildrenAsync(userID, blockedNotifications)
		}

		// Send weekly menu notification to caregivers if there is at least one child with menu created
		if len(successChildMap) > 0 {
			s.notifSvc.NotifyWeeklyMenuGeneratedAsync(userID)
		} else {
			slog.InfoContext(ctx, "menu generation skipped weekly menu notification: all children blocked",
				"user_id", userID, "blocked_count", len(blockedChildMap))
		}
	}

	if len(errs) > 0 {
		slog.ErrorContext(ctx, "menu generation save summary", "generation_id", generationID, "user_id", userID, "days_returned", len(aiResponse.Hari), "days_attempted", daysAttempted, "child_day_entries", entriesAttempted, "saved", saved, "skipped", skipped, "failed", failed)
		return nil, fmt.Errorf("failed to save menu: %w", errors.Join(errs...))
	}
	slog.InfoContext(ctx, "menu generation save summary", "generation_id", generationID, "user_id", userID, "days_returned", len(aiResponse.Hari), "days_attempted", daysAttempted, "child_day_entries", entriesAttempted, "saved", saved, "skipped", skipped, "failed", failed)

	// Construct GenerateMenuResult
	menuCreated := make([]menu.GenerateMenuCreatedChild, 0, len(successChildMap))
	for id, name := range successChildMap {
		menuCreated = append(menuCreated, menu.GenerateMenuCreatedChild{
			ChildID:   id.String(),
			ChildName: name,
		})
	}

	blockedList := make([]menu.GenerateMenuBlockedChild, 0)
	for id, status := range blockedChildMap {
		// Only list in Blocked if the child did NOT successfully get menu created
		if _, ok := successChildMap[id]; !ok {
			name := ""
			if info, exists := childInfoMap[id]; exists {
				name = info.Nama
			}
			msg := "Menu belum dibuat karena anak memerlukan catatan dokter."
			if status == "refer_urgent" {
				msg = "Menu belum dibuat karena anak perlu dirujuk ke dokter/fasilitas kesehatan."
			}
			blockedList = append(blockedList, menu.GenerateMenuBlockedChild{
				ChildID:   id.String(),
				ChildName: name,
				Status:    status,
				Message:   msg,
			})
		}
	}

	successCount := len(menuCreated)
	blockedCount := len(blockedList)

	var overallStatus string
	var overallMessage string
	if blockedCount == 0 {
		overallStatus = "created"
		overallMessage = "7 hari menu berhasil di-generate untuk semua anak"
	} else if successCount > 0 {
		overallStatus = "partial_success"
		overallMessage = "Menu berhasil dibuat untuk sebagian anak, sebagian anak memerlukan tindakan medis."
	} else {
		overallStatus = "all_blocked"
		overallMessage = "Seluruh anak memerlukan tindakan medis sebelum menu dapat dibuat."
	}

	return &menu.GenerateMenuResult{
		Status:  overallStatus,
		Message: overallMessage,
		Summary: menu.GenerateMenuSummary{
			TotalChildren: totalChildren,
			SuccessCount:  successCount,
			BlockedCount:  blockedCount,
		},
		Details: menu.GenerateMenuDetails{
			MenuCreated: menuCreated,
			Blocked:     blockedList,
		},
	}, nil
}

// RunDailyMenuCron processes profiles whose menu is absent or at least seven days old.
func (s *MenuService) RunDailyMenuCron(ctx context.Context) error {
	today := utils.TodayWIB()
	profiles, err := s.motherRepo.GetAllForMenuCron(ctx)
	if err != nil {
		return fmt.Errorf("get profiles for menu cron: %w", err)
	}

	for _, profile := range profiles {

		// Kode asli (komentar untuk testing):
		if profile.LastMenuGenerateDate != nil {
			lastWIB := utils.StartOfDayWIB(profile.LastMenuGenerateDate.In(utils.WIB()))
			daysDiff := int(today.Sub(lastWIB).Hours() / 24)
			if daysDiff < 7 {
				continue
			}
		}

		// TESTING: jika last_menu_generate_date bernilai NULL, maka skip generate menu
		// if profile.LastMenuGenerateDate == nil {
		// 	slog.InfoContext(ctx, "skipping cron menu generation: last_menu_generate_date is null", "user_id", profile.UserID)
		// 	continue
		// }
		// if today.Sub(*profile.LastMenuGenerateDate) < 7*24*time.Hour {
		// 	continue
		// }

		slog.InfoContext(ctx, "triggering cron menu generation for mother", "user_id", profile.UserID)
		if _, err := s.GenerateFromChild(ctx, profile.UserID, today, true); err != nil {
			slog.ErrorContext(ctx, "cron menu generation failed for mother", "user_id", profile.UserID, "error", err)
			continue
		}
	}
	return nil
}

// ================================== HELPER FUNCTION ===================================

func filterEligibleMenuChildren(children []menu.FoodEnginePayloadChild) []menu.FoodEnginePayloadChild {
	eligible := make([]menu.FoodEnginePayloadChild, 0, len(children))
	for _, child := range children {
		if child.UsiaBulan >= 6 && child.UsiaBulan <= 60 {
			eligible = append(eligible, child)
		}
	}
	return eligible
}

// validateMenuResponse validates that the AI engine response has 7 days and 5 slots per day for non-blocked children.
func validateMenuResponse(aiResponse *menu.FoodEngineResponse) error {
	const expectedDays = 7
	if len(aiResponse.Hari) != expectedDays {
		return fmt.Errorf("ai engine returned %d day(s), expected %d", len(aiResponse.Hari), expectedDays)
	}
	for _, hari := range aiResponse.Hari {
		for _, anak := range hari.Anak {
			// Skip validation for blocked children (they intentionally have empty menus)
			if len(anak.Menu.Sesi) == 0 && len(anak.Menu.Selingan) == 0 {
				continue
			}
			totalSlots := len(anak.Menu.Sesi) + len(anak.Menu.Selingan)
			if totalSlots != 5 {
				return fmt.Errorf("incomplete menu slots for child %s on day %d: got %d slots, expected 5",
					anak.ID, hari.Meta.HariKe, totalSlots)
			}
		}
	}
	return nil
}
