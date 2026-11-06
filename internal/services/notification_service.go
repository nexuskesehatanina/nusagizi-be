package services

import (
	"context"
	"fmt"
	"log/slog"
	"time"

	"nusagizi_be/internal/models"
	"nusagizi_be/internal/models/menu"
	"nusagizi_be/internal/models/notification"
	"nusagizi_be/internal/pusher"
	"nusagizi_be/internal/repository"

	"github.com/google/uuid"
)

type NotificationService struct {
	repo         *repository.NotificationRepository
	motherRepo   *repository.MotherProfileRepository
	pusherClient *pusher.Client
}

func NewNotificationService(
	repo *repository.NotificationRepository,
	motherRepo *repository.MotherProfileRepository,
	pusherClient *pusher.Client,
) *NotificationService {
	return &NotificationService{
		repo:         repo,
		motherRepo:   motherRepo,
		pusherClient: pusherClient,
	}
}

// GetNotifications returns all in-app notifications for a user (Endpoint: 62).
func (s *NotificationService) GetNotifications(ctx context.Context, authUserID string) ([]notification.NotificationResponse, error) {
	return s.repo.GetNotifications(ctx, authUserID)
}

// GetLatestNotification returns the most recent in-app notification for a user (Endpoint: 63).
func (s *NotificationService) GetLatestNotification(ctx context.Context, userID string) (*notification.NotificationResponse, error) {
	return s.repo.GetLatestNotification(ctx, userID)
}

// ─────────────────────────────── Cron Notifications ───────────────────────────────

// RemindNoPhoto sends a push notification and records an in-app notification for each child without a photo today
// to both mothers and linked active caregivers.
func (s *NotificationService) RemindNoPhoto(ctx context.Context) error {
	wib, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		wib = time.FixedZone("WIB", 7*3600)
	}
	nowWIB := time.Now().In(wib)
	startOfDayWIB := time.Date(nowWIB.Year(), nowWIB.Month(), nowWIB.Day(), 0, 0, 0, 0, wib)
	endOfDayWIB := startOfDayWIB.AddDate(0, 0, 1)

	title := "📸 Foto Makan Belum Ada!"
	notifType := "photo_activity"

	// 1. Process Mothers
	candidates, err := s.repo.UsersWithoutPhotoToday(ctx, startOfDayWIB.UTC(), endOfDayWIB.UTC())
	if err != nil {
		slog.ErrorContext(ctx, "failed to get mothers without photo today", "error", err)
	} else {
		for _, c := range candidates {
			body := c.ChildName + " belum punya foto makan hari ini. Yuk abadikan menunya!"

			// Simpan ke database notifications (inbox)
			if err := s.repo.CreateNotification(ctx, c.UserID, title, body, notifType); err != nil {
				slog.ErrorContext(ctx, "failed to create in-app notification for remind_no_photo",
					"user_id", c.UserID, "child_id", c.ChildID, "error", err)
			}

			// Kirim push via OneSignal
			if s.pusherClient != nil {
				if err := s.pusherClient.Send(ctx, []string{c.UserID}, models.Notif{
					Type:  notifType,
					Title: title,
					Body:  body,
					Extra: map[string]string{
						"page":     "social_mother_page",
						"child_id": c.ChildID,
					},
				}); err != nil {
					slog.ErrorContext(ctx, "failed to send push notification for remind_no_photo",
						"user_id", c.UserID, "child_id", c.ChildID, "error", err)
				}
			}
		}
	}

	// 2. Process Caregivers
	cgCandidates, err := s.repo.CaregiversWithoutPhotoToday(ctx, startOfDayWIB.UTC(), endOfDayWIB.UTC())
	if err != nil {
		slog.ErrorContext(ctx, "failed to get caregivers without photo today", "error", err)
		return err
	}

	for _, c := range cgCandidates {
		body := c.ChildName + " belum punya foto makan hari ini. Yuk bantu abadikan menunya!"

		// Simpan ke database notifications (inbox pengasuh)
		if err := s.repo.CreateNotification(ctx, c.UserID, title, body, notifType); err != nil {
			slog.ErrorContext(ctx, "failed to create in-app notification for remind_no_photo caregiver",
				"user_id", c.UserID, "child_id", c.ChildID, "error", err)
		}

		// Kirim push via OneSignal (mengarahkan ke social_caregiver_page)
		if s.pusherClient != nil {
			if err := s.pusherClient.Send(ctx, []string{c.UserID}, models.Notif{
				Type:  notifType,
				Title: title,
				Body:  body,
				Extra: map[string]string{
					"page":     "social_caregiver_page",
					"child_id": c.ChildID,
				},
			}); err != nil {
				slog.ErrorContext(ctx, "failed to send push notification for remind_no_photo caregiver",
					"user_id", c.UserID, "child_id", c.ChildID, "error", err)
			}
		}
	}

	return nil
}

