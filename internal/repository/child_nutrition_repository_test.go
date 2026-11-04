package repository

import (
	"github.com/google/uuid"
	"strings"
	"testing"
)

func TestGroupDailyShopIngredientsGroupsByReport(t *testing.T) {
	reportA := uuid.MustParse("11111111-1111-1111-1111-111111111111")
	reportB := uuid.MustParse("22222222-2222-2222-2222-222222222222")
	sharedRecipe := uuid.MustParse("33333333-3333-3333-3333-333333333333")
	secondRecipe := uuid.MustParse("44444444-4444-4444-4444-444444444444")
	reports, err := groupDailyShopIngredients([]FlatIngredientRow{
		{ReportID: reportA, ChildName: "Ani", RecipeID: sharedRecipe, Slot: "protein", Unit: "100g", Priority: 1, IngredientName: "Ayam"},
		{ReportID: reportA, ChildName: "Ani", RecipeID: sharedRecipe, Slot: "protein", Unit: "100g", Priority: 2, IngredientName: "Ikan"},
		{ReportID: reportA, ChildName: "Ani", RecipeID: secondRecipe, Slot: "karbohidrat", Unit: "50g", Priority: 1, IngredientName: "Nasi"},
		{ReportID: reportB, ChildName: "Budi", RecipeID: sharedRecipe, Slot: "protein", Unit: "80g", Priority: 1, IngredientName: "Telur ayam ras"},
	})
	if err != nil {
		t.Fatalf("groupDailyShopIngredients() error = %v", err)
	}
	if len(reports) != 2 {
		t.Fatalf("got %d reports, want 2", len(reports))
	}
	if reports[0].ReportID != reportA || reports[0].ChildName != "Ani" {
		t.Fatalf("first report = %#v", reports[0])
	}
	if len(reports[0].ShoppingList) != 2 {
		t.Fatalf("first shopping list has %d items, want 2", len(reports[0].ShoppingList))
	}
	protein := reports[0].ShoppingList[0]
	if protein.Name != "Ayam" || len(protein.Substitutes) != 1 || protein.Substitutes[0].Name != "Ikan" {
		t.Fatalf("protein = %#v", protein)
	}
	if reports[1].ReportID != reportB || reports[1].ChildName != "Budi" {
		t.Fatalf("second report = %#v", reports[1])
	}
	if got := reports[1].ShoppingList[0]; got.Name != "Telur ayam ras" || len(got.Substitutes) != 0 || got.Substitutes == nil {
		t.Fatalf("second item = %#v", got)
	}
}

func TestGroupDailyShopIngredientsEmpty(t *testing.T) {
	reports, err := groupDailyShopIngredients(nil)
	if err != nil {
		t.Fatalf("error = %v", err)
	}
	if reports == nil || len(reports) != 0 {
		t.Fatalf("reports = %#v, want non-nil empty slice", reports)
	}
}

func TestGroupDailyShopIngredientsRejectsMissingMainIngredient(t *testing.T) {
	_, err := groupDailyShopIngredients([]FlatIngredientRow{{ReportID: uuid.New(), RecipeID: uuid.New(), Slot: "protein", Priority: 2, IngredientName: "Ikan"}})
	if err == nil || !strings.Contains(err.Error(), "missing priority 1") {
		t.Fatalf("error = %v", err)
	}
}

func TestGroupDailyShopIngredientsRejectsDuplicateMainIngredient(t *testing.T) {
	reportID, recipeID := uuid.New(), uuid.New()
	_, err := groupDailyShopIngredients([]FlatIngredientRow{
		{ReportID: reportID, RecipeID: recipeID, Slot: "protein", Priority: 1, IngredientName: "Ayam"},
		{ReportID: reportID, RecipeID: recipeID, Slot: "protein", Priority: 1, IngredientName: "Ikan"},
	})
	if err == nil || !strings.Contains(err.Error(), "duplicate priority 1") {
		t.Fatalf("error = %v", err)
	}
}
