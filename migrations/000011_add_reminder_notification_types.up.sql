DROP TABLE IF EXISTS notifications;

DROP TYPE IF EXISTS notification_type;
CREATE TYPE notification_type AS ENUM (
    'meal_reminder',
    'doctor_activity',
    'photo_activity',
    'shop_activity',
    'invitation_activity',
    'new_menu_reminder',
    'achievement',
    'growth_reminder',
    'development_reminder',
    'meal_checklist_activity'
);

CREATE TABLE notifications (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title               VARCHAR(150) NOT NULL,
    message             TEXT NOT NULL,
    notification_type   notification_type NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_notifications_user_id ON notifications(user_id);
CREATE TRIGGER trg_notifications_updated_at BEFORE UPDATE ON notifications
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