// RemindNoGrowth sends a push notification and records an in-app notification for each child without growth measurement this month.
func (s *NotificationService) RemindNoGrowth(ctx context.Context) error {
	wib, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		wib = time.FixedZone("WIB", 7*3600)
	}
	nowWIB := time.Now().In(wib)
	startOfMonthWIB := time.Date(nowWIB.Year(), nowWIB.Month(), 1, 0, 0, 0, 0, wib)
	endOfMonthWIB := startOfMonthWIB.AddDate(0, 1, 0)

	candidates, err := s.repo.ParentsWithoutGrowthThisMonth(ctx, startOfMonthWIB, endOfMonthWIB)
	if err != nil || len(candidates) == 0 {
		return err
	}

	title := "📏 Catat Tumbuh Kembang Yuk!"
	notifType := "growth_reminder"

	for _, c := range candidates {
		body := "Data pertumbuhan " + c.ChildName + " bulan ini belum diisi. Segera catat ya, Bunda!"

		// 1. Simpan ke database notifications (inbox)
		if err := s.repo.CreateNotification(ctx, c.UserID, title, body, notifType); err != nil {
			slog.ErrorContext(ctx, "failed to create in-app notification for remind_no_growth",
				"user_id", c.UserID, "child_id", c.ChildID, "error", err)
		}

		// 2. Kirim push via OneSignal
		if s.pusherClient != nil {
			if err := s.pusherClient.Send(ctx, []string{c.UserID}, models.Notif{
				Type:  notifType,
				Title: title,
				Body:  body,
				Extra: map[string]string{
					"page":     "growth_page",
					"child_id": c.ChildID,
				},
			}); err != nil {
				slog.ErrorContext(ctx, "failed to send push notification for remind_no_growth",
					"user_id", c.UserID, "child_id", c.ChildID, "error", err)
			}
		}
	}
	return nil
}

// RemindNoKPSP sends a push notification and records an in-app notification for each child due for KPSP screening.
func (s *NotificationService) RemindNoKPSP(ctx context.Context) error {
	wib, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		wib = time.FixedZone("WIB", 7*3600)
	}
	nowWIB := time.Now().In(wib)
	todayWIB := time.Date(nowWIB.Year(), nowWIB.Month(), nowWIB.Day(), 0, 0, 0, 0, wib)

	candidates, err := s.repo.ParentsDueForKPSP(ctx, todayWIB)
	if err != nil || len(candidates) == 0 {
		return err
	}

	title := "🌟 Waktunya Screening KPSP!"
	notifType := "development_reminder"

	for _, c := range candidates {
		body := "Sudah waktunya cek perkembangan " + c.ChildName + ". Yuk lakukan pemeriksaan sekarang!"

		// 1. Simpan ke database notifications (inbox)
		if err := s.repo.CreateNotification(ctx, c.UserID, title, body, notifType); err != nil {
			slog.ErrorContext(ctx, "failed to create in-app notification for remind_no_kpsp",
				"user_id", c.UserID, "child_id", c.ChildID, "error", err)
		}

		// 2. Kirim push via OneSignal
		if s.pusherClient != nil {
			if err := s.pusherClient.Send(ctx, []string{c.UserID}, models.Notif{
				Type:  notifType,
				Title: title,
				Body:  body,
				Extra: map[string]string{
					"page":     "development_page",
					"child_id": c.ChildID,
				},
			}); err != nil {
				slog.ErrorContext(ctx, "failed to send push notification for remind_no_kpsp",
					"user_id", c.UserID, "child_id", c.ChildID, "error", err)
			}
		}
	}
	return nil
}

