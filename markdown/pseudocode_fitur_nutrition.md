# Pseudocode 4 Fitur Utama Modul Nutrition

Dokumen ini berisi pemetaan file, fungsi/method, serta pseudocode alur keseluruhan untuk empat fitur pada modul **Nutrition** (`lib/features/mother/nutrition/`) berdasarkan implementasi aktual codebase NusaGizi.

---

## 1. Generate / Skip / Reuse Menu

**nama file :**
- `menu_action_cubit.dart`
- `nutrition_today_cubit.dart`
- `shopping_list_cubit.dart`
- `caregiver_shopping_list_cubit.dart`
- `nutrition_repository_impl.dart`
- `child_nutrition_service.dart`

**nama function :**
- `MenuActionCubit.generateMenu()`
- `MenuActionCubit.skipTodayMenu(DateTime targetDate)`
- `MenuActionCubit.reuseRecipe({required String childId, required String sourceRecipeId})`
- `MenuActionCubit.resetState()`
- `ShoppingListCubit.clearCheckedItems()`
- `CaregiverShoppingListCubit.clearCheckedItems()`
- `NutritionTodayCubit.fetchNutritionToday(String childId)`
- `NutritionRepositoryImpl.generateMenu(DateTime date)`
- `NutritionRepositoryImpl.skipTodayMenu(DateTime targetDate)`
- `NutritionRepositoryImpl.reuseRecipe(String childId, String sourceRecipeId, DateTime date)`
- `ChildNutritionServiceImpl.generateMenu(DateTime date)`
- `ChildNutritionServiceImpl.skipTodayMenu(DateTime targetDate)`
- `ChildNutritionServiceImpl.reuseRecipe(String childId, String sourceRecipeId, DateTime date)`

**pseudocode :**
```text
START
  INPUT pilihan aksi menu (buat menu baru, lewati menu hari ini, atau gunakan ulang resep) beserta data anak atau resep jika diperlukan
  TAMPILKAN status pemrosesan kepada pengguna

  IF aksi == buat menu baru THEN
    KIRIM permintaan ke server untuk menyusun menu harian baru anak
  ELSE IF aksi == lewati menu hari ini THEN
    KIRIM permintaan ke server untuk menandai menu hari ini dilewati
  ELSE IF aksi == gunakan ulang resep THEN
    KIRIM permintaan ke server untuk menerapkan resep terpilih ke menu hari ini
  END IF

  IF proses di server gagal THEN
    TAMPILKAN pesan kesalahan kepada pengguna
    TERMINASI proses
  END IF

  BERSIHKAN daftar belanja yang sudah dicentang pada tampilan ibu dan pengasuh
  MUAT ulang data nutrisi serta menu harian terbaru untuk anak yang aktif
  PERBARUI tampilan antarmuka dengan menu yang baru
END
```

---

## 2. Pencatatan Porsi Makan

**nama file :**
- `recipe_completion_cubit.dart`
- `nutrition_today_cubit.dart`
- `nutrition_page.dart`
- `nutrition_repository_impl.dart`
- `child_nutrition_service.dart`

**nama function :**
- `RecipeCompletionCubit.updateCompletion(String recipeId, double portionsConsumed)`
- `NutritionRepositoryImpl.updateRecipeCompletion(String recipeId, double portionsConsumed, DateTime date)`
- `ChildNutritionServiceImpl.updateRecipeCompletion(String recipeId, double portionsConsumed, DateTime date)`
- `NutritionTodayCubit.fetchNutritionToday(String childId)`
- `NutritionRepositoryImpl.getNutritionToday(String childId, DateTime date)`
- `ChildNutritionServiceImpl.getNutritionToday(String childId, DateTime date)`

**pseudocode :**
```text
START
  INPUT identitas resep dan jumlah porsi makanan yang dikonsumsi anak
  TAMPILKAN indikator proses penyimpanan kepada pengguna

  KIRIM data porsi konsumsi beserta tanggal hari ini ke server untuk diperbarui
  IF penyimpanan di server gagal THEN
    TAMPILKAN pesan kesalahan kepada pengguna
    TERMINASI proses
  END IF

  AMBIL kembali ringkasan data nutrisi harian anak terbaru dari server
  PERBARUI tampilan capaian kalori, protein, lemak, karbohidrat, dan status gizi anak
END
```

---

## 3. Detail Resep & Bookmark

**nama file :**
- `recipe_detail_cubit.dart`
- `saved_recipe_cubit.dart`
- `nutrition_repository_impl.dart`
- `child_nutrition_service.dart`

