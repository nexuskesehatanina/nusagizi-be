# Pseudocode 4 Fitur Utama Modul Menu & Nutrition (Backend)

Dokumen ini berisi pemetaan file, fungsi/method krusial, serta pseudocode alur teknis sisi server/backend untuk empat fitur utama pada modul **Menu & Child Nutrition** (`internal/handlers/`, `internal/services/`, `internal/repository/`) berdasarkan implementasi aktual codebase `nusagizi_be`.

---

## 1. Generate / Skip / Reuse Menu

**nama file :**

- `internal/handlers/menu_handler.go`
- `internal/services/menu_service.go`
- `internal/repository/menu_repository.go`
- `internal/handlers/child_nutrition_handler.go`
- `internal/services/child_nutrition_service.go`
- `internal/repository/child_nutrition_repository.go`

**nama function :**

- `MenuHandler.GenerateFromChild(c *gin.Context)`
- `MenuService.GenerateFromChild(ctx context.Context, userID string, startDate time.Time, notify bool)`
- `MenuRepository.SelectiveReplaceMenu(...)`
- `ChildNutritionHandler.SkipMenuToday(c *gin.Context)`
- `ChildNutritionService.SkipMenuToday(ctx context.Context, userID string, targetDate time.Time)`
- `ChildNutritionRepository.SkipMenuAndShift(ctx context.Context, childIDs []string, targetDate time.Time)`
- `ChildNutritionHandler.ReuseRecipe(c *gin.Context)`
- `ChildNutritionService.ReuseRecipe(ctx context.Context, requesterID string, childID uuid.UUID, sourceRecipeID uuid.UUID, targetDate time.Time)`
- `ChildNutritionRepository.ReuseRecipeTx(ctx context.Context, targetReportID uuid.UUID, sourceRecipeID uuid.UUID, expectedChildID uuid.UUID, targetDate time.Time, targetMealTime string)`

**pseudocode :**

```text
START
  INPUT endpoint aksi menu (POST /menu/generate/from-child, POST /menu/skip-today, atau POST /children/:child_id/nutrition/reuse-recipe), userID dari JWT context, serta parameter tanggal/childID/sourceRecipeID

  IF aksi == GenerateFromChild THEN
    QUERY mother_profile_id berdasarkan userID dan FETCH anak yang eligible (usia 6-60 bulan) beserta catatan medis aktif
    IF tidak ada anak yang eligible THEN
      RETURN error "no eligible children found"
      TERMINASI proses
    END IF

    SUSUN envelope payload lalu KIRIM HTTP request ke AI Food Engine
    IF AI Engine gagal THEN
      RETURN HTTP 502 / error AI engine
      TERMINASI proses
    END IF

    IF seluruh anak terblokir medis (Hari[] kosong dengan blocker) THEN
      SIMPAN status blocker multi-hari ke child_menu_statuses
      RETURN GenerateMenuResult dengan status "all_blocked"
      TERMINASI proses
    END IF

    FOR setiap hari dan setiap anak dalam aiResponse.Hari DO
      IF anak tidak terblokir dan laporan tanggal target bukan hasil reuse THEN
        HITUNG target nutrisi harian (catatan dokter aktif atau AKG 2019)
        JALANKAN SelectiveReplaceMenu dalam transaksi DB untuk mengganti data pada child_nutrition_reports, child_nutrition_recipes, recipes, main_ingredients, cooking_steps, recipe_spices, serta status "menu_created" di child_menu_statuses
      END IF
    END FOR

    KIRIM notifikasi async jika notify == true dan RETURN GenerateMenuResult

  ELSE IF aksi == SkipMenuToday THEN
    QUERY mother_profile_id dan seluruh anak aktif milik ibu
    IF daftar anak kosong THEN
      RETURN ErrNotFound (HTTP 404)
      TERMINASI proses
    END IF

    BEGIN TRANSACTION (SkipMenuAndShift)
      DELETE child_nutrition_reports, orphan recipes, dan child_menu_statuses untuk seluruh childIDs pada targetDate
      QUERY seluruh tanggal menu (> targetDate) secara ascending
      FOR setiap tanggal berikutnya DO
        GESER report_date dan menu_date mundur 1 hari (date - 1 day)
      END FOR
    COMMIT TRANSACTION
    RETURN jumlah anak terdampak (HTTP 200 OK)

  ELSE IF aksi == ReuseRecipe THEN
    VALIDASI akses user terhadap childID serta kepemilikan sourceRecipeID
    BEGIN TRANSACTION (ReuseRecipeTx)
      LOCK targetReport di child_nutrition_reports (FOR UPDATE) dan validasi sourceReportDate < targetDate serta kecocokan meal_time
      CLONE recipes, main_ingredients, cooking_steps, dan recipe_spices dari sourceRecipeID ke snapshotRecipeID baru (is_bookmarked = FALSE)
      GANTI relasi resep lama di child_nutrition_recipes dengan snapshotRecipeID (portions_consumed = 0) dan hapus orphan recipe lama
      HITUNG ULANG total calories, protein, fat, dan carbohydrate pada child_nutrition_reports
    COMMIT TRANSACTION
    RETURN HTTP 200 OK
  END IF
END
```