// RemindMealAlarm sends a push notification and records an in-app notification for all mothers and linked active caregivers with an active alarm for the specified meal time.
func (s *NotificationService) RemindMealAlarm(ctx context.Context, mealTime string) error {
	notifType := "meal_reminder"

	// 1. Process Mothers
	motherUserIDs, err := s.repo.GetActiveMothersByMealTime(ctx, mealTime)
	if err != nil {
		slog.ErrorContext(ctx, "failed to get active mothers for meal alarm", "meal_time", mealTime, "error", err)
	} else if len(motherUserIDs) > 0 {
		var title, body string
		switch mealTime {
		case "breakfast":
			title = "🍳 Waktunya Sarapan!"
			body = "Yuk Bunda, siapkan sarapan lezat dan bernutrisi untuk si kecil pagi ini."
		case "morning_snack":
			title = "🍎 Waktunya Snack Pagi!"
			body = "Saatnya camilan sehat untuk menjaga energi si kecil tetap aktif."
		case "lunch":
			title = "🍲 Waktunya Makan Siang!"
			body = "Waktunya makan siang bergizi untuk dukung tumbuh kembang si kecil."
		case "afternoon_snack":
			title = "🍌 Waktunya Snack Sore!"
			body = "Yuk berikan selingan sore bernutrisi sebelum waktu makan malam tiba."
		case "dinner":
			title = "🌙 Waktunya Makan Malam!"
			body = "Lengkapi kebutuhan nutrisi si kecil hari ini dengan makan malam sehat."
		default:
			title = "🍽️ Waktunya Makan!"
			body = "Yuk Bunda, siapkan makanan sehat bernutrisi untuk si kecil."
		}

		for _, userID := range motherUserIDs {
			// Simpan ke database notifications (inbox)
			if err := s.repo.CreateNotification(ctx, userID, title, body, notifType); err != nil {
				slog.ErrorContext(ctx, "failed to create in-app notification for meal_reminder",
					"user_id", userID, "meal_time", mealTime, "error", err)
			}

			// Kirim push via OneSignal
			if s.pusherClient != nil {
				if err := s.pusherClient.Send(ctx, []string{userID}, models.Notif{
					Type:  notifType,
					Title: title,
					Body:  body,
					Extra: map[string]string{
						"page":      "nutrition_page",
						"meal_time": mealTime,
					},
				}); err != nil {
					slog.ErrorContext(ctx, "failed to send push notification for meal_reminder",
						"user_id", userID, "meal_time", mealTime, "error", err)
				}
			}
		}
	}

	// 2. Process Caregivers
	cgUserIDs, err := s.repo.GetActiveCaregiversByMealTime(ctx, mealTime)
	if err != nil {
		slog.ErrorContext(ctx, "failed to get active caregivers for meal alarm", "meal_time", mealTime, "error", err)
	} else if len(cgUserIDs) > 0 {
		var cgTitle, cgBody string
		switch mealTime {
		case "breakfast":
			cgTitle = "🍳 Waktunya Sarapan si Kecil!"
			cgBody = "Halo Kak, yuk siapkan atau temani si kecil sarapan bernutrisi pagi ini."
		case "morning_snack":
			cgTitle = "🍎 Waktunya Snack Pagi si Kecil!"
			cgBody = "Saatnya camilan sehat untuk menjaga energi si kecil tetap aktif."
		case "lunch":
			cgTitle = "🍲 Waktunya Makan Siang si Kecil!"
			cgBody = "Waktunya makan siang bergizi untuk dukung tumbuh kembang si kecil."
		case "afternoon_snack":
			cgTitle = "🍌 Waktunya Snack Sore si Kecil!"
			cgBody = "Yuk dampingi si kecil menikmati selingan sore sebelum waktu makan malam."
		case "dinner":
			cgTitle = "🌙 Waktunya Makan Malam si Kecil!"
			cgBody = "Lengkapi kebutuhan nutrisi si kecil hari ini dengan makan malam sehat."
		default:
			cgTitle = "🍽️ Waktunya Makan si Kecil!"
			cgBody = "Yuk siapkan dan dampingi waktu makan sehat bernutrisi untuk si kecil."
		}

		for _, userID := range cgUserIDs {
			// Simpan ke database notifications (inbox pengasuh)
			if err := s.repo.CreateNotification(ctx, userID, cgTitle, cgBody, notifType); err != nil {
				slog.ErrorContext(ctx, "failed to create in-app notification for caregiver meal_reminder",
					"user_id", userID, "meal_time", mealTime, "error", err)
			}

			// Kirim push via OneSignal (mengarahkan ke home_caregiver_page)
			if s.pusherClient != nil {
				if err := s.pusherClient.Send(ctx, []string{userID}, models.Notif{
					Type:  notifType,
					Title: cgTitle,
					Body:  cgBody,
					Extra: map[string]string{
						"page":      "home_caregiver_page",
						"meal_time": mealTime,
					},
				}); err != nil {
					slog.ErrorContext(ctx, "failed to send push notification for caregiver meal_reminder",
						"user_id", userID, "meal_time", mealTime, "error", err)
				}
			}
		}
	}
	return nil
}

