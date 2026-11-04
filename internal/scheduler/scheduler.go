package scheduler

import (
	"context"
	"fmt"
	"log/slog"
	"nusagizi_be/internal/services"
	"time"

	"github.com/robfig/cron/v3"
)

type Scheduler struct {
	c        *cron.Cron
	menuSvc  *services.MenuService
	notifSvc *services.NotificationService
}

// New creates and registers all scheduled cron jobs.
// It depends strictly on services (MenuService and NotificationService).
func New(menuSvc *services.MenuService, notifSvc *services.NotificationService) (*Scheduler, error) {
	wib, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		wib = time.FixedZone("WIB", 7*3600)
	}

	c := cron.New(
		cron.WithLocation(wib),
		cron.WithChain(cron.Recover(cron.DiscardLogger)),
	)

	s := &Scheduler{
		c:        c,
		menuSvc:  menuSvc,
		notifSvc: notifSvc,
	}

	jobs := []struct {
		spec string
		fn   func(ctx context.Context) error
		name string
	}{
		{
			"0 0 * * *", // 00:00 WIB
			func(ctx context.Context) error {
				if s.menuSvc != nil {
					return s.menuSvc.RunDailyMenuCron(ctx)
				}
				return nil
			},
			"cron_weekly_menu",
		},
		{
			"0 20 * * *", // 20:00 WIB
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindNoPhoto(ctx)
				}
				return nil
			},
			"remind_no_photo",
		},
		{
			"0 9 25 * *", // tgl 25, 09:00 WIB
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindNoGrowth(ctx)
				}
				return nil
			},
			"remind_no_growth",
		},
		{
			"0 9 * * 1", // setiap Senin, 09:00 WIB
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindNoKPSP(ctx)
				}
				return nil
			},
			"remind_no_kpsp",
		},
		{
			"0 7 * * *", // 07:00 WIB (Sarapan)
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindMealAlarm(ctx, "breakfast")
				}
				return nil
			},
			"remind_meal_breakfast",
		},
		{
			"0 10 * * *", // 10:00 WIB (Selingan Siang)
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindMealAlarm(ctx, "morning_snack")
				}
				return nil
			},
			"remind_meal_morning_snack",
		},
		{
			"0 12 * * *", // 12:00 WIB (Makan Siang)
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindMealAlarm(ctx, "lunch")
				}
				return nil
			},
			"remind_meal_lunch",
		},
		{
			"0 15 * * *", // 15:00 WIB (Selingan Sore)
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindMealAlarm(ctx, "afternoon_snack")
				}
				return nil
			},
			"remind_meal_afternoon_snack",
		},
		{
			"00 18 * * *", // 18:00 WIB (Makan Malam)
			func(ctx context.Context) error {
				if s.notifSvc != nil {
					return s.notifSvc.RemindMealAlarm(ctx, "dinner")
				}
				return nil
			},
			"remind_meal_dinner",
		},
	}

	for _, j := range jobs {
		name := j.name
		fn := j.fn
		if _, err := c.AddFunc(j.spec, wrap(name, fn)); err != nil {
			return nil, fmt.Errorf("invalid cron expr for %s: %w", name, err)
		}
	}

	return s, nil
}

func (s *Scheduler) Start() {
	s.c.Start()
	slog.Info("cron scheduler started in Asia/Jakarta timezone")
}

func (s *Scheduler) Stop() {
	ctx := s.c.Stop()
	<-ctx.Done()
	slog.Info("cron scheduler stopped gracefully")
}

func wrap(name string, fn func(ctx context.Context) error) func() {
	return func() {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Minute)
		defer cancel()

		slog.Info("cron job started", "job", name)
		if err := fn(ctx); err != nil {
			slog.Error("cron job failed", "job", name, "error", err)
			return
		}
		slog.Info("cron job done", "job", name)
	}
}