---

## 2. Pencatatan Porsi Makan

**nama file :**

- `internal/handlers/child_nutrition_handler.go`
- `internal/services/child_nutrition_service.go`
- `internal/repository/child_nutrition_repository.go`

**nama function :**

- `ChildNutritionHandler.UpdateRecipeCompleteStatus(c *gin.Context)`
- `ChildNutritionService.UpdateRecipeCompleteStatus(ctx context.Context, userID string, recipeID uuid.UUID, portionsConsumed float64, reportDate time.Time)`
- `ChildNutritionRepository.UpdateRecipeCompleteStatus(ctx context.Context, recipeID uuid.UUID, reportID uuid.UUID, portionsConsumed float64)`

**pseudocode :**

```text
START
  INPUT recipeID (path param), portionsConsumed (valid: 0, 0.33, 0.66, atau 1) dan reportDate (request body), serta userID dari JWT context
  RESOLVE childID dari recipeID dan VALIDASI hak akses userID terhadap childID
  IF akses ditolak atau laporan harian (todayReport) tidak ditemukan THEN
    RETURN HTTP 403 / 500
    TERMINASI proses
  END IF

  BEGIN TRANSACTION
    UPDATE child_nutrition_recipes
    SET portions_consumed = portionsConsumed
    WHERE recipe_id = recipeID AND child_nutrition_report_id = todayReport.ID
    IF rows_affected == 0 THEN
      ROLLBACK
      RETURN error "recipe junction not found"
      TERMINASI proses
    END IF

    // Agregasi atomik capaian kalori dan makronutrisi harian
    HITUNG total_calories     = COALESCE(SUM(r.calories * cnr.portions_consumed), 0)
    HITUNG total_protein      = COALESCE(SUM(r.protein * cnr.portions_consumed), 0)
    HITUNG total_fat          = COALESCE(SUM(r.fat * cnr.portions_consumed), 0)
    HITUNG total_carbohydrate = COALESCE(SUM(r.carbohydrate * cnr.portions_consumed), 0)
    FROM child_nutrition_recipes cnr JOIN recipes r ON r.id = cnr.recipe_id
    WHERE cnr.child_nutrition_report_id = todayReport.ID

    UPDATE child_nutrition_reports
    SET calories = total_calories, protein = total_protein, fat = total_fat, carbohydrate = total_carbohydrate
    WHERE id = todayReport.ID
  COMMIT TRANSACTION

  RETURN HTTP 200 OK
END
```

---

## 3. Detail Resep & Bookmark

**nama file :**

- `internal/handlers/child_nutrition_handler.go`
- `internal/services/child_nutrition_service.go`
- `internal/repository/child_nutrition_repository.go`

**nama function :**

- `ChildNutritionHandler.GetRecipeDetail(c *gin.Context)`
- `ChildNutritionService.GetRecipeDetail(ctx context.Context, userID string, recipeID uuid.UUID)`
- `ChildNutritionRepository.GetRecipeDetail(ctx context.Context, recipeID uuid.UUID)`
- `ChildNutritionHandler.UpdateRecipeBookmarkStatus(c *gin.Context)`
- `ChildNutritionService.UpdateRecipeBookmarkStatus(ctx context.Context, userID string, recipeID uuid.UUID, isBookmarked bool)`
- `ChildNutritionRepository.UpdateRecipeBookmarkStatus(ctx context.Context, recipeID uuid.UUID, isBookmarked bool)`
- `ChildNutritionHandler.GetBookmarkedRecipes(c *gin.Context)`
- `ChildNutritionService.GetBookmarkedRecipes(ctx context.Context, userID string, childID uuid.UUID)`
- `ChildNutritionRepository.GetBookmarkedRecipes(ctx context.Context, childID uuid.UUID)`

**pseudocode :**

```text
START
  INPUT endpoint (GET /recipes/:recipe_id, PATCH /recipes/:recipe_id/bookmark, atau GET /children/:child_id/recipes/bookmarked) dan userID dari JWT context

  IF endpoint == GetRecipeDetail THEN
    VALIDASI akses userID terhadap pemilik recipeID
    QUERY detail resep dari tabel recipes beserta relasi main_ingredients, ingredients, recipe_spices, dan cooking_steps
    IF resep tidak ditemukan THEN
      RETURN error
      TERMINASI proses
    END IF

    RESOLVE URL publik R2 untuk foto utama resep, setiap bahan utama, dan setiap langkah memasak
    RETURN HTTP 200 OK dengan objek RecipeDetailResponse

  ELSE IF endpoint == UpdateRecipeBookmarkStatus THEN
    INPUT recipeID dan boolean isBookmarked
    VALIDASI akses userID terhadap pemilik recipeID
    UPDATE recipes SET is_bookmarked = isBookmarked WHERE id = recipeID
    IF gagal atau tidak ada baris terdampak THEN
      RETURN error
      TERMINASI proses
    END IF
    RETURN HTTP 200 OK

  ELSE IF endpoint == GetBookmarkedRecipes THEN
    INPUT childID dan VALIDASI akses userID terhadap childID
    QUERY seluruh resep milik childID (JOIN child_nutrition_recipes & child_nutrition_reports) WHERE is_bookmarked = true
    RESOLVE URL publik R2 untuk gambar setiap resep
    RETURN HTTP 200 OK dengan slice RecipeResponse
  END IF
END
```