// ─────────────────────────────── Event Notifications ───────────────────────────────

// NotifyCaregiversWeeklyMenuGenerated sends in-app and push notifications only to active caregivers linked to the mother.
// It is used by manual menu generation.
func (s *NotificationService) NotifyCaregiversWeeklyMenuGenerated(ctx context.Context, motherUserID string) error {

	notifType := "new_menu_reminder"

	motherProfileID, err := s.motherRepo.GetByUserID(ctx, motherUserID)
	if err != nil {
		slog.ErrorContext(ctx, "failed to get mother profile for weekly menu notification",
			"user_id", motherUserID, "error", err)
		return nil
	}

	caregiverIDs, err := s.motherRepo.GetCaregiverUserIDsByMotherProfileID(ctx, motherProfileID)
	if err != nil {
		slog.ErrorContext(ctx, "failed to get caregiver user IDs for weekly menu notification",
			"mother_profile_id", motherProfileID, "error", err)
		return err
	}
	if len(caregiverIDs) == 0 {
		return nil
	}

	cgTitle := "📋 Menu Baru Si Kecil Siap!"
	cgBody := "Orang tua telah membuat menu makanan baru untuk si kecil. Yuk pantau dan dampingi waktu makannya!"

	for _, cgID := range caregiverIDs {
		// Save to caregiver notifications
		if err := s.repo.CreateNotification(ctx, cgID, cgTitle, cgBody, notifType); err != nil {
			slog.ErrorContext(ctx, "failed to create in-app notification for weekly menu caregiver",
				"user_id", cgID, "error", err)
		}
	}

	// Send push via OneSignal (mengarahkan ke home_caregiver_page)
	if s.pusherClient != nil {
		if err := s.pusherClient.Send(ctx, caregiverIDs, models.Notif{
			Type:  notifType,
			Title: cgTitle,
			Body:  cgBody,
			Extra: map[string]string{
				"page": "home_caregiver_page",
			},
		}); err != nil {
			slog.ErrorContext(ctx, "failed to send push notification for weekly menu caregiver",
				"mother_user_id", motherUserID, "error", err)
		}
	}

	return nil
}

// NotifyWeeklyMenuGeneratedAsync sends in-app and push notifications to mother and linked active caregivers.
// It is called after automatic menu generation succeeds.
func (s *NotificationService) NotifyWeeklyMenuGeneratedAsync(motherUserID string) {
	if s == nil || s.repo == nil {
		return
	}

	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()

		title := "📋 Menu Minggu Ini Siap!"
		notifType := "new_menu_reminder"
		motherBody := "Menu makanan si kecil untuk 7 hari ke depan sudah selesai disiapkan. Yuk lihat menunya!"

		// Save to mother notifications
		if err := s.repo.CreateNotification(ctx, motherUserID, title, motherBody, notifType); err != nil {
			slog.ErrorContext(ctx, "failed to create in-app notification for weekly menu mother",
				"user_id", motherUserID, "error", err)
		}

		// Kirim push via OneSignal
		if s.pusherClient != nil {
			if err := s.pusherClient.Send(ctx, []string{motherUserID}, models.Notif{
				Type:  notifType,
				Title: title,
				Body:  motherBody,
				Extra: map[string]string{
					"page": "nutrition_page",
				},
			}); err != nil {
				slog.ErrorContext(ctx, "failed to send push notification for weekly menu mother",
					"user_id", motherUserID, "error", err)
			}
		}

		if err := s.NotifyCaregiversWeeklyMenuGenerated(ctx, motherUserID); err != nil {
			slog.ErrorContext(ctx, "weekly menu notification failed", "user_id", motherUserID, "error", err)
		}
	}()
}

