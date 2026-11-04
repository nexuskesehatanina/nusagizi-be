-- 000013: Replace meal reminder template FK with the meal_time enum directly.
-- Existing alarm rows are converted, then every existing mother profile is ensured to have all five alarms.

DROP TRIGGER IF EXISTS trg_seed_mother_meal_alarms ON mother_profiles;
DROP FUNCTION IF EXISTS seed_mother_meal_alarms();

ALTER TABLE mother_meal_alarms
    ADD COLUMN meal_time meal_time_type;

UPDATE mother_meal_alarms mma
SET meal_time = mrt.meal_time
FROM meal_reminder_templates mrt
WHERE mrt.id = mma.template_id;

ALTER TABLE mother_meal_alarms
    ALTER COLUMN meal_time SET NOT NULL;

ALTER TABLE mother_meal_alarms
    DROP CONSTRAINT IF EXISTS mother_meal_alarms_mother_id_template_id_key,
    DROP CONSTRAINT IF EXISTS mother_meal_alarms_template_id_fkey,
    DROP COLUMN template_id,
    ADD CONSTRAINT mother_meal_alarms_mother_id_meal_time_key UNIQUE (mother_id, meal_time);

DROP TABLE meal_reminder_templates;

-- Backfill all five default alarms for every mother profile that already exists.
INSERT INTO mother_meal_alarms (mother_id, meal_time, is_active)
SELECT mp.id, meal_times.meal_time, false
FROM mother_profiles mp
CROSS JOIN (
    VALUES
        ('breakfast'::meal_time_type),
        ('morning_snack'::meal_time_type),
        ('lunch'::meal_time_type),
        ('afternoon_snack'::meal_time_type),
        ('dinner'::meal_time_type)
) AS meal_times(meal_time)
ON CONFLICT (mother_id, meal_time) DO NOTHING;

-- Automatically seed all five default alarms whenever a new mother profile is created.
CREATE OR REPLACE FUNCTION seed_mother_meal_alarms()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO mother_meal_alarms (mother_id, meal_time, is_active)
    VALUES
        (NEW.id, 'breakfast', false),
        (NEW.id, 'morning_snack', false),
        (NEW.id, 'lunch', false),
        (NEW.id, 'afternoon_snack', false),
        (NEW.id, 'dinner', false)
    ON CONFLICT (mother_id, meal_time) DO NOTHING;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_seed_mother_meal_alarms
    AFTER INSERT ON mother_profiles
    FOR EACH ROW
    EXECUTE FUNCTION seed_mother_meal_alarms();