package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
	_ "time/tzdata"

	"nusagizi_be/internal/auth"
	"nusagizi_be/internal/auth/auth0client"
	"nusagizi_be/internal/config"
	"nusagizi_be/internal/database"
	"nusagizi_be/internal/handlers"
	"nusagizi_be/internal/infrastructure/storage/r2"
	"nusagizi_be/internal/middleware"
	"nusagizi_be/internal/pusher"
	"nusagizi_be/internal/repository"
	"nusagizi_be/internal/scheduler"
	"nusagizi_be/internal/services"

	"github.com/auth0/go-jwt-middleware/v3/validator"
	"github.com/gin-gonic/gin"
	"github.com/jackc/pgx/v5/pgxpool"
)

func main() {
	// 1. Load config
	var cfg *config.Config
	var err error
	cfg, err = config.Load()
	if err != nil {
		log.Fatal("Failed to load configuration:", err)
	}

	// 2. Connect to DB
	var pool *pgxpool.Pool
	pool, err = database.Connect(cfg.DatabaseURL)
	if err != nil {
		log.Fatal("Failed to connect to database:", err)
	}
	defer pool.Close()

	// 3. JWT validator & Auth0 IDTokenVerifier
	jwtValidator, idTokenVerifier, err := initAuthComponents(context.Background(), cfg)
	if err != nil {
		log.Fatal("Failed to initialize auth components:", err)
	}

	// 4. JWT middleware initialization
	jwtMiddleware, err := middleware.NewMiddleware(jwtValidator)
	if err != nil {
		log.Fatal("Failed to create JWT middleware:", err)
	}

	managementClient := auth0client.NewManagementClient(cfg.Auth0Domain, cfg.M2MClientID, cfg.M2MClientSecret)

	// Cloudflare R2 Client Init
	r2Client, err := r2.New(context.Background(),
		cfg.R2AccountID, cfg.R2AccessKeyID, cfg.R2SecretAccessKey, cfg.R2Bucket,
	)
	if err != nil {
		log.Fatal("Failed to connect to R2:", err)
	}

	// 5. DI Wiring: Repositories -> Services -> Handlers

	// Repositories
	userRepo := repository.NewUserRepository(pool)
	motherRepo := repository.NewMotherProfileRepository(pool)
	childRepo := repository.NewChildRepository(pool)
	caregiverRepo := repository.NewCaregiverRepository(pool)
	childDevRepo := repository.NewChildDevelopmentRepository(pool)
	menuRepo := repository.NewMenuRepository(pool)
	childNutriRepo := repository.NewChildNutritionRepository(pool)
	childGrowthRepo := repository.NewChildGrowthRepository(pool)
	dashboardRepo := repository.NewDashboardRepository(pool)
	medicalRepo := repository.NewMedicalRepository(pool)
	photosContactsRepo := repository.NewPhotosContactsRepository(pool)
	notificationRepo := repository.NewNotificationRepository(pool)
	checkinRepo := repository.NewCheckinRepository(pool)
	alarmRepo := repository.NewAlarmRepository(pool)

	// Services
	emailOTPSvc := services.NewEmailOTPService(idTokenVerifier, managementClient)
	imageSvc := services.NewImageService(r2Client, motherRepo, childRepo, caregiverRepo, photosContactsRepo)
	userSvc := services.NewUserService(userRepo, motherRepo, caregiverRepo, cfg.R2PublicURL)
	childDevSvc := services.NewChildDevelopmentService(childDevRepo, childRepo, motherRepo, cfg.R2PublicURL)
	pusherClient := pusher.NewClient(cfg.OneSignalAppID, cfg.OneSignalAPIKey)
	notificationSvc := services.NewNotificationService(notificationRepo, motherRepo, pusherClient)
	menuSvc := services.NewMenuService(cfg, menuRepo, motherRepo, childRepo, childNutriRepo, medicalRepo, notificationSvc)
	childNutriSvc := services.NewChildNutritionService(cfg, childNutriRepo, childRepo, motherRepo, caregiverRepo, medicalRepo, cfg.R2PublicURL)
	childGrowthSvc := services.NewChildGrowthService(childGrowthRepo, childRepo, motherRepo)
	caregiverSvc := services.NewCaregiverService(caregiverRepo, motherRepo)
	dashboardSvc := services.NewDashboardService(dashboardRepo, motherRepo, cfg.R2PublicURL)
	medicalSvc := services.NewMedicalService(medicalRepo, motherRepo, childRepo, menuSvc)
	photosContactsSvc := services.NewPhotosContactsService(photosContactsRepo, motherRepo, childRepo, caregiverRepo, cfg.R2PublicURL)
	checkinSvc := services.NewCheckinService(checkinRepo, caregiverRepo)
	alarmSvc := services.NewAlarmService(alarmRepo, motherRepo)
	childSvc := services.NewChildService(childRepo, motherRepo, caregiverRepo, menuSvc, cfg.R2PublicURL)

	// Scheduler (depends purely on services)
	cronScheduler, err := scheduler.New(menuSvc, notificationSvc)
	if err != nil {
		log.Fatal("Failed to create cron scheduler:", err)
	}
	cronScheduler.Start()

	// Handlers
	emailOTPHandler := handlers.NewConfirmEmailHandler(emailOTPSvc)
	onboardHandler := handlers.NewOnboardingHandler(userRepo, cfg)
	imageHandler := handlers.NewImageHandler(imageSvc)
	userHandler := handlers.NewUserHandler(userSvc)
	childHandler := handlers.NewChildHandler(childSvc)
	childDevHandler := handlers.NewChildDevelopmentHandler(childDevSvc)
	menuHandler := handlers.NewMenuHandler(menuSvc)
	childNutriHandler := handlers.NewChildNutritionHandler(childNutriSvc, menuSvc, notificationSvc)
	childGrowthHandler := handlers.NewChildGrowthHandler(childGrowthSvc)
	caregiverHandler := handlers.NewCaregiverHandler(caregiverSvc)
	dashboardHandler := handlers.NewDashboardHandler(dashboardSvc)
	medicalHandler := handlers.NewMedicalHandler(medicalSvc)
	photosContactsHandler := handlers.NewPhotosContactsHandler(photosContactsSvc, notificationSvc)
	notificationHandler := handlers.NewNotificationHandler(notificationSvc)
	checkinHandler := handlers.NewCheckinHandler(checkinSvc)
	alarmHandler := handlers.NewAlarmHandler(alarmSvc)

	// 6. Setup Gin
	var router *gin.Engine = gin.Default()
	router.SetTrustedProxies(nil)

	// 7. Public routes
	router.GET("/", func(c *gin.Context) {
		c.JSON(200, gin.H{
			"message":  "NusaGizi API is running!",
			"status":   "success",
			"database": "connected",
		})
	})
	router.POST("/confirm-email", emailOTPHandler.Handle)

	// 8. Protected routes (require valid Auth0 JWT)
	protected := router.Group("/")
	protected.Use(middleware.GinMiddleware(jwtMiddleware, userRepo))
	{
		// Legacy — onboarding sets role in Auth0 + DB
		protected.POST("/onboarding", onboardHandler.Handle)

		// Modul 1: Auth & User Profile
		protected.GET("/user", userHandler.GetUserProfile)
		protected.PATCH("/user", userHandler.UpdateUserProfile)
		protected.DELETE("/user", userHandler.DeleteUserProfile)

		protected.POST("/mother-profiles", userHandler.CreateMotherProfile)
		protected.GET("/mother-profiles", userHandler.GetMotherProfile)

		protected.POST("/caregiver-profiles", userHandler.CreateCaregiverProfile)
		protected.GET("/caregiver-profiles", userHandler.GetCaregiverProfile)

		// Modul: Meal Alarm
		protected.GET("/profile/alarms", alarmHandler.GetAlarms)
		protected.PATCH("/profile/alarms/:meal_time", alarmHandler.ToggleAlarm)

		// Modul 1.5: Upload Photo (R2)
		protected.POST("/images/presign-upload", imageHandler.PresignUpload)
		protected.POST("/images/confirm", imageHandler.Confirm)

		// Modul 11: Checkin
		protected.POST("/checkin/generate", checkinHandler.Generate)
		protected.POST("/checkin/validate", checkinHandler.Validate)

		// Modul 2: Child Profile
		protected.POST("/children", childHandler.CreateChildProfile)
		protected.GET("/children", childHandler.GetListChild)
		protected.GET("/children/:child_id", childHandler.GetChild)
		protected.PATCH("/children/:child_id", childHandler.UpdateChildProfile)
		protected.DELETE("/children/:child_id", childHandler.DeleteChildProfile)
		protected.GET("/children/:child_id/profile", childHandler.GetChildProfile)

		// Modul 3: Child Growth
		protected.GET("/children/:child_id/growth-reports/latest", childGrowthHandler.GetLatestGrowthReport)
		protected.GET("/children/:child_id/growth-analyses", childGrowthHandler.GetGrowthAnalyses)
		protected.GET("/children/:child_id/growth-reports", childGrowthHandler.GetGrowthReports)
		protected.POST("/children/:child_id/growth-reports", childGrowthHandler.CreateGrowthReport)
		protected.PATCH("/growth-reports/:child_growth_report_id", childGrowthHandler.UpdateGrowthReport)
		protected.DELETE("/growth-reports/:child_growth_report_id", childGrowthHandler.DeleteGrowthReport)

		// Modul 4: Child Development (KPSP)
		protected.GET("/children/:child_id/development-reports/latest", childDevHandler.GetLatestDevelopmentReport)
		protected.GET("/children/:child_id/development-reports", childDevHandler.GetDevelopmentReports)
		protected.GET("/development-reports/:child_development_report_id", childDevHandler.GetDevelopmentReportByID)
		protected.GET("/assessment-kpsp-questions", childDevHandler.GetKPSPQuestions)
		protected.POST("/children/:child_id/development-reports", childDevHandler.CreateDevelopmentReport)
		protected.PATCH("/children/:child_id/development-reports/:child_development_report_id", childDevHandler.UpdateDevelopmentReport)
		protected.GET("/checklist-milestone-tasks", childDevHandler.GetChecklistMilestoneTasks)
		protected.GET("/children/:child_id/development-reports/:report_id/recommendations", childDevHandler.GetRecommendations)
		protected.PATCH("/children/:child_id/checklist-milestone-progress", childDevHandler.UpdateChecklistMilestone)
		protected.DELETE("/development-reports/:child_development_report_id", childDevHandler.DeleteDevelopmentReport)

		// Modul 5: Child Nutrition & Menu
		protected.GET("/children/:child_id/nutrition/today", childNutriHandler.GetTodayNutritionReport)
		protected.POST("/children/:child_id/nutrition/reuse-recipe", childNutriHandler.ReuseRecipe)
		protected.GET("/children/:child_id/nutrition-reports/:report_id", childNutriHandler.GetReportMenuByID)
		protected.PATCH("/recipes/:recipe_id/complete", childNutriHandler.UpdateRecipeCompleteStatus)
		protected.PATCH("/recipes/:recipe_id/bookmark", childNutriHandler.UpdateRecipeBookmarkStatus)
		protected.GET("/recipes/:recipe_id", childNutriHandler.GetRecipeDetail)
		protected.PATCH("/recipes/main-ingredients/priority", childNutriHandler.SwapMainIngredientPriority)
		protected.GET("/children/:child_id/recipes/bookmarked", childNutriHandler.GetBookmarkedRecipes)
		protected.GET("/children/:child_id/nutrition-reports", childNutriHandler.GetNutritionReportsByMonth)
		protected.GET("/menu/daily-shop", childNutriHandler.GetDailyShopIngredients)
		protected.GET("/children/:child_id/nutrition-reports/today/shopping", childNutriHandler.GetTodayMenuShopping)
		protected.POST("/menu/generate/from-child", menuHandler.GenerateFromChild)
		protected.POST("/menu/skip-today", childNutriHandler.SkipMenuToday)

		// Modul 6: Photos & Contacts
		protected.GET("/mother-profiles/contacts", photosContactsHandler.GetContacts)
		protected.POST("/mother-profiles/contacts", photosContactsHandler.AddContact)
		protected.DELETE("/contacts/:contact_id", photosContactsHandler.DeleteContact)
		protected.GET("/mother-profiles/child-photos", photosContactsHandler.GetMotherChildPhotos)
		protected.GET("/contacts/:contact_id/child-photos", photosContactsHandler.GetContactChildPhotos)
		protected.GET("/mother-profiles/child-photos/all", photosContactsHandler.GetAllChildPhotos)
		protected.GET("/child-photos/:child_photo_id", photosContactsHandler.GetPhotoDetail)
		protected.POST("/children/:child_id/photos/mother", photosContactsHandler.AddPhotoMother)
		protected.POST("/children/:child_id/photos/caregiver", photosContactsHandler.AddPhotoCaregiver)
		protected.PATCH("/children/:child_id/photos/:child_photo_id", photosContactsHandler.UpdatePhoto)
		protected.DELETE("/child-photos/:child_photo_id", photosContactsHandler.DeletePhoto)

		// Modul 7: Caregiver
		protected.GET("/mother-profiles/caregiver-engagements", caregiverHandler.GetCaregiverEngagements)
		protected.GET("/mother-profiles/caregiver-engagements/revoked", caregiverHandler.GetCaregiverEngagementsRevoked)
		protected.DELETE("/caregiver-engagements/:caregiver_engagement_id", caregiverHandler.DeleteCaregiverEngagement)

		// Modul 8: Medical
		protected.GET("/medical-notes", medicalHandler.GetMedicalNotes)
		protected.GET("/medical-notes/:medical_note_id", medicalHandler.GetMedicalNoteDetail)
		protected.POST("/medical-notes", medicalHandler.CreateMedicalNote)
		protected.PATCH("/medical-notes/:medical_note_id", medicalHandler.UpdateMedicalNote)
		protected.DELETE("/medical-notes/:medical_note_id", medicalHandler.DeleteMedicalNote)

		// Modul 9: Dashboard
		protected.GET("/dashboard/children", dashboardHandler.GetDashboardSummary)

		// Modul 10: Notifications
		protected.GET("/notifications", notificationHandler.GetNotifications)
		protected.GET("/notifications/latest", notificationHandler.GetLatestNotification)
	}

	// 9. HTTP Server & Graceful Shutdown
	srv := &http.Server{
		Addr:         ":" + cfg.Port,
		Handler:      router,
		ReadTimeout:  15 * time.Second,
		WriteTimeout: 15 * time.Second,
		IdleTimeout:  60 * time.Second,
	}

	serverError := make(chan error, 1)
	go func() {
		log.Printf("NusaGizi API server listening on port %s", cfg.Port)
		if err := srv.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
			serverError <- err
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)

	select {
	case err := <-serverError:
		log.Printf("Server error: %v", err)
	case sig := <-stop:
		log.Printf("Received shutdown signal: %v", sig)
	}

	log.Println("Shutting down server gracefully...")

	// Stop scheduler first so no new cron jobs run during shutdown
	cronScheduler.Stop()

	shutdownCtx, shutdownCancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer shutdownCancel()

	if err := srv.Shutdown(shutdownCtx); err != nil {
		log.Printf("Server forced to shutdown: %v", err)
		return
	}

	log.Println("Server exited properly")
}