---

## 4. Daftar Belanja & Riwayat Nutrisi

**nama file :**

- `internal/handlers/child_nutrition_handler.go`
- `internal/services/child_nutrition_service.go`
- `internal/repository/child_nutrition_repository.go`

**nama function :**

- `ChildNutritionHandler.GetDailyShopIngredients(c *gin.Context)`
- `ChildNutritionService.GetDailyShopIngredients(ctx context.Context, userID string, targetDate time.Time)`
- `ChildNutritionRepository.GetDailyShopByMother(ctx context.Context, motherProfileID uuid.UUID, targetDate time.Time)`
- `ChildNutritionRepository.GetDailyShopByCaregiver(ctx context.Context, caregiverProfileID uuid.UUID, targetDate time.Time)`
- `ChildNutritionHandler.GetTodayMenuShopping(c *gin.Context)`
- `ChildNutritionService.GetTodayMenuShopping(ctx context.Context, userID string, childID uuid.UUID, targetDate time.Time)`
- `ChildNutritionRepository.GetTodayMenuShopping(ctx context.Context, childID uuid.UUID, targetDate time.Time)`
- `ChildNutritionHandler.GetNutritionReportsByMonth(c *gin.Context)`
- `ChildNutritionService.GetNutritionReportsByMonth(ctx context.Context, userID string, childID uuid.UUID, month int, year int)`
- `ChildNutritionRepository.GetNutritionReportsByMonth(ctx context.Context, childID uuid.UUID, month, year int, beforeDate string)`
- `ChildNutritionHandler.GetReportMenuByID(c *gin.Context)`
- `ChildNutritionService.GetReportMenuByID(ctx context.Context, userID string, childID uuid.UUID, reportID uuid.UUID)`
- `ChildNutritionRepository.GetReportMenuByID(ctx context.Context, childID, reportID uuid.UUID)`

**pseudocode :**

```text
START
  INPUT endpoint dan userID dari JWT context

  // A. Daftar Belanja (Turunan Bahan dari Menu Aktif)
  IF endpoint == GetDailyShopIngredients THEN
    IF userID terdaftar di mother_profiles THEN
      QUERY bahan utama (priority = 1) dari menu aktif seluruh anak ibu pada targetDate (GetDailyShopByMother)
    ELSE IF userID terdaftar di caregiver_profiles THEN
      QUERY bahan utama (priority = 1) dari menu aktif anak asuh caregiver pada targetDate (GetDailyShopByCaregiver)
    ELSE
      RETURN repository.ErrForbidden (HTTP 403)
      TERMINASI proses
    END IF
    KELOMPOKKAN dan AGREGASI takaran bahan per laporan anak
    RETURN HTTP 200 OK dengan []DailyShopReport

  ELSE IF endpoint == GetTodayMenuShopping THEN
    VALIDASI akses childID dan HITUNG usia anak pada targetDate
    QUERY daftar belanja menu aktif anak pada targetDate dan AGREGASI satuan bahan yang sama
    IF menu belum tersedia dan usia di luar 6-60 bulan THEN
      SET MenuStatus = "outside_menu_age_range"
    END IF
    RETURN HTTP 200 OK dengan MenuShoppingResponse

  // B. Riwayat Nutrisi (Arsip Laporan Harian Sebelumnya)
  ELSE IF endpoint == GetNutritionReportsByMonth THEN
    VALIDASI akses childID, rentang month (1..12), dan year (>= 2000)
    TENTUKAN batas tanggal hari ini berdasarkan zona waktu Asia/Jakarta (YYYY-MM-DD)
    QUERY ringkasan child_nutrition_reports untuk childID pada (month, year) WHERE report_date < todayDateStr
    HITUNG status gizi harian untuk setiap laporan berdasarkan capaian >= 90% target makronutrisi
    RETURN HTTP 200 OK dengan []NutritionReportSummaryResponse

  ELSE IF endpoint == GetReportMenuByID THEN
    VALIDASI akses childID dan QUERY detail menu historis beserta daftar resep berdasarkan reportID
    HITUNG flag CanSkipDay dan RESOLVE URL publik R2 untuk gambar resep
    RETURN HTTP 200 OK dengan MenuResponse
  END IF
END
```