// NotifyBlockedChildrenAsync notifies the mother and only the active caregivers linked to each blocked child,
// either due to needing an active doctor's note or requiring an urgent doctor referral.
func (s *NotificationService) NotifyBlockedChildrenAsync(motherUserID string, blockedChildren []menu.GenerateMenuBlockedChild) {
	if len(blockedChildren) == 0 {
		return
	}

	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()

		const notifType = "doctor_activity"
		sendNotif := func(targetUserID string, blocked menu.GenerateMenuBlockedChild, title, body, page string) {
			if err := s.repo.CreateNotification(ctx, targetUserID, title, body, notifType); err != nil {
				slog.ErrorContext(ctx, "failed to create in-app notification for blocked child",
					"user_id", targetUserID,
					"child_id", blocked.ChildID,
					"child_name", blocked.ChildName,
					"reason", blocked.Status,
					"error", err)
			}

			if s.pusherClient != nil {
				if err := s.pusherClient.Send(ctx, []string{targetUserID}, models.Notif{
					Type:  notifType,
					Title: title,
					Body:  body,
					Extra: map[string]string{
						"page":     page,
						"child_id": blocked.ChildID,
					},
				}); err != nil {
					slog.ErrorContext(ctx, "failed to send push notification for blocked child",
						"user_id", targetUserID,
						"child_id", blocked.ChildID,
						"child_name", blocked.ChildName,
						"reason", blocked.Status,
						"error", err)
				}
			}
		}

		for _, blocked := range blockedChildren {
			var motherTitle, motherBody, caregiverTitle, caregiverBody string
			switch blocked.Status {
			case "refer_urgent":
				motherTitle = "🚨 Rujukan Dokter Diperlukan Segera!"
				motherBody = "Berdasarkan evaluasi gizi, si kecil " + blocked.ChildName + " perlu segera dirujuk ke dokter atau fasilitas kesehatan ya, Bunda."
				caregiverTitle = "🚨 Si Kecil Memerlukan Rujukan Dokter"
				caregiverBody = "Menu makanan untuk si kecil " + blocked.ChildName + " belum dapat dibuat karena si kecil perlu dirujuk ke dokter/fasilitas kesehatan."
			default:
				motherTitle = "⚠️ Catatan Dokter Diperlukan!"
				motherBody = "Menu untuk " + blocked.ChildName + " membutuhkan catatan dokter aktif. Silakan tambahkan catatan dokter ya, Bunda."
				caregiverTitle = "⚠️ Menu Si Kecil Memerlukan Catatan Dokter"
				caregiverBody = "Menu makanan untuk si kecil " + blocked.ChildName + " belum dapat dibuat karena memerlukan catatan dokter dari orang tua."
			}

			// 1. Notifikasi ke ibu.
			sendNotif(motherUserID, blocked, motherTitle, motherBody, "nutrition_page")

			// 2. Notifikasi hanya ke pengasuh aktif yang terhubung ke anak ini.
			childID, err := uuid.Parse(blocked.ChildID)
			if err != nil {
				slog.ErrorContext(ctx, "invalid blocked child ID for caregiver notification",
					"child_id", blocked.ChildID,
					"child_name", blocked.ChildName,
					"reason", blocked.Status,
					"error", err)
				continue
			}

			caregiverIDs, err := s.motherRepo.GetCaregiverUserIDsByChildID(ctx, childID)
			if err != nil {
				slog.ErrorContext(ctx, "failed to get caregiver user IDs for blocked child notification",
					"child_id", blocked.ChildID,
					"child_name", blocked.ChildName,
					"reason", blocked.Status,
					"error", err)
				continue
			}

			for _, caregiverID := range caregiverIDs {
				sendNotif(caregiverID, blocked, caregiverTitle, caregiverBody, "home_caregiver_page")
			}
		}
	}()
}