func initAuthComponents(ctx context.Context, cfg *config.Config) (*validator.Validator, *auth0client.IDTokenVerifier, error) {
	loadTestAuth, err := cfg.ValidateLoadTestAuth()
	if err != nil {
		return nil, nil, err
	}

	if loadTestAuth {
		log.Println("WARNING: Load test JWT auth mode enabled (local RSA public key; Auth0 JWKS & IDTokenVerifier disabled)")
		jwtValidator, err := auth.NewValidatorWithPublicKeyB64(cfg.Auth0Domain, cfg.Auth0Audience, cfg.LoadTestPublicKeyB64)
		if err != nil {
			return nil, nil, fmt.Errorf("create load test JWT validator: %w", err)
		}
		return jwtValidator, nil, nil
	}

	jwtValidator, err := auth.NewValidator(cfg.Auth0Domain, cfg.Auth0Audience)
	if err != nil {
		return nil, nil, fmt.Errorf("create JWT validator: %w", err)
	}

	idTokenVerifier, err := auth0client.NewIDTokenVerifier(ctx, cfg.Auth0Domain, cfg.Auth0ClientID)
	if err != nil {
		return nil, nil, fmt.Errorf("create IDTokenVerifier: %w", err)
	}

	return jwtValidator, idTokenVerifier, nil
}
