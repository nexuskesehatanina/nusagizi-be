-- Master template table (read-only, seeded via SQL)
CREATE TABLE meal_reminder_templates (
    id          SERIAL PRIMARY KEY,
    meal_time   meal_time_type NOT NULL UNIQUE,
    title       VARCHAR(100) NOT NULL,
    start_hour  SMALLINT NOT NULL,
    start_min   SMALLINT NOT NULL DEFAULT 0,
    end_hour    SMALLINT NOT NULL,
    end_min     SMALLINT NOT NULL DEFAULT 0
);

-- Seed 5 default meal alarms
INSERT INTO meal_reminder_templates (meal_time, title, start_hour, start_min, end_hour, end_min)
VALUES
    ('breakfast',       'Sarapan',        7,  0, 8,  0),
    ('morning_snack',   'Selingan Siang', 10, 0, 11, 0),
    ('lunch',           'Makan Siang',    12, 0, 13, 0),
    ('afternoon_snack', 'Selingan Sore',  15, 0, 16, 0),
    ('dinner',          'Makan Malam',    18, 0, 19, 0)
ON CONFLICT (meal_time) DO NOTHING;

-- User meal alarm preferences table
CREATE TABLE mother_meal_alarms (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mother_id   UUID NOT NULL REFERENCES mother_profiles(id) ON DELETE CASCADE,
    template_id INT  NOT NULL REFERENCES meal_reminder_templates(id) ON DELETE CASCADE,
    is_active   BOOLEAN NOT NULL DEFAULT FALSE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (mother_id, template_id)
);

CREATE INDEX idx_mother_meal_alarms_mother_id ON mother_meal_alarms(mother_id);
CREATE TRIGGER trg_mother_meal_alarms_updated_at BEFORE UPDATE ON mother_meal_alarms
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- [BACKFILL] Create 5 default alarms for all existing mother profiles
INSERT INTO mother_meal_alarms (mother_id, template_id, is_active)
SELECT mp.id, t.id, false
FROM mother_profiles mp
CROSS JOIN meal_reminder_templates t
ON CONFLICT (mother_id, template_id) DO NOTHING;

-- [TRIGGER] Automatically seed 5 default alarms whenever a new mother profile is created
CREATE OR REPLACE FUNCTION seed_mother_meal_alarms()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO mother_meal_alarms (mother_id, template_id, is_active)
    SELECT NEW.id, t.id, false
    FROM meal_reminder_templates t
    ON CONFLICT (mother_id, template_id) DO NOTHING;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_seed_mother_meal_alarms
    AFTER INSERT ON mother_profiles
    FOR EACH ROW
    EXECUTE FUNCTION seed_mother_meal_alarms();
