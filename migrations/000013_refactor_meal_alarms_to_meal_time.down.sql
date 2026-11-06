-- Roll back 000013: restore the template-based meal alarm schema.

DROP TRIGGER IF EXISTS trg_seed_mother_meal_alarms ON mother_profiles;
DROP FUNCTION IF EXISTS seed_mother_meal_alarms();

CREATE TABLE meal_reminder_templates (
    id          SERIAL PRIMARY KEY,
    meal_time   meal_time_type NOT NULL UNIQUE,
    title       VARCHAR(100) NOT NULL,
    start_hour  SMALLINT NOT NULL,
    start_min   SMALLINT NOT NULL DEFAULT 0,
    end_hour    SMALLINT NOT NULL,
    end_min     SMALLINT NOT NULL DEFAULT 0
);

INSERT INTO meal_reminder_templates (meal_time, title, start_hour, start_min, end_hour, end_min)
VALUES
    ('breakfast',       'Sarapan',        7,  0, 8,  0),
    ('morning_snack',   'Selingan Siang', 10, 0, 11, 0),
    ('lunch',           'Makan Siang',    12, 0, 13, 0),
    ('afternoon_snack', 'Selingan Sore',  15, 0, 16, 0),
    ('dinner',          'Makan Malam',    18, 0, 19, 0);

ALTER TABLE mother_meal_alarms
    DROP CONSTRAINT IF EXISTS mother_meal_alarms_mother_id_meal_time_key,
    ADD COLUMN template_id INT;

UPDATE mother_meal_alarms mma
SET template_id = mrt.id
FROM meal_reminder_templates mrt
WHERE mrt.meal_time = mma.meal_time;

ALTER TABLE mother_meal_alarms
    ALTER COLUMN template_id SET NOT NULL,
    ADD CONSTRAINT mother_meal_alarms_template_id_fkey
        FOREIGN KEY (template_id) REFERENCES meal_reminder_templates(id) ON DELETE CASCADE,
    ADD CONSTRAINT mother_meal_alarms_mother_id_template_id_key
        UNIQUE (mother_id, template_id),
    DROP COLUMN meal_time;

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