package pusher

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"time"

	"nusagizi_be/internal/models"

	onesignal "github.com/OneSignal/onesignal-go-api/v5"
)

const batchSize = 2000

type Client struct {
	appId     string
	apiKey    string
	apiClient *onesignal.APIClient
}

func NewClient(appId, apiKey string) *Client {
	cfg := onesignal.NewConfiguration()
	cfg.HTTPClient = &http.Client{Timeout: 15 * time.Second}
	apiClient := onesignal.NewAPIClient(cfg)

	return &Client{
		appId:     appId,
		apiKey:    apiKey,
		apiClient: apiClient,
	}
}

// Send dispatches notifications via OneSignal to external user IDs in batches.
func (c *Client) Send(ctx context.Context, userIDs []string, n models.Notif) error {
	if c == nil || len(userIDs) == 0 {
		return nil
	}
	if c.appId == "" || c.apiKey == "" {
		slog.WarnContext(ctx, "onesignal push skipped: ONESIGNAL_APP_ID or ONESIGNAL_REST_API_KEY is not set",
			"external_ids_count", len(userIDs),
			"notif_type", n.Type,
		)
		return nil
	}

	restAuth := context.WithValue(ctx, onesignal.RestApiKey, c.apiKey)

	var firstErr error
	for i := 0; i < len(userIDs); i += batchSize {
		batch := userIDs[i:min(i+batchSize, len(userIDs))]
		if err := sendBatch(restAuth, c.apiClient, c.appId, batch, n); err != nil && firstErr == nil {
			firstErr = err
		}
	}
	return firstErr
}

// NewSender provides backward-compatibility as a closure if needed.
func NewSender(appId, apiKey string) func(ctx context.Context, userIDs []string, n models.Notif) error {
	client := NewClient(appId, apiKey)
	return client.Send
}

func sendBatch(ctx context.Context, apiClient *onesignal.APIClient, appId string, externalIDs []string, n models.Notif) error {
	notification := buildNotification(appId, externalIDs, n)

	result, err := apiClient.DefaultApi.CreateNotificationWithRetry(ctx, notification, nil)
	if err != nil {
		return err
	}

	var notificationID string
	if result.Response != nil {
		notificationID = result.Response.GetId()
	}

	slog.InfoContext(ctx, "onesignal notification response",
		"notification_id", notificationID,
		"was_replayed", result.WasReplayed,
		"external_ids_count", len(externalIDs),
	)

	if onesignal.IsMessageNotSent(result.Response) {
		if result.WasReplayed {
			// Request was previously processed (idempotent retry), notification likely already sent
			slog.InfoContext(ctx, "onesignal notification was replayed, treating as success",
				"notification_id", notificationID,
				"external_ids_count", len(externalIDs),
			)
			return nil
		}
		return errors.New("onesignal: notification not sent (no subscribers or invalid aliases)")
	}
	return nil
}

func buildNotification(appId string, externalIDs []string, n models.Notif) onesignal.Notification {
	notification := *onesignal.NewNotification(appId)
	notification.SetTargetChannel("push")
	notification.SetIncludeAliases(map[string][]string{"external_id": externalIDs})

	headings := onesignal.NewLanguageStringMap()
	headings.SetEn(n.Title)
	headings.SetId(n.Title)
	notification.SetHeadings(*headings)

	contents := onesignal.NewLanguageStringMap()
	contents.SetEn(n.Body)
	contents.SetId(n.Body)
	notification.SetContents(*contents)

	data := make(map[string]any)
	data["type"] = n.Type
	for k, v := range n.Extra {
		data[k] = v
	}
	notification.SetData(data)

	return notification
}
