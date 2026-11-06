package utils

import (
	"context"
	"fmt"
	"log/slog"
	"strings"
	"time"

	"nusagizi_be/internal/models/medical"
	"nusagizi_be/internal/models/menu"
	"nusagizi_be/internal/repository"

	"github.com/google/uuid"
)

func buildAIChildProfile(ctx context.Context, childRepo *repository.ChildRepository, childID uuid.UUID) (*menu.FoodEnginePayloadChild, error) {
	motherProfileID, err := childRepo.GetMotherProfileID(ctx, childID)
	if err != nil {
		return nil, err
	}
	children, err := childRepo.FetchChildren(ctx, motherProfileID)
	if err != nil {
		return nil, err
	}
	childIDs := make([]uuid.UUID, len(children))
	for i := range children {
		childIDs[i] = children[i].ID
	}
	allergies, err := childRepo.FetchAllergies(ctx, childIDs)
	if err != nil {
		return nil, err
	}
	growth, err := childRepo.FetchGrowthHistory(ctx, childIDs)
	if err != nil {
		return nil, err
	}
	for _, child := range children {
		if child.ID != childID {
			continue
		}
		sex := strings.ToLower(child.Sex)
		if sex == "male" || sex == "boy" || sex == "boys" || sex == "l" {
			sex = "boys"
		} else {
			sex = "girls"
		}
		profile := &menu.FoodEnginePayloadChild{ID: child.ID.String(), Sex: sex, UsiaBulan: CalculateAgeInMonths(child.BirthDate, time.Now()), PreferensiHarga: "seimbang", Alergi: allergies[childID], RiwayatBerat: [][]any{}, Kondisi: []menu.FoodEnginePayloadKondisi{}}
		if profile.Alergi == nil {
			profile.Alergi = []string{}
		}
		if points := growth[childID]; len(points) > 0 {
			profile.BeratKg, profile.PanjangCm, profile.LingkarKepalaCm = points[0].WeightKg, points[0].HeightCm, points[0].HeadCircCm
			for _, point := range points {
				profile.RiwayatBerat = append(profile.RiwayatBerat, []any{CalculateAgeInMonths(child.BirthDate, point.MeasurementDate), point.WeightKg})
			}
		}
		return profile, nil
	}
	return nil, fmt.Errorf("%w: child profile not found", repository.ErrNotFound)
}

func MapMedicalDetailToAIInput(detail *medical.MedicalNoteDetailResponse) menu.FoodEngineCatatanDokterInput {
	var cal, pro, fat, car float64
	for _, target := range detail.DailyNutritionTargets {
		switch target.Nutrient {
		case medical.NutrientCalories:
			cal = target.Quantity
		case medical.NutrientProtein:
			pro = target.Quantity
		case medical.NutrientFat:
			fat = target.Quantity
		case medical.NutrientCarbohydrate:
			car = target.Quantity
		}
	}
	texture := "sesuai_umur"
	if len(detail.Textures) > 0 {
		texture = detail.Textures[0]
	}
	goal := "kejar_tumbuh"
	if detail.PrimaryInterventionGoal != "" {
		goal = detail.PrimaryInterventionGoal
	}
	prohibitions := detail.Restrictions.Prohibitions
	if prohibitions == nil {
		prohibitions = []string{}
	}
	spices := detail.Restrictions.Spices
	if spices == nil {
		spices = []string{}
	}
	methods := detail.Restrictions.CookingMethods
	if methods == nil {
		methods = []string{}
	}

	priorityIngredients := make([]menu.FoodEngineBahanPrioritasInput, 0, len(detail.PriorityIngredients))
	for _, item := range detail.PriorityIngredients {
		priorityIngredients = append(priorityIngredients, menu.FoodEngineBahanPrioritasInput{
			Bahan: item.ItemName, MaksPerMinggu: item.Quantity,
		})
	}
	priorityMethods := make([]menu.FoodEngineCaraMasakPrioritasInput, 0, len(detail.PriorityCookingMethods))
	for _, item := range detail.PriorityCookingMethods {
		priorityMethods = append(priorityMethods, menu.FoodEngineCaraMasakPrioritasInput{
			Cara: item.ItemName, MaksPerMinggu: item.Quantity,
		})
	}

	sugar := mapMedicalLimit(detail.MaxSugar, "sugar")
	sodium := mapMedicalLimit(detail.MaxSodium, "sodium")

	return menu.FoodEngineCatatanDokterInput{
		NamaDokter: detail.DoctorName,
		NomorStr:   detail.STRNumber,
		Durasi: menu.FoodEngineDurasiInput{
			Mulai: formatDateForAI(detail.StartDate), Selesai: formatDateForAI(detail.EndDate),
		},
		TargetHarian: menu.FoodEngineTargetHarianInput{EnergiKkal: cal, ProteinG: pro, LemakG: fat, KarboG: car},
		Tekstur:      texture, Tujuan: goal,
		PantanganBahan: prohibitions, BumbuDihindari: spices, CaraMasakDihindari: methods,
		BahanPrioritas: priorityIngredients, CaraMasakPrioritas: priorityMethods,
		BatasGula: sugar, BatasGaram: sodium, TargetEvaluasi: detail.EvaluationTarget,
	}
}