**nama function :**
- `RecipeDetailCubit.fetchRecipeDetail(String recipeId)`
- `RecipeDetailCubit.toggleBookmark()`
- `RecipeDetailCubit.close()`
- `SavedRecipeCubit.fetchSavedRecipes(String childId)`
- `SavedRecipeCubit.removeBookmark(String recipeId)`
- `NutritionRepositoryImpl.getRecipeDetail(String recipeId)`
- `NutritionRepositoryImpl.updateBookmarkRecipe(String recipeId, bool isBookmarked)`
- `NutritionRepositoryImpl.getBookmarkedRecipes(String childId)`
- `ChildNutritionServiceImpl.getRecipeDetail(String recipeId)`
- `ChildNutritionServiceImpl.updateBookmarkRecipe(String recipeId, bool isBookmarked)`
- `ChildNutritionServiceImpl.getBookmarkedRecipes(String childId)`

**pseudocode :**
```text
START
  INPUT identitas resep yang dipilih pengguna
  TAMPILKAN indikator pemuatan lalu ambil rincian lengkap resep dari server
  IF gagal mengambil data THEN
    TAMPILKAN pesan kesalahan kepada pengguna
    TERMINASI proses
  END IF
  TAMPILKAN informasi bahan, takaran, langkah memasak, dan kandungan gizi resep

  IF pengguna menekan tombol bookmark THEN
    SIMPAN kondisi awal resep sebagai cadangan dan ubah status bookmark langsung di layar
    TUNDA pengiriman selama jeda singkat untuk menghindari permintaan berulang terlalu cepat
    KIRIM pembaruan status bookmark ke server
    IF pengiriman gagal THEN
      KEMBALIKAN tampilan status bookmark ke kondisi awal dan tampilkan pesan gagal
    ELSE
      PERBARUI status bookmark berhasil disimpan
    END IF
  END IF

  IF pengguna membuka daftar resep tersimpan THEN
    AMBIL daftar resep favorit anak dari server dan tampilkan ke pengguna
    IF pengguna menghapus resep dari daftar tersimpan THEN
      HAPUS resep dari tampilan secara langsung lalu kirim pembaruan ke server
      IF gagal THEN
        KEMBALIKAN resep ke daftar tampilan
      END IF
    END IF
  END IF
END
```

---

## 4. Daftar Belanja & Riwayat Nutrisi

**nama file :**
- `shopping_list_cubit.dart`
- `nutrition_history_cubit.dart`
- `daily_menu_cubit.dart`
- `nutrition_repository_impl.dart`
- `child_nutrition_service.dart`

**nama function :**
- `ShoppingListCubit.fetchDailyShop()`
- `ShoppingListCubit.toggleItemCheck(String itemName)`
- `ShoppingListCubit.swapIngredient(String reportId, List<ShoppingItemEntity> items, String selectedSubstituteName)`
- `NutritionHistoryCubit.fetchReports(String childId, int month, int year)`
- `DailyMenuCubit.fetchReportMenu(String childId, String reportId)`
- `NutritionRepositoryImpl.getDailyShop(DateTime date)`
- `NutritionRepositoryImpl.swapIngredient(List<SwapIngredientRequestEntity> requests)`
- `NutritionRepositoryImpl.getNutritionReports(String childId, int month, int year)`
- `NutritionRepositoryImpl.getReportMenuById(String childId, String reportId)`
- `ChildNutritionServiceImpl.getDailyShop(DateTime date)`
- `ChildNutritionServiceImpl.swapIngredient(List<SwapIngredientRequestModel> requests)`
- `ChildNutritionServiceImpl.getNutritionReports(String childId, int month, int year)`
- `ChildNutritionServiceImpl.getReportMenuById(String childId, String reportId)`

**pseudocode :**
```text
START
  // Alur Daftar Belanja & Tukar Bahan
  AMBIL daftar belanja harian dari server dan pertahankan status item yang sudah dicentang pengguna
  TAMPILKAN daftar bahan belanja yang dikelompokkan berdasarkan menu anak

  IF pengguna mencentang atau membatalkan centang item belanja THEN
    SIMPAN perubahan status centang secara lokal di perangkat
  END IF

  IF pengguna memilih menukar bahan dengan bahan pengganti THEN
    CARI kecocokan bahan pengganti pada setiap resep yang berada dalam laporan menu yang sama
    IF tidak ditemukan bahan pengganti yang cocok THEN
      TAMPILKAN pesan bahwa bahan tidak dapat diproses
    ELSE
      KIRIM permintaan perubahan prioritas bahan ke server
      IF berhasil THEN
        TAMPILKAN notifikasi keberhasilan pertukaran bahan
      ELSE
        TAMPILKAN pesan kesalahan kepada pengguna
      END IF
    END IF
  END IF

  // Alur Riwayat Nutrisi & Menu Historis
  INPUT identitas anak, bulan, dan tahun yang ingin dilihat
  AMBIL daftar ringkasan laporan nutrisi bulanan dari server dan tampilkan ke pengguna
  IF pengguna memilih salah satu laporan riwayat THEN
    AMBIL detail menu harian pada laporan tersebut dari server dan tampilkan ke pengguna
  END IF
END
```