// NotifyPhotoUploadedByCaregiver sends in-app and push notifications to the child's mother
// in a background goroutine when a caregiver uploads a photo.
func (s *NotificationService) NotifyPhotoUploadedByCaregiverAsync(caregiverUserID string, childID uuid.UUID, photoID uuid.UUID) {

	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()

		notifContext, err := s.repo.GetCaregiverPhotoNotifContext(ctx, caregiverUserID, childID)
		if err != nil {
			slog.ErrorContext(ctx, "failed to get caregiver photo notification context", "child_id", childID, "error", err)
			return
		}

		title := fmt.Sprintf("📸 Foto Makan Baru dari %s!", notifContext.CaregiverName)
		body := fmt.Sprintf("%s telah menambahkan foto makan baru untuk %s. Yuk lihat momennya!", notifContext.CaregiverName, notifContext.ChildName)
		notifType := "photo_activity"

		// 1. Simpan ke database notifications (inbox ibu)
		if err := s.repo.CreateNotification(ctx, notifContext.MotherUserID, title, body, notifType); err != nil {
			slog.ErrorContext(ctx, "failed to create in-app notification for caregiver photo",
				"user_id", notifContext.MotherUserID, "child_id", childID, "error", err)
		}

		// 2. Kirim push via OneSignal (mengarahkan ke social_mother_page)
		if s.pusherClient != nil {
			if err := s.pusherClient.Send(ctx, []string{notifContext.MotherUserID}, models.Notif{
				Type:  notifType,
				Title: title,
				Body:  body,
				Extra: map[string]string{
					"page":        "social_mother_page",
					"child_id":    childID.String(),
					"photo_id":    photoID.String(),
					"uploaded_by": "caregiver",
				},
			}); err != nil {
				slog.ErrorContext(ctx, "failed to send push notification for caregiver photo",
					"user_id", notifContext.MotherUserID, "child_id", childID, "error", err)
			}
		}
	}()
}

// NotifyMealChecklistUpdatedAsync sends in-app and push notifications to every active party
// linked to the child, except the user who updated the meal checklist.
func (s *NotificationService) NotifyMealChecklistUpdatedAsync(requesterID string, childID uuid.UUID, recipeID uuid.UUID) {
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()

		notifCtx, err := s.repo.GetMealChecklistNotifContext(ctx, requesterID, childID, recipeID)
		if err != nil {
			slog.ErrorContext(ctx, "failed to get meal checklist notification context", "requester_id", requesterID, "child_id", childID, "error", err)
			return
		}

		title := fmt.Sprintf("🍽️ Update Makan %s", notifCtx.ChildName)
		body := fmt.Sprintf("%s baru saja memperbarui catatan %s %s. Yuk pantau perkembangannya!", notifCtx.RequesterName, notifCtx.MealTimeLabel, notifCtx.ChildName)
		notifType := "meal_checklist_activity"

		sendToRecipients := func(recipientIDs []string, page string) {
			if len(recipientIDs) == 0 {
				return
			}
			// 1. Simpan ke database notifications (inbox pengasuh)
			for _, recipientID := range recipientIDs {
				if err := s.repo.CreateNotification(ctx, recipientID, title, body, notifType); err != nil {
					slog.ErrorContext(ctx, "failed to create in-app notification for meal checklist",
						"user_id", recipientID, "requester_id", requesterID, "child_id", childID, "error", err)
				}
			}

			// 2. Kirim push via OneSignal (mengarahkan ke home_caregiver_page)
			if s.pusherClient != nil {
				if err := s.pusherClient.Send(ctx, recipientIDs, models.Notif{
					Type:  notifType,
					Title: title,
					Body:  body,
					Extra: map[string]string{
						"page":       page,
						"child_id":   childID.String(),
						"recipe_id":  recipeID.String(),
						"updated_by": notifCtx.RequesterRole,
					},
				}); err != nil {
					slog.ErrorContext(ctx, "failed to send push notification for meal checklist",
						"page", page, "requester_id", requesterID, "child_id", childID, "error", err)
				}
			}
		}

		motherRecipientIDs := excludeNotificationRecipient([]string{notifCtx.MotherUserID}, requesterID)
		caregiverRecipientIDs := excludeNotificationRecipient(notifCtx.CaregiverUserIDs, requesterID)

		sendToRecipients(motherRecipientIDs, "home_mother_page")
		sendToRecipients(caregiverRecipientIDs, "home_caregiver_page")
	}()
}

func excludeNotificationRecipient(userIDs []string, excludedID string) []string {
	uniqueUserIDs := make(map[string]struct{}, len(userIDs))
	result := make([]string, 0, len(userIDs))

	for _, userID := range userIDs {
		if userID == "" || userID == excludedID {
			continue
		}
		if _, exists := uniqueUserIDs[userID]; exists {
			continue
		}

		uniqueUserIDs[userID] = struct{}{}
		result = append(result, userID)
	}

	return result
}