func formatDateForAI(value string) string {
	for _, layout := range []string{"2006-01-02", "02-01-2006", "02/01/2006"} {
		if parsed, err := time.Parse(layout, strings.TrimSpace(value)); err == nil {
			return parsed.Format("2006-01-02")
		}
	}
	return value
}

func mapMedicalLimit(value *string, nutrient string) *menu.FoodEngineBatasInput {
	result := &menu.FoodEngineBatasInput{Mode: "sesuai_usia"}
	if value == nil || strings.TrimSpace(*value) == "" {
		return result
	}

	raw := strings.ToLower(strings.TrimSpace(*value))
	switch raw {
	case "sesuai_usia", "sesuai usia":
		return result
	case "dibatasi_khusus", "dibatasi khusus":
		result.Mode = "dibatasi_khusus"
		return result
	}

	// Legacy values such as "1000mg/hari" carry a quantity, not a schema mode.
	if nutrient == "sodium" {
		var milligrams float64
		if _, err := fmt.Sscanf(raw, "%fmg/hari", &milligrams); err == nil && milligrams >= 0 {
			result.Mode = "dibatasi_khusus"
			grams := milligrams / 1000
			result.MaksGPerHari = &grams
			return result
		}
	}

	slog.Warn("unrecognized medical limit; using AI schema default", "nutrient", nutrient, "value", *value)
	return result
}

func selectionKey(recipeID uuid.UUID, slot string) string { return recipeID.String() + ":" + slot }

// ResolveDailyNutritionTarget determines daily nutritional targets following priority rules:
// Priority 1: Doctor note target_harian if active
// Priority 2: Standar AKG 2019 by age in months (birthDate vs targetDate)
func ResolveDailyNutritionTarget(detail *medical.MedicalNoteDetailResponse, birthDate time.Time, targetDate time.Time) (calories, protein, fat, carbo float64) {
	if detail != nil && len(detail.DailyNutritionTargets) > 0 {
		var cal, pro, fat, car float64
		for _, target := range detail.DailyNutritionTargets {
			switch target.Nutrient {
			case medical.NutrientCalories:
				cal = target.Quantity
			case medical.NutrientProtein:
				pro = target.Quantity
			case medical.NutrientFat:
				fat = target.Quantity
			case medical.NutrientCarbohydrate:
				car = target.Quantity
			}
		}
		if cal > 0 || pro > 0 || fat > 0 || car > 0 {
			return cal, pro, fat, car
		}
	}

	ageMonths := CalculateAgeInMonths(birthDate, targetDate)
	switch {
	case ageMonths < 6:
		return 550, 9, 31, 59
	case ageMonths <= 11:
		return 800, 15, 35, 105
	case ageMonths <= 47:
		return 1350, 20, 45, 215
	default:
		return 1400, 25, 50, 220
	}
}
